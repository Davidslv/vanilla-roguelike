# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require_relative '../../support/headless_game'

# Issue #192: a plain-text record of each death.
RSpec.describe Vanilla::Morgue do
  let(:game) { HeadlessGame.new(seed: 42) }
  let(:clock) { class_double(Time, now: Time.new(2026, 12, 30, 21, 5, 9)) }

  let(:dir) { Dir.mktmpdir }

  after do
    FileUtils.remove_entry(dir)
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def write
    described_class.new(dir: dir, clock: clock)
                   .write(world: game.world, seed: game.seed, messages: game.recent_messages(described_class::MESSAGE_COUNT))
  end

  before do
    game.start
    game.flush_pending_events
    game.player.get_component(:currency).value = 37
    loot_system = game.world.systems.find { |s, _| s.is_a?(Vanilla::Systems::LootSystem) }.first
    apple = loot_system.create_apple
    game.world.add_entity(apple)
    game.player.get_component(:inventory).add(apple)
    troll = Vanilla::EntityFactory.create_monster('troll', 0, 0, 10, 5)
    game.world.add_entity(troll)
    game.world.player_died(cause: :combat, killer: troll)
    game.flush_pending_events
    game.message_system.update(nil)
  end

  it 'names the file by time and seed' do
    expect(write).to eq(File.join(dir, '20261230-210509-seed42.txt'))
  end

  it 'records seed, depth, turns, gold, cause, inventory and messages' do
    text = File.read(write)

    expect(text).to include('Seed: 42', 'Depth: 1', 'Turns: 0', 'Gold: 37')
    expect(text).to include('Cause of death: Killed by a troll')
    expect(text).to include('Inventory:', '- Apple')
    expect(text).to include('You have fallen to the troll. Your adventure ends here.')
  end

  it 'keeps at most the last 20 messages' do
    25.times { |i| game.message_system.add_message("Message #{i}") }
    game.message_system.update(nil)
    text = File.read(write)

    expect(text).to include('Message 24', 'Message 5')
    expect(text).not_to include('Message 4')
  end

  it 'says when the player starved' do
    game.world.instance_variable_set(:@game_over, nil)
    game.world.player_died(cause: :starvation)

    expect(File.read(write)).to include('Cause of death: Starved')
  end

  it 'says when the player died of poison (#189)' do
    game.world.instance_variable_set(:@game_over, nil)
    game.world.player_died(cause: :poison)

    expect(File.read(write)).to include('Cause of death: Poisoned')
  end
end
