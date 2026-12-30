# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Issue #180: equip and unequip from the inventory menu. Plays the whole loop
# with real key presses: kill, pick up a dagger, equip it, hit harder.
RSpec.describe 'Equipment', type: :integration do
  let(:seed) { 3 }
  let(:game) { HeadlessGame.new(seed: seed) }
  let(:inventory) { game.player.get_component(:inventory) }
  let(:loot_system) { game.world.systems.find { |s, _| s.is_a?(Vanilla::Systems::LootSystem) }.first }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def clear_monsters
    game.world.entities.values.select { |e| e.has_tag?(:monster) }.each do |monster|
      game.world.remove_entity(monster.id)
      game.current_level.remove_entity(monster)
    end
  end

  # The first open neighbour of the player: [cell, key to step there]
  def open_neighbour
    cell = game.grid[*game.player_position]
    direction, key = { north: 'k', south: 'j', east: 'l', west: 'h' }.find do |dir, _|
      cell.public_send(dir) && cell.linked?(cell.public_send(dir))
    end
    [cell.public_send(direction), key]
  end

  # Put a goblin with the given health next to the player. It cannot move.
  def place_goblin(health)
    target, key = open_neighbour
    goblin = Vanilla::EntityFactory.create_monster('goblin', target.row, target.column, health, 1)
    goblin.remove_component(:movement)
    game.world.add_entity(goblin)
    game.current_level.add_entity(goblin)
    [goblin, key]
  end

  # Kill a one-hit goblin whose loot is a dagger and pick it up.
  def kill_goblin_and_take_dagger
    game.start
    game.flush_pending_events
    clear_monsters
    _, key = place_goblin(1)
    allow(loot_system).to receive(:generate_loot) { { gold: 0, items: [Vanilla::Equipment.build(:dagger)] } }

    game.press(key)  # step into the goblin
    game.press('1')  # attack
    game.press('1')  # pick up the loot
  end

  def dagger
    inventory.items.find { |item| item.name == 'Dagger' }
  end

  it 'equips the dagger from the menu, takes a turn, and marks it in the list' do
    kill_goblin_and_take_dagger
    turns_before = game.turn

    %w[m i 1 1].each { |key| game.press(key) } # menu, inventory, dagger, equip

    expect(dagger.get_component(:equippable).equipped).to be(true)
    expect(game.turn).to eq(turns_before + 1)
    expect(game.events(:item_equipped).size).to eq(1)
    expect(game.recent_messages.map(&:content)).to include('inventory.item_equipped')
    expect(game.selection_mode?).to be(false)

    %w[m i].each { |key| game.press(key) }
    labels = game.recent_messages.flat_map { |m| Array(m.options).map { |o| o[:content] } }
    expect(labels).to include('1) Dagger (equipped)')
  end

  it 'offers Unequip for an equipped item and takes it off' do
    kill_goblin_and_take_dagger
    %w[m i 1 1].each { |key| game.press(key) }

    %w[m i 1].each { |key| game.press(key) }
    labels = game.recent_messages.flat_map { |m| Array(m.options).map { |o| o[:content] } }
    expect(labels).to include('1) Unequip Dagger')

    game.press('1')
    expect(dagger.get_component(:equippable).equipped).to be(false)
    expect(game.events(:item_unequipped).size).to eq(1)
  end

  it 'does 2 more damage with the dagger equipped' do
    kill_goblin_and_take_dagger
    %w[m i 1 1].each { |key| game.press(key) }

    clear_monsters
    goblin, key = place_goblin(100)
    allow(loot_system).to receive(:generate_loot).and_return({ gold: 0, items: [] })
    allow_any_instance_of(Vanilla::Systems::CombatSystem).to receive(:rand).and_return(0.0) # rubocop:disable RSpec/AnyInstance -- every swing hits
    game.press(key)
    game.press('1')

    hits = game.events(:combat_damage).select { |e| e.data[:target_id] == goblin.id }
    base = game.player.get_component(:combat).attack_power - goblin.get_component(:combat).defense
    expect(hits.map { |e| e.data[:damage] }.uniq).to eq([base + 2])
  end
end
