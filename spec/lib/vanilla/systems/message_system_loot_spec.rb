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
      e.add_component(Vanilla::Components::CurrencyComponent.new(0, :gold))
    end
  end
  let(:monster) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.name = "Goblin"
      e.add_tag(:monster)
      e.add_component(Vanilla::Components::PositionComponent.new(row: 5, column: 5))
    end
  end
  let(:loot_system) { instance_double('Vanilla::Systems::LootSystem') }
  let(:apple) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.name = "Apple"
      e.add_component(Vanilla::Components::ItemComponent.new(name: "Apple", item_type: :food))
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
    allow(world).to receive(:systems).and_return([])
    allow(world).to receive(:respond_to?).with(:process_events, true).and_return(true)
    allow(world).to receive(:send).with(:process_events)
    allow(Vanilla::ServiceRegistry).to receive(:register)
    allow(Vanilla::ServiceRegistry).to receive(:get).and_return(nil)
  end

  def keys_logged
    system.update(nil)
    system.get_recent_messages(10).map { |message| message.content.to_s }
  end

  def drop(gold:, items:)
    system.handle_event(:loot_dropped, { loot: { gold: gold, items: items }, position: { row: 5, column: 5 },
                                         monster_id: monster.id, monster_name: 'Goblin', killer_id: player.id })
  end

  # #239 (Proposal 014, D4): gold goes straight into the purse; items open a
  # menu titled with what dropped.
  describe 'loot drop on monster death' do
    before do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(player)
      allow(world).to receive(:emit_event)
    end

    it 'puts the gold in the purse at once and says so' do
      drop(gold: 5, items: [])

      expect(player.get_component(:currency).value).to eq(5)
      expect(keys_logged).to eq(['loot.picked_up_gold'])
      expect(system.menu).to be_nil
    end

    it 'asks about the items in the menu title' do
      drop(gold: 5, items: [apple])

      expect(system.menu.title).to eq('The goblin dropped an apple')
      expect(system.menu.options.map { |option| [option.key, option.label, option.action] })
        .to eq([['1', 'Pick up', :pick_up_loot], ['2', 'Leave', :leave_loot]])
      expect(system.menu.cancel.action).to eq(:leave_loot)
    end

    it 'keeps the items for the pickup' do
      drop(gold: 0, items: [apple])

      expect(system.instance_variable_get(:@last_loot_data)[:items]).to eq([apple])
    end

    it 'says nothing and opens no menu when nothing dropped' do
      drop(gold: 0, items: [])

      expect(keys_logged).to be_empty
      expect(system.menu).to be_nil
    end
  end

  describe '#handle_pickup_loot_callback' do
    before do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(player)
      allow(world).to receive(:get_entity).and_return(nil)
      allow(world).to receive(:add_entity)
      system.instance_variable_set(:@last_loot_data, { items: [apple], position: { row: 5, column: 5 } })
    end

    it 'adds items to player inventory' do
      system.send(:handle_pickup_loot_callback)

      expect(player.get_component(:inventory).items).to eq([apple])
    end

    it 'says what was picked up' do
      system.send(:handle_pickup_loot_callback)

      expect(keys_logged).to eq(['loot.picked_up'])
      expect(system.get_recent_messages(1).first.translated_text).to eq('You pick up an apple.')
    end

    it 'clears loot data after pickup' do
      system.send(:handle_pickup_loot_callback)

      expect(system.instance_variable_get(:@last_loot_data)).to be_nil
    end
  end

  describe '#handle_ignore_loot_callback' do
    before do
      system.instance_variable_set(:@last_loot_data, { items: [apple], position: { row: 5, column: 5 } })
    end

    it 'shows ignore message' do
      system.send(:handle_ignore_loot_callback)

      expect(keys_logged).to eq(['loot.ignored'])
    end

    it 'clears loot data after ignoring' do
      system.send(:handle_ignore_loot_callback)

      expect(system.instance_variable_get(:@last_loot_data)).to be_nil
    end
  end

  describe 'choosing from the loot menu' do
    before do
      allow(world).to receive(:get_entity_by_name).with('Player').and_return(player)
      allow(world).to receive(:emit_event)
      allow(world).to receive(:add_entity)
      drop(gold: 0, items: [apple])
    end

    it 'closes the menu and leaves selection mode after a pickup' do
      system.handle_menu_key('1')

      expect(system.menu).to be_nil
      expect(system.selection_mode?).to be(false)
    end

    it 'leaves the items on Esc' do
      system.handle_menu_key("\e")

      expect(player.get_component(:inventory).items).to be_empty
      expect(system.selection_mode?).to be(false)
    end
  end
end
