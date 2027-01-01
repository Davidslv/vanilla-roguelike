# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::MessageSystem do
  let(:world) { instance_double('Vanilla::World') }
  let(:system) { described_class.new(world) }
  let(:logger) { instance_double('Vanilla::Logger') }
  let(:player) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.name = "Player"
      e.add_tag(:player)
      e.add_component(Vanilla::Components::InventoryComponent.new(max_size: 20))
      e.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 5))
    end
  end
  let(:item1) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.name = "Health Potion"
      e.add_component(Vanilla::Components::ItemComponent.new(name: "Health Potion", item_type: :potion, stackable: false))
    end
  end
  let(:item2) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.name = "Sword"
      e.add_component(Vanilla::Components::ItemComponent.new(name: "Sword", item_type: :weapon, stackable: false))
    end
  end

  before do
    allow(Vanilla::Logger).to receive(:instance).and_return(logger)
    allow(logger).to receive(:debug)
    allow(logger).to receive(:info)
    allow(logger).to receive(:error)
    allow(logger).to receive(:warn)
    allow(world).to receive(:subscribe)
    allow(world).to receive(:queue_command)
    allow(world).to receive(:get_entity).and_return(nil)
    allow(world).to receive(:get_entity_by_name).and_return(nil)
    allow(world).to receive(:add_entity)
    allow(world).to receive(:current_level).and_return(instance_double('Vanilla::Level', add_entity: nil, update_grid_with_entity: nil))
    allow(world).to receive(:respond_to?).with(:process_events, true).and_return(true)
    allow(world).to receive(:send).with(:process_events)
    allow(world).to receive(:emit_event)
    allow(Vanilla::ServiceRegistry).to receive(:register)
    allow(Vanilla::ServiceRegistry).to receive(:get).and_return(nil)
  end

  describe '#handle_item_action_callback' do
    let(:use_command) { instance_double(Vanilla::Commands::UseItemCommand, execute: true) }
    let(:drop_command) { instance_double(Vanilla::Commands::DropItemCommand, execute: true) }

    def message_keys
      system.instance_variable_get(:@manager).instance_variable_get(:@message_log).messages.map { |m| m.content.to_s }
    end

    before do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(player)
      player.get_component(:inventory).add(item1)
      allow(Vanilla::Commands::UseItemCommand).to receive(:new).with(player, item1).and_return(use_command)
      allow(Vanilla::Commands::DropItemCommand).to receive(:new).with(player, item1).and_return(drop_command)
      system.open_inventory
    end

    context 'when using an item' do
      it 'runs UseItemCommand against the world' do
        system.handle_item_action_callback(:use_item, item1.id)

        expect(use_command).to have_received(:execute).with(world)
      end

      it 'says the item was used and closes the menu' do
        system.handle_item_action_callback(:use_item, item1.id)
        system.update(nil)

        expect(message_keys).to include('inventory.item_used')
        expect(system.selection_mode?).to be false
      end

      it 'says the item cannot be used when the command fails' do
        allow(use_command).to receive(:execute).and_return(false)

        system.handle_item_action_callback(:use_item, item1.id)
        system.update(nil)

        expect(message_keys).to include('inventory.cannot_use')
        expect(message_keys).not_to include('inventory.item_used')
      end
    end

    context 'when dropping an item' do
      it 'runs DropItemCommand against the world' do
        system.handle_item_action_callback(:drop_item, item1.id)

        expect(drop_command).to have_received(:execute).with(world)
      end

      it 'says the item was dropped and closes the menu' do
        system.handle_item_action_callback(:drop_item, item1.id)
        system.update(nil)

        expect(message_keys).to include('inventory.item_dropped')
        expect(system.selection_mode?).to be false
      end

      it 'says nothing when the drop fails' do
        allow(drop_command).to receive(:execute).and_return(false)

        system.handle_item_action_callback(:drop_item, item1.id)
        system.update(nil)

        expect(message_keys).not_to include('inventory.item_dropped')
      end
    end
  end

  describe '#in_combat_mode?' do
    it 'returns false when not in combat' do
      expect(system.send(:in_combat_mode?)).to be false
    end

    it 'returns true when collision data exists' do
      system.instance_variable_set(:@last_collision_data, { entity_id: 'player-id' })
      expect(system.send(:in_combat_mode?)).to be true
    end

    it 'returns true while the fight menu is open (#239)' do
      allow(world).to receive(:emit_event)
      fight = Vanilla::UI::Menu.new(title: 'Fight the orc?', focus: 0, cancel: nil,
                                    options: [Vanilla::UI::Option.new(key: '1', label: 'Attack', detail: nil, action: :attack)])
      system.instance_variable_get(:@menu_stack).open(fight)

      expect(system.send(:in_combat_mode?)).to be true
    end
  end

  # #240: the inventory and item actions are full screens on the menu stack.
  describe 'inventory screens' do
    before do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(player)
      [item1, item2].each { |item| player.get_component(:inventory).add(item) }
    end

    it 'opens the inventory with items keyed by letter' do
      system.open_inventory

      expect(system.menu.title).to eq('Inventory 2/20')
      expect(system.menu.options.map { |option| [option.key, option.label] }).to eq([['a', 'Health Potion'], %w[b Sword]])
    end

    it 'opens nothing when there is no player' do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(nil)
      system.open_inventory

      expect(system.menu).to be_nil
    end

    it 'opens the item actions above the inventory on its letter' do
      system.open_inventory
      system.handle_menu_key('b')

      expect(system.menu.title).to eq('Sword')
      expect(system.menu.keys).to eq(%w[1 2])
    end

    it 'goes back to the inventory, focused on the item, on Esc' do
      system.open_inventory
      system.handle_menu_key('b')
      system.handle_menu_key("\e")

      expect(system.menu.title).to eq('Inventory 2/20')
      expect(system.menu.focused_option.label).to eq('Sword')
    end

    it 'closes on Esc from the inventory' do
      system.open_inventory
      system.handle_menu_key("\e")

      expect(system.selection_mode?).to be(false)
    end
  end
end
