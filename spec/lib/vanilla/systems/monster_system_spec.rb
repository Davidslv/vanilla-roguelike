# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../support/headless_game'

RSpec.describe Vanilla::Systems::MonsterSystem do
  let(:world) { instance_double(Vanilla::World, subscribe: nil) }
  let(:player) { Vanilla::EntityFactory.create_player(0, 0) }
  let(:system) { described_class.new(world, player: player) }

  # These draws must come from the global srand-pinned RNG (the determinism
  # tripwire spec relies on it), so the examples pin the seed and restore it.
  around do |example|
    previous = srand(20_260_815)
    example.run
    srand(previous)
  end

  describe '#choose_kind' do
    # Guards the roll spanning the whole weighted table. Kernel#rand truncates
    # a Float max to an Integer (rand(1.0) is always 0), so a naive port of
    # Random#rand(total) collapses every spawn to the first type.
    it 'draws every type from the table by depth, and none too early' do
      (1..8).each do |depth|
        drawn = Array.new(300) { system.send(:choose_kind, depth) }.uniq

        expect(drawn).to match_array(Vanilla::Monsters.at_depth(depth))
      end
    end
  end

  describe 'a spawned monster' do
    let(:game) { HeadlessGame.new(seed: 7, difficulty: 7) }

    after do
      game.cleanup
      Vanilla::ServiceRegistry.clear
    end

    it 'takes its name, glyph and trait from the table' do
      game.start
      monsters = game.world.entities.values.select { |entity| entity.has_tag?(:monster) }

      expect(monsters).not_to be_empty
      monsters.each do |monster|
        kind = Vanilla::Monsters.find(monster.name)
        expect(monster.get_component(:render).character).to eq(kind.glyph)
        expect(monster.get_component(:trait).name).to eq(kind.trait)
      end
    end
  end

  describe '#determine_monster_count' do
    it 'stays within the level bounds' do
      counts = Array.new(50) { system.send(:determine_monster_count, 2) }.uniq.sort

      expect(counts).to all(be_between(2, 4))
      expect(counts.size).to be > 1
    end
  end

  # Regression for #209: a hit that didn't kill a monster took its damage off
  # twice, once in CombatSystem#apply_damage and again here on combat_damage.
  describe 'with combat damage' do
    let(:world) { Vanilla::World.new }
    let(:goblin) { Vanilla::EntityFactory.create_monster('Bat', 0, 1, 50, 5) }
    let(:combat_system) { Vanilla::Systems::CombatSystem.new(world) }

    before do
      Vanilla::ServiceRegistry.register(:event_manager, Vanilla::Events::EventManager.new(store_config: { file: false }))
      world.add_entity(player)
      world.add_entity(goblin)
      world.add_system(combat_system, 3)
      world.add_system(system, 4)
    end

    after { Vanilla::ServiceRegistry.clear }

    it 'leaves the health change to CombatSystem, so a 5-damage hit costs 5 HP' do
      combat_system.apply_damage(goblin, 5, player)
      world.send(:process_events)

      expect(goblin.get_component(:health).current_health).to eq(45)
    end
  end
end
