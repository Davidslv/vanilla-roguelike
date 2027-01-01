# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #240 (Proposal 014, Phase 4): the inventory and item actions as full screens
# on the menu stack, with letters for items and numbers for actions.
RSpec.describe 'Inventory screen', type: :integration do # rubocop:disable RSpec/DescribeClass -- flows through InputSystem, MessageSystem and the renderer
  let(:game) { HeadlessGame.new(seed: 3) }
  let(:esc) { "\e" }
  let(:enter) { "\r" }
  let(:down) { "\e[B" }
  let(:registry) { Vanilla::Inventory::ItemRegistry.new(Vanilla::Logger.instance) }

  before do
    game.start
    game.flush_pending_events
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def give(key)
    item = registry.create_item(key)
    game.world.add_entity(item)
    game.player.get_component(:inventory).add(item)
    item
  end

  # A plain, unstackable item, so twenty of them take twenty slots.
  def give_rock(number)
    rock = Vanilla::Entities::Entity.new
    rock.name = "Rock #{number}"
    rock.add_component(Vanilla::Components::ItemComponent.new(name: "Rock #{number}", item_type: :misc, stackable: false))
    game.world.add_entity(rock)
    game.player.get_component(:inventory).add(rock)
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  def menu = game.message_system.menu
  def screen = game.screen.map { |line| line.gsub(/\e\[\d*m/, '') }
  def texts = game.recent_messages(5).map { |message| message.translated_text.to_s }

  describe 'opening' do
    before do
      give(:short_sword)
      give(:healing_potion)
    end

    it 'opens with i, full screen: the status lines stay, the map goes' do
      press('i')

      expect(screen.first(3)).to include(start_with('Vanilla'), start_with('HP '), start_with('Seed '))
      expect(screen).to include('Inventory 2/20')
      expect(screen.grep(/\A\+---\+/)).to be_empty
    end

    it 'opens with m too' do
      press('m')

      expect(menu.title).to eq('Inventory 2/20')
    end

    it 'lists the items with letters' do
      press('i')

      expect(screen).to include(start_with(' > a  Short Sword'), start_with('   b  Healing Potion'))
    end

    it 'shows the keys that work on the hint line' do
      press('i')

      expect(screen.last).to eq('a-b or up/down + enter   left/right section   / search   esc back')
    end

    it 'closes with Esc, back to the map' do
      press('i', esc)

      expect(menu).to be_nil
      expect(game.selection_mode?).to be(false)
    end
  end

  it 'says the inventory is empty, and Esc still closes it' do
    press('i')

    expect(screen).to include('Your inventory is empty.')
    press(esc)
    expect(menu).to be_nil
  end

  it 'marks a wielded weapon and worn armour in words' do
    sword = give(:short_sword)
    armour = give(:leather_armor)
    [sword, armour].each { |item| Vanilla::Commands::EquipItemCommand.new(game.player, item).execute(game.world) }
    press('i')

    expect(screen).to include(match(/Short Sword +\(wielded\)/), match(/Leather Armor +\(worn\)/))
  end

  it 'shows a stack count' do
    3.times { give(:healing_potion) }
    press('i')

    expect(screen).to include(match(/Healing Potion +x3/))
  end

  it 'lets every one of 20 slots be chosen by its letter' do
    (1..20).each { |number| give_rock(number) }
    press('i')
    letters = menu.keys

    expect(letters.size).to eq(20)
    expect(letters).not_to include('q')
    letters.each_with_index do |letter, index|
      press(letter)
      expect(menu.title).to eq("Rock #{index + 1}")
      press(esc)
    end
  end

  describe 'item actions' do
    before { give(:short_sword) }

    it 'opens on the item letter, with a line of detail and numbered actions' do
      press('i', 'a')

      expect(menu.title).to eq('Short Sword')
      expect(screen).to include('A simple but effective weapon.')
      expect(menu.options.map { |option| [option.key, option.label] }).to eq([%w[1 Equip], %w[2 Drop]])
    end

    it 'opens on Enter too, and the arrow keys move the focus' do
      give(:healing_potion)
      press('i', down, enter)

      expect(menu.title).to eq('Healing Potion')
    end

    it 'goes back to the inventory on Esc' do
      press('i', 'a', esc)

      expect(menu.title).to eq('Inventory 1/20')
      expect(screen.last).to include('esc back')
    end

    it 'acts, closes, and logs the result' do
      press('i', 'a', '1')

      expect(menu).to be_nil
      expect(texts.first).to eq('You equip the Short Sword.')
    end
  end
end
