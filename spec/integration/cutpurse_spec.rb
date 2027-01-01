# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #189: a cutpurse that lands a hit takes half the player's gold, breaks off
# the fight and runs. Killing it gives the gold back.
RSpec.describe 'A cutpurse', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow across CombatSystem, MonsterTraitSystem and MonsterAISystem
  let(:game) { HeadlessGame.new(seed: 20_261_003) }
  let(:keys) { { north: 'k', south: 'j', east: 'l', west: 'h' } }
  let(:purse) { game.player.get_component(:currency) }
  let(:thief) do
    Vanilla::EntityFactory.create_monster('cutpurse', 0, 0, 50, 1, trait: :steal_gold).tap { |monster| aim(monster, 1.0) }
  end

  # 1.0 always lands its hit, 0.0 never does.
  def aim(monster, accuracy)
    monster.remove_component(:combat)
    monster.add_component(Vanilla::Components::CombatComponent.new(attack_power: 1, defense: 1, accuracy: accuracy))
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def player_cell
    game.grid[*game.player_position]
  end

  def open_direction
    keys.keys.find { |dir| player_cell.public_send(dir) && player_cell.linked?(player_cell.public_send(dir)) }
  end

  def distance_to_player
    position = thief.get_component(:position)
    player_cell.distances[game.grid[position.row, position.column]]
  end

  # The cutpurse is the only monster, on the cell next to the player.
  def place_thief(direction)
    game.world.entities.values.select { |e| e.has_tag?(:monster) }.each do |monster|
      game.world.remove_entity(monster.id)
      game.current_level.remove_entity(monster)
    end
    cell = player_cell.public_send(direction)
    thief.get_component(:position).set_position(cell.row, cell.column)
    game.world.add_entity(thief)
    game.current_level.add_entity(thief)
  end

  def fight(direction)
    game.press(keys[direction])
    game.press('1')
  end

  before do
    game.start
    game.flush_pending_events
    purse.value = 20
  end

  it 'takes half the gold, ends the fight alive, and says so' do
    direction = open_direction
    place_thief(direction)
    fight(direction)

    expect(purse.value).to eq(10)
    expect(game.world.get_entity(thief.id)).not_to be_nil
    expect(game.message_system.menu).to be_nil
    expect(game.recent_messages(5).map { |m| m.content.to_s }).to include('combat.gold_stolen')
  end

  it 'runs away from the player on the turns after' do
    direction = open_direction
    place_thief(direction)
    fight(direction)
    start = distance_to_player

    game.press('.') # rest a turn

    expect(distance_to_player).to be > start
  end

  it 'gives the gold back when it is killed' do
    direction = open_direction
    place_thief(direction)
    fight(direction)
    thief.get_component(:health).current_health = 1
    aim(thief, 0.0)
    cell = player_cell.public_send(direction)
    thief.get_component(:position).set_position(cell.row, cell.column)

    fight(direction)

    expect(game.world.get_entity(thief.id)).to be_nil
    expect(purse.value).to be >= 20
  end
end
