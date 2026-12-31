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

  def messages
    system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
  end

  describe 'combat event handling' do
    before do
      allow(world).to receive(:get_entity).with(player.id).and_return(player)
      allow(world).to receive(:get_entity).with(monster.id).and_return(monster)
    end

    describe '#handle_combat_damage' do
      it 'shows player hit message when player attacks' do
        system.handle_event(:combat_damage, {
          target_id: monster.id,
          source_id: player.id,
          damage: 10
        })

        system.update(nil) # Process message queue

        messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
        combat_messages = messages.select { |m| m.category == :combat }
        expect(combat_messages).not_to be_empty
        expect(combat_messages.first.content).to eq("combat.player_hit")
      end

      it 'shows enemy hit message when player is attacked' do
        system.handle_event(:combat_damage, {
          target_id: player.id,
          source_id: monster.id,
          damage: 5
        })

        system.update(nil) # Process message queue

        messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
        combat_messages = messages.select { |m| m.category == :combat }
        expect(combat_messages).not_to be_empty
        expect(combat_messages.first.content).to eq("combat.enemy_hit")
      end
    end

    describe '#handle_combat_miss' do
      it 'shows player miss message when player misses' do
        system.handle_event(:combat_miss, {
          attacker_id: player.id,
          target_id: monster.id
        })

        system.update(nil) # Process message queue

        messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
        combat_messages = messages.select { |m| m.category == :combat }
        expect(combat_messages).not_to be_empty
        expect(combat_messages.first.content).to eq("combat.player_miss")
      end

      it 'shows enemy miss message when enemy misses player' do
        system.handle_event(:combat_miss, {
          attacker_id: monster.id,
          target_id: player.id
        })

        system.update(nil) # Process message queue

        messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
        combat_messages = messages.select { |m| m.category == :combat }
        expect(combat_messages).not_to be_empty
        expect(combat_messages.first.content).to eq("combat.enemy_miss")
      end
    end

    describe '#handle_combat_death' do
      it 'shows player kill message when player kills monster' do
        system.handle_event(:combat_death, {
          entity_id: monster.id,
          killer_id: player.id
        })

        system.update(nil) # Process message queue

        messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
        combat_messages = messages.select { |m| m.category == :combat }
        expect(combat_messages).not_to be_empty
        expect(combat_messages.first.content).to eq("combat.player_kill")
      end

      # The death message comes from player_died, which carries the cause.
      # combat_death for the player only cleans up combat state.
      it 'adds no death message on combat_death for the player' do
        system.handle_event(:combat_death, { entity_id: player.id, killer_id: monster.id, was_player: true })
        system.update(nil)

        expect(messages.map(&:content)).not_to include('death.player_dies')
      end
    end

    describe 'hunger_status_changed' do
      it 'warns with the message for the new status' do
        system.handle_event(:hunger_status_changed, { entity_id: player.id, from: :ok, to: :hungry, food_left: 50 })
        system.update(nil)

        warning = messages.find { |m| m.content == 'hunger.hungry' }
        expect(warning).not_to be_nil
        expect(warning.importance).to eq(:warning)
      end
    end

    describe 'level_up (#183)' do
      it 'tells the player their new level' do
        system.handle_event(:level_up, { entity_id: player.id, level: 3 })
        system.update(nil)

        message = messages.find { |m| m.content == 'progression.level_up' }
        expect(message).not_to be_nil
        expect(message.importance).to eq(:success)
      end

      it 'says nothing when a monster levels up' do
        system.handle_event(:level_up, { entity_id: monster.id, level: 2 })
        system.update(nil)

        expect(messages.map(&:content)).not_to include('progression.level_up')
      end
    end

    describe 'player_died' do
      it 'names the killer when the cause is combat' do
        system.handle_event(:player_died, { cause: :combat, killer_id: monster.id, killer_name: 'Goblin', floor: 2 })
        system.update(nil)

        death = messages.find { |m| m.content == 'death.player_dies' }
        expect(death).not_to be_nil
        expect(death.metadata).to include(enemy: 'goblin')
        expect(death.importance).to eq(:critical)
      end

      it 'shows the starvation message when the cause is starvation' do
        system.handle_event(:player_died, { cause: :starvation, killer_id: nil, killer_name: nil, floor: 2 })
        system.update(nil)

        expect(messages.map(&:content)).to include('death.starvation')
      end

      it 'falls back to the generic message for an unknown cause' do
        system.handle_event(:player_died, { cause: :mystery, killer_id: nil, killer_name: nil, floor: 2 })
        system.update(nil)

        expect(messages.map(&:content)).to include('death.generic_death')
      end
    end
  end

  describe '#handle_attack_monster_callback' do
    before do
      allow(world).to receive(:get_entity).with(player.id).and_return(player)
      allow(world).to receive(:get_entity).with(monster.id).and_return(monster)
      system.instance_variable_set(:@last_collision_data, {
        entity_id: player.id,
        other_entity_id: monster.id,
        position: { row: 5, column: 6 }
      })
    end

    it 'creates and executes AttackCommand immediately when callback is triggered' do
      # Set up positions so they're at the same location
      player_pos = player.get_component(:position)
      monster_pos = monster.get_component(:position)
      if player_pos && monster_pos
        player_pos.set_position(5, 5)
        monster_pos.set_position(5, 5)
      else
        # If no position components, add them
        player.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 5)) unless player_pos
        monster.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 5)) unless monster_pos
      end

      system.instance_variable_set(:@last_collision_data, {
        entity_id: player.id,
        other_entity_id: monster.id,
        position: { row: 5, column: 5 }
      })

      combat_system = instance_double('Vanilla::Systems::CombatSystem')
      allow(world).to receive(:systems).and_return([[combat_system, 3]])
      allow(combat_system).to receive(:is_a?).with(Vanilla::Systems::CombatSystem).and_return(true)
      allow(combat_system).to receive(:process_turn_based_combat)
      allow(world).to receive(:send).with(:process_events)
      allow(world).to receive(:respond_to?).with(:process_events, true).and_return(true)
      allow(system).to receive(:update)

      system.handle_attack_monster_callback

      expect(combat_system).to have_received(:process_turn_based_combat).with(player, monster)
    end

    it 'handles missing collision data gracefully' do
      system.instance_variable_set(:@last_collision_data, nil)
      expect { system.handle_attack_monster_callback }.not_to raise_error
    end

    it 'handles missing entities gracefully' do
      allow(world).to receive(:get_entity).and_return(nil)
      expect { system.handle_attack_monster_callback }.not_to raise_error
    end
  end

  describe 'collision message with attack option' do
    before do
      allow(world).to receive(:get_entity).with(player.id).and_return(player)
      allow(world).to receive(:get_entity).with(monster.id).and_return(monster)
    end

    it 'shows attack option when player collides with monster' do
      system.handle_event(:entities_collided, {
        entity_id: player.id,
        other_entity_id: monster.id,
        position: { row: 5, column: 6 }
      })

      system.update(nil) # Process message queue

      messages = system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages
      collision_messages = messages.select { |m| m.content == "combat.collision" || m.key == "combat.collision" }
      expect(collision_messages).not_to be_empty

      message = collision_messages.first
      expect(message.options).not_to be_empty
      expect(message.options.first[:key]).to eq('1')
      expect(message.options.first[:callback]).to eq(:attack_monster)
    end
  end
end

