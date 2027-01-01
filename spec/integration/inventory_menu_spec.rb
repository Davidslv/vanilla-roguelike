# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Pressing i again with the inventory open, or b to go back from an item's
# actions, added another copy of the item list: "[1] Apple" three times.
# Each showing must replace the last one.
RSpec.describe 'Inventory menu', type: :integration do # rubocop:disable RSpec/DescribeClass -- renders MessagePanel through the real MessageSystem
  let(:game) { HeadlessGame.new(seed: 3) }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def give_apple
    loot_system = game.world.systems.find { |s, _| s.is_a?(Vanilla::Systems::LootSystem) }.first
    apple = loot_system.create_apple
    game.world.add_entity(apple)
    game.player.get_component(:inventory).add(apple)
  end

  def panel_text
    original = $stdout
    $stdout = StringIO.new
    game.message_system.render(nil)
    $stdout.string
  ensure
    $stdout = original
  end

  def press(keys)
    keys.each_char { |key| game.press(key) }
  end

  before do
    game.start
    game.flush_pending_events
    give_apple
  end

  def screen_text = game.screen.join("\n").gsub(/\e\[\d*m/, '')

  # #240: the inventory is a full screen; i again is an item letter there.
  it 'lists each item once when i is pressed again' do
    press('iii')

    expect(screen_text.scan('a  Apple').size).to eq(1)
  end

  it 'lists each item once after going back from the item actions' do
    press("ia\e")

    expect(screen_text.scan('a  Apple').size).to eq(1)
    expect(screen_text).not_to include('Use')
  end

  it 'still opens the item actions from the list' do
    press('iiia')

    expect(screen_text.scan('1  Use').size).to eq(1)
  end
end
