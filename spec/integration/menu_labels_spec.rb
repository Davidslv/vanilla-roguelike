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
    $stdout.string
  ensure
    $stdout = original
  end

  before do
    game.start
    game.flush_pending_events
    give_apple
  end

  it 'shows each option key once, in brackets' do
    game.press('m')
    expect(panel_text).to include('[i] Inventory (1 items)', '[m] Close menu')

    game.press('i')
    text = panel_text
    expect(text).to include('[1] Apple')
    expect(text).not_to match(/\d\) \d\)/)
    expect(text).not_to include('Inventory Items:')
  end

  it 'titles the item actions menu Inventory (#238: in the box border)' do
    %w[m i 1].each { |key| game.press(key) }
    text = panel_text

    expect(text).to include('+-- Inventory ', 'What would you like to do with Apple?')
    expect(text).to include('[1] Use Apple', '[2] Drop Apple', '[b] Back to inventory')
    expect(text).not_to include('Messages (Turn')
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
