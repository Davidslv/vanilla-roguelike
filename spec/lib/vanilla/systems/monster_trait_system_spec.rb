# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::MonsterTraitSystem do
  let(:world) { instance_double(Vanilla::World, subscribe: nil, emit_event: nil, player_died: nil) }
  let(:system) { described_class.new(world) }
  let(:player) { Vanilla::EntityFactory.create_player(0, 0) }
  let(:health) { player.get_component(:health) }

  def monster(trait)
    Vanilla::EntityFactory.create_monster(trait.to_s, 0, 1, 10, 1, trait: trait)
  end

  def turns(count)
    count.times { |i| system.handle_event(:turn_ended, { turn: i + 1 }) }
  end

  before do
    allow(world).to receive(:query_entities).with([:poison, :health]) do
      [player].select { |entity| entity.has_component?(:poison) }
    end
  end

  it 'listens for turn_ended, when poison bites' do
    system
    expect(world).to have_received(:subscribe).with(:turn_ended, system)
  end

  describe 'poison (the rattlesnake)' do
    let(:snake) { monster(:poison) }

    it 'poisons the player it hits' do
      system.monster_hit(snake, player)

      expect(player.get_component(:poison).turns_left).to eq(4)
      expect(world).to have_received(:emit_event).with(:poisoned, { entity_id: player.id, source_name: snake.name })
    end

    it 'deals 1 damage a turn for 4 turns, then wears off' do
      system.monster_hit(snake, player)
      turns(4)

      expect(health.current_health).to eq(health.max_health - 4)
      expect(player.has_component?(:poison)).to be(false)
      expect(world).to have_received(:emit_event).with(:poison_ended, { entity_id: player.id })

      turns(2)
      expect(health.current_health).to eq(health.max_health - 4)
    end

    it 'starts the 4 turns again on a second bite, without a second message' do
      system.monster_hit(snake, player)
      turns(3)
      system.monster_hit(snake, player)

      expect(player.get_component(:poison).turns_left).to eq(4)
      expect(world).to have_received(:emit_event).with(:poisoned, anything).once
    end

    it 'kills a player on 1 HP, with poison as the cause' do
      health.current_health = 1
      system.monster_hit(snake, player)
      turns(1)

      expect(health.current_health).to eq(0)
      expect(world).to have_received(:player_died).with(cause: :poison)
    end

    it 'keeps the fight going' do
      expect(system.monster_hit(snake, player)).to be(false)
    end
  end

  describe 'steal gold (the cutpurse)' do
    let(:thief) { monster(:steal_gold) }
    let(:purse) { player.get_component(:currency) }

    it 'takes half the gold, rounded up, and breaks off the fight' do
      purse.value = 9

      expect(system.monster_hit(thief, player)).to be(true)
      expect(purse.value).to eq(4)
      expect(thief.get_component(:fleeing).stolen_gold).to eq(5)
      expect(world).to have_received(:emit_event)
        .with(:gold_stolen, { entity_id: player.id, thief_id: thief.id, thief_name: thief.name, amount: 5, gold_left: 4 })
    end

    it 'adds a second theft to what it already carries' do
      purse.value = 9
      system.monster_hit(thief, player)
      system.monster_hit(thief, player)

      expect([purse.value, thief.get_component(:fleeing).stolen_gold]).to eq([2, 7])
    end

    it 'takes nothing from a player with no gold, and keeps fighting' do
      purse.value = 0

      expect(system.monster_hit(thief, player)).to be(false)
      expect(thief.has_component?(:fleeing)).to be(false)
      expect(world).not_to have_received(:emit_event)
    end
  end

  describe 'corrode (the acid slime)' do
    let(:slime) { monster(:corrode) }
    let(:armor) { Vanilla::Equipment.build(:leather_armor) }

    def defense = armor.get_component(:equippable).stat_modifiers[:defense]

    before { player.get_component(:inventory).add(armor) }

    it 'takes 1 defense off the equipped armor' do
      armor.get_component(:equippable).equipped = true

      expect(system.monster_hit(slime, player)).to be(false)
      expect(defense).to eq(1)
      expect(world).to have_received(:emit_event)
        .with(:armor_corroded, { entity_id: player.id, source_name: slime.name, item_name: 'Leather Armor', defense: 1 })
    end

    it 'stops at 0 defense' do
      armor.get_component(:equippable).equipped = true
      3.times { system.monster_hit(slime, player) }

      expect(defense).to eq(0)
      expect(world).to have_received(:emit_event).with(:armor_corroded, anything).twice
    end

    it 'does nothing when no armor is equipped' do
      system.monster_hit(slime, player)

      expect(defense).to eq(2)
      expect(world).not_to have_received(:emit_event)
    end

    it 'does not touch a weapon' do
      mace = Vanilla::Equipment.build(:mace)
      player.get_component(:inventory).add(mace)
      mace.get_component(:equippable).equipped = true
      system.monster_hit(slime, player)

      expect(mace.get_component(:equippable).stat_modifiers).to eq({ attack: 3 })
    end
  end

  it 'does nothing for a monster without an on-hit trait' do
    expect(system.monster_hit(monster(:erratic), player)).to be(false)
    expect(world).not_to have_received(:emit_event)
  end
end
