# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::EquipmentSystem do
  let(:world) { Vanilla::World.new }
  let(:system) { described_class.new(world) }
  let(:player) do
    entity = Vanilla::Entities::Entity.new
    entity.add_component(Vanilla::Components::InventoryComponent.new)
    entity
  end

  def carry(key)
    item = Vanilla::Equipment.build(key)
    player.get_component(:inventory).add(item)
    item
  end

  def equipped?(item)
    item.get_component(:equippable).equipped
  end

  describe '#toggle_equip' do
    it 'equips an item and emits item_equipped' do
      dagger = carry(:dagger)
      expect(world).to receive(:emit_event).with(:item_equipped, { entity_id: player.id, item_id: dagger.id })

      system.toggle_equip(player, dagger)

      expect(equipped?(dagger)).to be true
    end

    it 'unequips an equipped item and emits item_unequipped' do
      dagger = carry(:dagger)
      system.toggle_equip(player, dagger)
      expect(world).to receive(:emit_event).with(:item_unequipped, { entity_id: player.id, item_id: dagger.id })

      system.toggle_equip(player, dagger)

      expect(equipped?(dagger)).to be false
    end

    it 'swaps out the item in the same slot' do
      dagger = carry(:dagger)
      mace = carry(:mace)
      system.toggle_equip(player, dagger)
      system.toggle_equip(player, mace)

      expect(equipped?(dagger)).to be false
      expect(equipped?(mace)).to be true
    end

    it 'frees the right hand when a two-handed weapon is equipped' do
      dagger = carry(:dagger)
      sword = carry(:two_handed_sword)
      system.toggle_equip(player, dagger)
      system.toggle_equip(player, sword)

      expect(equipped?(dagger)).to be false
      expect(equipped?(sword)).to be true
    end

    it 'frees both hands when a one-handed weapon is equipped' do
      sword = carry(:two_handed_sword)
      mace = carry(:mace)
      system.toggle_equip(player, sword)
      system.toggle_equip(player, mace)

      expect(equipped?(sword)).to be false
      expect(equipped?(mace)).to be true
    end

    it 'keeps armor on when a weapon is equipped' do
      armor = carry(:leather_armor)
      dagger = carry(:dagger)
      system.toggle_equip(player, armor)
      system.toggle_equip(player, dagger)

      expect(equipped?(armor)).to be true
    end

    it 'refuses an item the entity is not carrying' do
      expect(system.toggle_equip(player, Vanilla::Equipment.build(:dagger))).to be false
    end
  end
end
