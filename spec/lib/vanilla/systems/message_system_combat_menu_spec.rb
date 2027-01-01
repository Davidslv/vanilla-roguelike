# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::MessageSystem do
  let(:world) { instance_double('Vanilla::World') }
  let(:system) { described_class.new(world) }
  let(:logger) { instance_double('Vanilla::Logger') }
  let(:player) { Vanilla::Entities::Entity.new.tap { |e| e.name = "Player"; e.add_tag(:player); e.add_component(hero_faction) } }
  let(:monster) { Vanilla::Entities::Entity.new.tap { |e| e.name = "Goblin"; e.add_tag(:monster); e.add_component(monster_faction) } }
  let(:hero_faction) { Vanilla::Components::FactionComponent.new(faction_id: Vanilla::Factions::HERO, hostile_to: [Vanilla::Factions::MONSTER]) }
  let(:monster_faction) { Vanilla::Components::FactionComponent.new(faction_id: Vanilla::Factions::MONSTER, hostile_to: [Vanilla::Factions::HERO]) }

  before do
    allow(Vanilla::Logger).to receive(:instance).and_return(logger)
    allow(logger).to receive(:debug)
    allow(logger).to receive(:info)
    allow(logger).to receive(:error)
    allow(logger).to receive(:warn)
    allow(world).to receive(:subscribe)
    allow(world).to receive(:queue_command)
    allow(world).to receive(:end_turn)
    allow(world).to receive(:get_entity).and_return(nil)
    allow(Vanilla::ServiceRegistry).to receive(:register)
  end

  # #239: the fight menu lives on the menu stack, not on a message's options.
  describe 'fight menu' do
    before do
      allow(world).to receive(:get_entity).with(player.id).and_return(player)
      allow(world).to receive(:get_entity).with(monster.id).and_return(monster)
      allow(world).to receive(:emit_event)
      player.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 6))
      monster.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 7))
    end

    def collide(mover: player, other: monster)
      system.handle_event(:entities_collided, { entity_id: mover.id, other_entity_id: other.id, position: { row: 5, column: 6 } })
    end

    it 'opens with Attack and Run away, and must be answered' do
      collide

      expect(system.menu.title).to eq('Fight the goblin?')
      expect(system.menu.options.map { |option| [option.key, option.label, option.action] })
        .to eq([['1', 'Attack', :attack], ['2', 'Run away', :run_away]])
      expect(system.menu).to be_must_choose
      expect(system.selection_mode?).to be(true)
    end

    it 'logs the bump as a plain message with no options' do
      collide
      system.update(nil)

      message = system.get_recent_messages(1).first
      expect(message.content).to eq('combat.collision')
      expect(message.options).to be_empty
    end

    it 'opens when a monster moves into the player (reversed collision order)' do
      collide(mover: monster, other: player)

      expect(system.menu.title).to eq('Fight the goblin?')
      stored = system.instance_variable_get(:@last_collision_data)
      expect(stored).to include(entity_id: player.id, other_entity_id: monster.id)
    end

    it 'attacks on 1' do
      combat_system = instance_double(Vanilla::Systems::CombatSystem, process_turn_based_combat: nil)
      allow(combat_system).to receive(:is_a?).with(Vanilla::Systems::CombatSystem).and_return(true)
      allow(world).to receive_messages(systems: [[combat_system, 3]], process_events: true)
      collide

      system.handle_menu_key('1')

      expect(combat_system).to have_received(:process_turn_based_combat).with(player, monster)
      expect(system.menu).to be_nil
    end

    it 'queues a run away on 2' do
      collide

      system.handle_menu_key('2')

      expect(world).to have_received(:queue_command).with(an_instance_of(Vanilla::Commands::RunAwayCommand))
      expect(system.menu).to be_nil
    end

    it 'names the monster in lower case in the title' do
      monster.name = 'Troll'
      collide

      expect(system.menu.title).to eq('Fight the troll?')
    end
  end
end
