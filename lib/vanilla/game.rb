# frozen_string_literal: true

module Vanilla
  class Game
    attr_reader :world, :level, :screen

    # --- Initialization ---
    def initialize(options = {})
      @difficulty = options[:difficulty] || 1
      @seed = options[:seed] || Random.new_seed
      @dev_mode = options[:dev_mode] || options[:fov_disabled] || false
      @morgue = Vanilla::Morgue.new(dir: options[:morgue_dir] || Vanilla::Morgue::DEFAULT_DIR)
      @high_scores = Vanilla::HighScores.new(path: options[:scores_path] || Vanilla::HighScores::DEFAULT_PATH)
      @logger = Vanilla::Logger.instance
      @screen = Vanilla::Renderers::Screen.new
      # InputSystem reads the last frame to find the option a click is on (#241)
      Vanilla::ServiceRegistry.register(:screen, @screen)
      load_settings(options)
      # Lines printed again on the main screen once the game leaves the
      # alternate screen (#237): the death summary, then how to replay.
      @farewell = []
      setup_world
      Vanilla::ServiceRegistry.register(:game, self)

      # Handle SIGINT (Ctrl+C) gracefully
      Signal.trap("SIGINT") do
        @world.quit = true
        @logger.info("Received CTRL+C, quitting game")
        exit
      end
    end

    # --- Core Lifecycle Methods ---
    def start
      @logger.info("Starting game with seed: #{@seed}, difficulty: #{@difficulty}")
      srand(@seed)
      @logger.debug("[Game] Game#start - Starting @world.update(nil)")
      @maze_system.update(nil) # Generate initial maze
      # Run FOV system once before first render to ensure player is visible
      @fov_system&.update(nil)
      @logger.debug("[Game] Game#start - Rendering")
      # Screen reader mode keeps the main screen, so scrollback holds the run (#244)
      @screen.enter(features: detect_terminal_features) unless Vanilla::Settings.current.screen_reader?
      offer_presets
      render
      @logger.debug("[Game] Game#start - Starting game loop")
      game_loop
    ensure
      leave_screen
    end

    def cleanup
      @logger.info("Game cleanup")
      @display&.cleanup
      Vanilla::ServiceRegistry.unregister(:game)
      Vanilla::ServiceRegistry.unregister(:screen)
      Vanilla::ServiceRegistry.unregister(:theme)
      [:settings, :settings_path, :no_color].each { |service| Vanilla::ServiceRegistry.unregister(service) }
    end

    # --- State Queries ---
    # Player turns so far (#160). The world counts them; see World#end_turn.
    def turn
      @world.turn
    end

    # --- Private Implementation Details ---
    private

    def setup_world
      @world = Vanilla::World.new
      @display = @world.display
      @event_manager = Vanilla::Events::EventManager.new(store_config: { file: true })

      # Should EventManager be registered as a service? or should it be a singleton?
      Vanilla::ServiceRegistry.register(:event_manager, @event_manager)

      @player = Vanilla::EntityFactory.create_player(0, 0, dev_mode: @dev_mode)
      @world.add_entity(@player)

      # Maze system is first to run and needed in game loop
      @maze_system = Vanilla::Systems::MazeSystem.new(@world, difficulty: @difficulty, seed: @seed)
      @world.add_system(@maze_system, 0) # Run first to generate maze

      @world.add_system(Vanilla::Systems::InputSystem.new(@world), 1)
      @world.add_system(Vanilla::Systems::MovementSystem.new(@world), 2)
      # FOV System runs after movement (priority 2.5) - will get grid dynamically
      @fov_system = Vanilla::Systems::FOVSystem.new(@world)
      @world.add_system(@fov_system, 2.5)
      # Monster AI runs after FOV (fresh sight lines) and before collision (so a
      # monster reaching the player is detected on the same turn).
      @world.add_system(Vanilla::Systems::MonsterAISystem.new(@world), 2.6)
      @world.add_system(Vanilla::Systems::CombatSystem.new(@world), 3)
      @world.add_system(Vanilla::Systems::CollisionSystem.new(@world), 3)
      @world.add_system(Vanilla::Systems::LootSystem.new(@world), 3)
      @world.add_system(Vanilla::Systems::ItemUseSystem.new(@world), 3.5)
      @world.add_system(Vanilla::Systems::ItemDropSystem.new(@world), 3.6)
      @world.add_system(Vanilla::Systems::EquipmentSystem.new(@world), 3.7)
      @world.add_system(Vanilla::Systems::MonsterTraitSystem.new(@world), 3.8)
      @world.add_system(Vanilla::Systems::MonsterSystem.new(@world, player: @player), 4)
      @world.add_system(Vanilla::Systems::HungerSystem.new(@world), 4.5)
      @world.add_system(Vanilla::Systems::ProgressionSystem.new(@world), 4.6)
      @world.add_system(Vanilla::Systems::RegenerationSystem.new(@world), 4.7)
      message_system = Vanilla::Systems::MessageSystem.new(@world)
      @world.add_system(message_system, 5) # Add MessageSystem to world systems so update() is called
      # Self-voicing, after this frame's messages (#245); silent unless speech is on
      @world.add_system(Vanilla::Systems::SpeechSystem.new(@world, voice: Vanilla::Speech::Voice.find), 5.5)
      Vanilla::ServiceRegistry.register(:message_system, message_system)
      @world.add_system(Vanilla::Systems::RenderSystem.new(@world, @difficulty, @seed, screen: @screen), 10) # Render last
    end

    def game_loop
      @logger.debug("[Game] Starting game loop, turn: #{turn}")
      message_system = Vanilla::ServiceRegistry.get(:message_system)
      input_system = @world.systems.find { |s, _| s.is_a?(Vanilla::Systems::InputSystem) }[0]

      until @world.quit?
        if @world.game_over?
          show_game_over
          next
        end

        if message_system&.selection_mode?
          @logger.debug("[Game] In menu mode, waiting for input, turn: #{turn}")
          input_system.update(nil) # Wait for input
          # Process events and messages immediately after input to avoid frame delay
          @world.send(:process_events) if @world.respond_to?(:process_events, true)
          message_system.update(nil) # Process message queue immediately
          # Process queued commands without reading a second key (#146), so
          # closing the menu takes effect before the next key is read.
          @world.update(nil, skip: [input_system])
        else
          @logger.debug("[Game] Running game loop, turn: #{turn}")
          @world.update(nil)
        end
        render
        @logger.debug("[Game] Game#game_loop - Rendered, turn: #{turn}")
      end
    end

    # Death screen (#159): the last frame (with the death message), the floor
    # and seed, then one key to leave.
    def show_game_over
      render
      end_screen_reader_line
      say I18n.t('death.summary', floor: @world.game_over[:floor], seed: @seed)
      write_morgue
      show_high_scores(record_score)
      puts I18n.t('death.press_any_key')
      @display.keyboard_handler.wait_for_input
      @world.quit = true
    end

    # A failed write must not stop the death screen (#192).
    def write_morgue
      messages = Vanilla::ServiceRegistry.get(:message_system)&.get_recent_messages(Vanilla::Morgue::MESSAGE_COUNT) || []
      path = @morgue.write(world: @world, seed: @seed, messages: messages)
      say I18n.t('death.morgue_written', path: path)
    rescue SystemCallError => e
      @logger.error("[Game] Could not write morgue file: #{e.message}")
    end

    # @return [Integer, nil] this run's rank in the table
    def record_score
      @high_scores.add(gold: @world.find_entity_by_tag(:player)&.get_component(:currency)&.value || 0,
                       depth: @world.game_over[:floor] || 1, turns: turn, seed: @seed)
    rescue SystemCallError => e
      @logger.error("[Game] Could not save high scores: #{e.message}")
      nil
    end

    def show_high_scores(rank)
      say I18n.t('high_scores.title')
      @high_scores.entries.each.with_index(1) do |entry, position|
        row = I18n.t('high_scores.row', rank: position.to_s.rjust(2), score: entry[:score].to_s.rjust(5),
                                        depth: entry[:depth], gold: entry[:gold], seed: entry[:seed])
        row += I18n.t('high_scores.this_run') if position == rank
        say row
      end
    end

    # Prints a death screen line, and keeps it for the main screen.
    def say(line)
      @farewell << line
      puts line
    end

    # Hands the terminal back, even after a crash or Ctrl+C, and leaves the
    # death summary and the seed in the shell's scrollback.
    # Screen reader mode leaves the cursor at the start of the newest line
    # (#244); the game's own closing lines start a new one instead of
    # writing over it.
    def end_screen_reader_line
      puts if Vanilla::Settings.current.screen_reader?
    end

    # Only at a real terminal: specs and pipes get today's input (#241).
    def detect_terminal_features
      return Vanilla::Renderers::TerminalFeatures::NONE unless $stdout.tty?

      features = Vanilla::Renderers::TerminalFeatures.detect(input: $stdin, output: $stdout)
      Vanilla::Settings.current.mouse ? features : features.with(mouse: false) # the mouse setting (#243)
    end

    # The settings file (#243), and the theme: NO_COLOR and --no-color first,
    # then --theme, then the saved setting (#242).
    def load_settings(options)
      path = options[:settings_path] || Vanilla::Settings.default_path
      saved = Vanilla::Settings.load(path)
      @first_launch = saved.nil?
      settings = saved || Vanilla::Settings::DEFAULT
      settings = run_options(settings, options)
      Vanilla::ServiceRegistry.register(:settings, settings)
      Vanilla::ServiceRegistry.register(:settings_path, path)
      Vanilla::ServiceRegistry.register(:no_color, options[:no_color] || false)
      theme = Vanilla::Theme.select(env: ENV, no_color: options[:no_color], name: options[:theme] || settings.theme)
      Vanilla::ServiceRegistry.register(:theme, theme)
    end

    # Options for this run only, not saved: --screen-reader or
    # VANILLA_SCREEN_READER=1 (#244), --speak and --speech-rate (#245)
    def run_options(settings, options)
      settings = settings.with(presentation: 'screen-reader') if options[:screen_reader] || ENV['VANILLA_SCREEN_READER'] == '1'
      settings = settings.with(speech: true) if options[:speak]
      settings = settings.with(speech_rate: options[:speech_rate]) if options[:speech_rate]
      settings
    end

    # The first launch at a real terminal asks how you want to play (#243).
    # Specs and pipes never see it.
    def offer_presets
      return unless @first_launch && $stdin.tty? && $stdout.tty?

      Vanilla::ServiceRegistry.get(:message_system)&.open_presets
    end

    def leave_screen
      end_screen_reader_line
      @screen.leave
      puts @farewell
      puts I18n.t('farewell.replay', seed: @seed)
    end

    # Draw the frame, then speak what is new in it (#245)
    def render
      @world.systems.find { |s, _| s.is_a?(Vanilla::Systems::RenderSystem) }[0].update(nil)
      Vanilla::ServiceRegistry.get(:speech)&.speak_new
    end
  end
end
