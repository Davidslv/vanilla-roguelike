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
end
