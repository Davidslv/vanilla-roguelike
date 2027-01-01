# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Issue #157: menu options showed their key twice ("1) 1) Apple"), mixed
# "1)" with "[i]", and the inventory menu showed header-only lines.
RSpec.describe 'Menu labels', type: :integration do # rubocop:disable RSpec/DescribeClass -- renders MessagePanel through the real MessageSystem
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
    $stdout.string.gsub(/\e\[[\d;]*m/, '')
  ensure
    $stdout = original
  end

  before do
    game.start
    game.flush_pending_events
    give_apple
  end

  def screen_text = game.screen.join("\n").gsub(/\e\[\d*m/, '')

  # #240: one key per option, shown once, in a column.
  it 'shows each option key once' do
    game.press('i')

    expect(screen_text).to include(' > a  Apple')
    expect(screen_text).not_to match(/\[\w\]|\d\) \d\)/)
  end

  it 'titles the item actions with the item, with plain numbered actions' do
    %w[i a].each { |key| game.press(key) }

    expect(screen_text).to include("Apple\n", ' > 1  Use', '   2  Drop', 'esc back to inventory')
    expect(screen_text).not_to include('Messages (Turn', 'What would you like to do')
  end

  # #239: the question is the title, so the options are short.
  it 'asks the fight question in the title and labels the options plainly' do
    game.message_system.handle_event(:entities_collided, { entity_id: game.player.id,
                                                           other_entity_id: spawn_goblin.id,
                                                           position: { row: 0, column: 0 } })
    text = panel_text

    expect(text).to include('+-- Fight the goblin? ', '> 1  Attack', '  2  Run away')
    expect(text).not_to match(/goblin \[1\]/)
  end

  def spawn_goblin
    goblin = Vanilla::EntityFactory.create_monster('goblin', 0, 0, 1, 1)
    game.world.add_entity(goblin)
    goblin
  end
end
