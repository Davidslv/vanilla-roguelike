# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Messages::InventoryMenu do
  let(:apple) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.add_component(Vanilla::Components::ItemComponent.new(name: 'Apple', item_type: :food))
    end
  end
  let(:dagger) { Vanilla::Equipment.build(:dagger) }

  describe '.item_options' do
    it 'lists items by number and marks equipped ones' do
      dagger.get_component(:equippable).equipped = true

      contents = described_class.item_options([apple, dagger]).map { |o| o[:content] }

      expect(contents).to eq(['Apple', 'Dagger (equipped)'])
    end
  end

  describe '.action_options' do
    def first_action(item)
      described_class.action_options(item).first
    end

    it 'offers Use for an item that is not equipment' do
      expect(first_action(apple)).to include(content: 'Use Apple', callback: :use_item)
    end

    it 'offers Equip for equipment that is not worn' do
      expect(first_action(dagger)).to include(content: 'Equip Dagger', callback: :toggle_equip)
    end

    it 'offers Unequip for equipment that is worn' do
      dagger.get_component(:equippable).equipped = true

      expect(first_action(dagger)).to include(content: 'Unequip Dagger', callback: :toggle_equip)
    end

    it 'always offers Drop and Back' do
      keys = described_class.action_options(apple).map { |o| o[:key] }

      expect(keys).to eq(%w[1 2 b])
    end
  end
end
