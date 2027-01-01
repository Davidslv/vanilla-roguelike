# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Messages::InventoryMenu do
  let(:apple) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.add_component(Vanilla::Components::ItemComponent.new(name: 'Apple', item_type: :food))
    end
  end
  let(:dagger) { Vanilla::Equipment.build(:dagger) }

  let(:inventory) { Vanilla::Components::InventoryComponent.new }

  # #240: the inventory as a full screen, items keyed by letter.
  describe '.inventory_menu' do
    it 'lists items by letter and marks a wielded weapon in words' do
      dagger.get_component(:equippable).equipped = true
      [apple, dagger].each { |item| inventory.add(item) }

      menu = described_class.inventory_menu(inventory)

      expect(menu.title).to eq('Inventory 2/20')
      expect(menu.view).to eq(:screen)
      expect(menu.options.map { |option| [option.key, option.label.squeeze(' ')] }).to eq([%w[a Apple], ['b', 'Dagger (wielded)']])
    end

    it 'skips q, so q always quits, and still has a letter for every slot' do
      expect(described_class::LETTERS.size).to eq(20)
      expect(described_class::LETTERS).not_to include('q')
    end

    it 'says the inventory is empty' do
      expect(described_class.inventory_menu(inventory).detail.last).to eq('Your inventory is empty.')
    end

    it 'goes back to the map on Esc' do
      expect(described_class.inventory_menu(inventory).cancel.action).to eq(:close)
    end
  end

  describe '.actions_menu' do
    def first_action(item)
      described_class.actions_menu(item).options.first
    end

    it 'offers Use for an item that is not equipment' do
      expect(first_action(apple)).to have_attributes(key: '1', label: 'Use', action: :use_item, target: apple.id)
    end

    it 'offers Equip for equipment that is not worn' do
      expect(first_action(dagger)).to have_attributes(label: 'Equip', action: :toggle_equip)
    end

    it 'offers Unequip for equipment that is worn' do
      dagger.get_component(:equippable).equipped = true

      expect(first_action(dagger)).to have_attributes(label: 'Unequip', action: :toggle_equip)
    end

    it 'numbers Use and Drop, and goes back to the inventory on Esc' do
      menu = described_class.actions_menu(apple)

      expect(menu.keys).to eq(%w[1 2])
      expect(menu.cancel).to have_attributes(label: 'back to inventory', action: :back)
    end
  end
end
