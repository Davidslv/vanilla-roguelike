# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Equipment do
  def fighter(attack: 10, defense: 2)
    entity = Vanilla::Entities::Entity.new
    entity.add_component(Vanilla::Components::CombatComponent.new(attack_power: attack, defense: defense))
    entity.add_component(Vanilla::Components::InventoryComponent.new)
    entity
  end

  def item(slot:, modifiers:, equipped:)
    entity = Vanilla::Entities::Entity.new
    entity.add_component(Vanilla::Components::ItemComponent.new(name: 'Test item'))
    entity.add_component(
      Vanilla::Components::EquippableComponent.new(slot: slot, stat_modifiers: modifiers, equipped: equipped)
    )
    entity
  end

  describe '.effective_attack' do
    it 'is the base attack with nothing equipped' do
      expect(described_class.effective_attack(fighter(attack: 10))).to eq(10)
    end

    it 'adds the attack modifier of an equipped weapon' do
      player = fighter(attack: 10)
      player.get_component(:inventory).add(item(slot: :right_hand, modifiers: { attack: 2 }, equipped: true))

      expect(described_class.effective_attack(player)).to eq(12)
    end

    it 'ignores an item that is carried but not equipped' do
      player = fighter(attack: 10)
      player.get_component(:inventory).add(item(slot: :right_hand, modifiers: { attack: 2 }, equipped: false))

      expect(described_class.effective_attack(player)).to eq(10)
    end

    it 'is the base attack for an entity with no inventory' do
      monster = Vanilla::Entities::Entity.new
      monster.add_component(Vanilla::Components::CombatComponent.new(attack_power: 7, defense: 1))

      expect(described_class.effective_attack(monster)).to eq(7)
    end
  end

  describe '.effective_defense' do
    it 'sums the defense modifiers of every equipped item' do
      player = fighter(defense: 2)
      player.get_component(:inventory).add(item(slot: :body, modifiers: { defense: 2 }, equipped: true))
      player.get_component(:inventory).add(item(slot: :head, modifiers: { defense: 1 }, equipped: true))

      expect(described_class.effective_defense(player)).to eq(5)
    end

    it 'does not count attack modifiers as defense' do
      player = fighter(defense: 2)
      player.get_component(:inventory).add(item(slot: :right_hand, modifiers: { attack: 5 }, equipped: true))

      expect(described_class.effective_defense(player)).to eq(2)
    end
  end

  describe 'EQUIPMENT' do
    {
      dagger: ['Dagger', :right_hand, { attack: 2 }, 1],
      mace: ['Mace', :right_hand, { attack: 3 }, 1],
      long_sword: ['Long Sword', :right_hand, { attack: 5 }, 3],
      two_handed_sword: ['Two-Handed Sword', :both_hands, { attack: 7 }, 5],
      leather_armor: ['Leather Armor', :body, { defense: 2 }, 1],
      chain_mail: ['Chain Mail', :body, { defense: 4 }, 3]
    }.each do |key, (name, slot, modifiers, from_level)|
      describe ".build(:#{key})" do
        let(:item) { described_class.build(key) }

        it "is named #{name}" do
          expect(item.get_component(:item).name).to eq(name)
          expect(item.name).to eq(name)
        end

        it "fits the #{slot} slot with #{modifiers}" do
          equippable = item.get_component(:equippable)
          expect(equippable.slot).to eq(slot)
          expect(equippable.stat_modifiers).to eq(modifiers)
          expect(equippable.equipped).to be false
        end

        it 'has a render component the map can draw and walk over' do
          render = item.get_component(:render)
          expect(render).to be_a(Vanilla::Components::RenderComponent)
          expect(Vanilla::Support::TileType.walkable?(render.character)).to be true
        end

        it "is found from level #{from_level}" do
          expect(described_class::EQUIPMENT.fetch(key)[:from_level]).to eq(from_level)
        end
      end
    end

    it 'has exactly the six Phase 1 items' do
      expect(described_class::EQUIPMENT.keys).to eq([:dagger, :mace, :long_sword, :two_handed_sword, :leather_armor, :chain_mail])
    end

    it 'builds a new entity each time' do
      expect(described_class.build(:dagger).id).not_to eq(described_class.build(:dagger).id)
    end

    it 'raises on an unknown key' do
      expect { described_class.build(:vorpal_blade) }.to raise_error(KeyError)
    end

    describe '.slots_freed_by' do
      it 'frees both one-hand slots for a two-handed weapon' do
        expect(described_class.slots_freed_by(:both_hands)).to contain_exactly(:both_hands, :right_hand, :left_hand)
      end

      it 'frees the two-handed slot for a one-handed weapon' do
        expect(described_class.slots_freed_by(:right_hand)).to contain_exactly(:right_hand, :both_hands)
      end

      it 'frees only its own slot for body armor' do
        expect(described_class.slots_freed_by(:body)).to eq([:body])
      end
    end
  end

  describe '.drop_for' do
    it 'picks only from items found at or above the depth' do
      picks = (0...100).map { |i| described_class.drop_for(1, i / 100.0) }.uniq
      expect(picks).to contain_exactly(:dagger, :mace, :leather_armor)
    end

    it 'adds the deeper items as the depth grows' do
      picks = (0...100).map { |i| described_class.drop_for(5, i / 100.0) }.uniq
      expect(picks).to match_array(described_class::EQUIPMENT.keys)
    end

    it 'favours weaker tiers' do
      picks = (0...1000).map { |i| described_class.drop_for(5, i / 1000.0) }.tally
      expect(picks[:dagger]).to be > picks[:long_sword]
      expect(picks[:long_sword]).to be > picks[:two_handed_sword]
    end
  end
end
