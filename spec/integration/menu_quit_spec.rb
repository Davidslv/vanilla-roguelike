# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Issue #146: with the menu open, q and Ctrl+C were ignored, and the key
# after closing the menu was swallowed. Drives the real Game#game_loop with
# scripted keys; the keyboard raises if the loop asks for a key the spec
# never pressed, so a swallowed or ignored key fails instead of hanging.
RSpec.describe 'Quitting from the menu', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow through Game, InputSystem and MessageSystem
  let(:seed) { 12_345 }
  let(:keyboard) { HeadlessGame::ScriptedKeyboard.new }

  def with_real_game
    allow(Vanilla::Events::EventManager).to receive(:new).and_wrap_original do |original, *|
      original.call(store_config: { file: false })
    end
    previous_trap = Signal.trap('INT') {}
    game = Vanilla::Game.new(seed: seed)
    game.world.display.instance_variable_set(:@keyboard_handler, keyboard)
    yield game
  ensure
    Signal.trap('INT', previous_trap) if previous_trap
    Vanilla::ServiceRegistry.clear
  end

  def play(game, keys)
    keys.each { |key| keyboard.push(key) }
    original = $stdout
    $stdout = StringIO.new
    game.world.systems.find { |s, _| s.is_a?(Vanilla::Systems::MazeSystem) }.first.update(nil)
    game.send(:game_loop)
  ensure
    $stdout = original
  end

  it 'quits on q while the menu is open' do
    with_real_game do |game|
      play(game, %w[m q])

      expect(game.world.quit?).to be(true)
    end
  end

  it 'quits on Ctrl+C while the menu is open' do
    with_real_game do |game|
      play(game, ['m', "\u0003"])

      expect(game.world.quit?).to be(true)
    end
  end

  it 'treats the first key after closing the menu as a normal key' do
    with_real_game do |game|
      play(game, %w[m m q])

      expect(game.world.quit?).to be(true)
    end
  end
end
