# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require_relative '../support/headless_game'

# Issue #237: the game draws on the alternate screen. Every way out of
# Game#start (quit, death, a crash) must hand the terminal back, with the
# cursor showing, and leave the seed in the shell's scrollback.
RSpec.describe 'Restoring the terminal', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow through Game#start and the screen
  let(:seed) { 12_345 }
  let(:keyboard) { HeadlessGame::ScriptedKeyboard.new }
  let(:enter_codes) { "\e[?1049h\e[?25l\e[2J" }
  let(:leave_codes) { "\e[0m\e[?25h\e[?1049l" }
  let(:morgue_dir) { Dir.mktmpdir }

  def with_real_game
    allow(Vanilla::Events::EventManager).to receive(:new).and_wrap_original do |original, *|
      original.call(store_config: { file: false })
    end
    previous_trap = Signal.trap('INT') {}
    game = Vanilla::Game.new(seed: seed, morgue_dir: morgue_dir, scores_path: File.join(morgue_dir, 'scores.json'))
    game.world.display.instance_variable_set(:@keyboard_handler, keyboard)
    yield game
  ensure
    FileUtils.remove_entry(morgue_dir)
    Signal.trap('INT', previous_trap) if previous_trap
    Vanilla::ServiceRegistry.clear
  end

  def capture_stdout
    original = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = original
  end

  # What stays on the main screen after the game leaves the alternate one.
  # Empty when the game never left it.
  def after_leaving(output)
    _game, main_screen = output.split(leave_codes, 2)
    main_screen.to_s
  end

  it 'draws on the alternate screen and leaves it when the player quits' do
    with_real_game do |game|
      keyboard.push('q')

      output = capture_stdout { game.start }

      expect(output).to start_with(enter_codes)
      expect(output).to include(leave_codes)
    end
  end

  it 'leaves the seed on the main screen after quitting' do
    with_real_game do |game|
      keyboard.push('q')

      output = capture_stdout { game.start }

      expect(after_leaving(output)).to include("./bin/play.rb --seed=#{seed}")
    end
  end

  it 'restores the terminal when the game crashes, and still raises the error' do
    with_real_game do |game|
      allow(game).to receive(:game_loop).and_raise(RuntimeError, 'boom')

      expect { capture_stdout { game.start } }.to raise_error(RuntimeError, 'boom')
      expect(game.screen).not_to be_active
    end
  end

  it 'writes the restore codes before the error reaches the shell' do
    with_real_game do |game|
      allow(game).to receive(:game_loop).and_raise(RuntimeError, 'boom')

      output = capture_stdout { expect { game.start }.to raise_error(RuntimeError) }

      expect(output).to include(leave_codes)
    end
  end

  it 'prints the death summary again on the main screen' do
    with_real_game do |game|
      allow(game).to receive(:game_loop).and_wrap_original do |original|
        game.world.player_died(cause: :starvation)
        keyboard.push('x')
        original.call
      end

      output = capture_stdout { game.start }

      expect(after_leaving(output)).to include("You reached floor 1. Seed: #{seed}.", 'Morgue file:', 'High scores')
    end
  end
end
