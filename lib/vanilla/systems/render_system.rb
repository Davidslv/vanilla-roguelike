# frozen_string_literal: true

module Vanilla
  module Systems
    class RenderSystem < System
      # @param screen [Vanilla::Renderers::Screen] the terminal the frames go to
      # @param linear [Vanilla::Renderers::LinearPresenter] screen reader mode (#244)
      def initialize(world, difficulty, seed, screen: Vanilla::Renderers::Screen.new,
                     linear: Vanilla::Renderers::LinearPresenter.new)
        super(world)
        @screen = screen
        @linear = linear
        @renderer = Vanilla::Renderers::TerminalRenderer.new(screen: screen)
        @difficulty = difficulty
        @seed = seed
        @logger = Vanilla::Logger.instance
        @logger.debug("[RenderSystem] Initializing with difficulty: #{difficulty}, seed: #{seed}")
      end

      def update(_delta_time)
        return present_linear if Vanilla::Settings.current.screen_reader?

        @screen.enter if @screen.respond_to?(:active?) && !@screen.active? && @started_visual
        @started_visual = true
        @renderer.clear
        update_renderer_info
        message_system = Vanilla::ServiceRegistry.get(:message_system)
        if message_system&.menu&.view == :screen
          # A full-screen menu (the inventory) takes the map's place (#240)
          @renderer.draw_status
          @renderer.write_lines(message_system.screen_lines)
        else
          render_grid
          render_messages
        end
        @renderer.present
      end

      private

      # Screen reader mode (#244): leave the alternate screen if a settings
      # change switched to it mid-game, then print only what is new.
      def present_linear
        @screen.leave if @screen.respond_to?(:active?) && @screen.active?
        @started_visual = true
        @linear.present(@world, Vanilla::ServiceRegistry.get(:message_system))
      end

      def update_renderer_info
        # Get current difficulty from level (updates when level changes)
        current_difficulty = @world.current_level&.difficulty || @difficulty

        # Set game info (seed and difficulty)
        @renderer.set_game_info(seed: @seed, difficulty: current_difficulty, turn: @world.turn)

        # Get player health
        player = @world.get_entity_by_name('Player')
        if player
          health_component = player.get_component(:health)
          if health_component
            @renderer.set_player_health(current: health_component.current_health, max: health_component.max_health)
          end
          nutrition = player.get_component(:nutrition)
          @renderer.set_player_hunger(status: Vanilla::Hunger.status(nutrition.food_left)) if nutrition
          currency = player.get_component(:currency)
          @renderer.player_gold = currency.value if currency
          experience = player.get_component(:experience)
          @renderer.set_player_experience(level: experience.level, xp: experience.xp) if experience
        end
      end

      def render_grid
        grid = @world.current_level&.grid
        player = @world.find_entity_by_tag(:player)
        visibility = player&.get_component(:visibility)
        dev_mode = player&.get_component(:dev_mode)

        @renderer.draw_grid(
          grid,
          @world.current_level&.algorithm&.demodulize || "Unknown",
          visibility: visibility,
          dev_mode: dev_mode,
          creatures: creature_glyphs
        )
      end

      # Each monster's own glyph by cell, drawn over the grid (#186)
      # @return [Hash{Array(Integer, Integer) => String}]
      def creature_glyphs
        entities_with(:position, :render).each_with_object({}) do |entity, glyphs|
          next unless entity.has_tag?(:monster)

          position = entity.get_component(:position)
          glyphs[[position.row, position.column]] = entity.get_component(:render).character
        end
      end

      def render_messages
        message_system = Vanilla::ServiceRegistry.get(:message_system)
        message_system&.render(@renderer) # MessagePanel adds its rows to the frame
      end
    end
  end
end
