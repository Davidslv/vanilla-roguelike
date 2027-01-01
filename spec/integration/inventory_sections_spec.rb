# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #240 (Proposal 014): Left and Right switch inventory sections, and / searches
# by name. Items keep their letters in every section and search.
RSpec.describe 'Inventory sections and search', type: :integration do # rubocop:disable RSpec/DescribeClass -- flows through InputSystem and MessageSystem
  let(:game) { HeadlessGame.new(seed: 3) }
  let(:esc) { "\e" }
  let(:enter) { "\r" }
  let(:left) { "\e[D" }
  let(:right) { "\e[C" }
  let(:backspace) { "\u007F" }
  let(:registry) { Vanilla::Inventory::ItemRegistry.new(Vanilla::Logger.instance) }

  before do
    game.start
    game.flush_pending_events
    [:apple, :short_sword, :leather_armor, :healing_potion].each do |key|
      item = key == :apple ? loot_apple : registry.create_item(key)
      game.world.add_entity(item)
      game.player.get_component(:inventory).add(item)
    end
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def loot_apple
    game.world.systems.find { |system, _| system.is_a?(Vanilla::Systems::LootSystem) }.first.create_apple
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  def menu = game.message_system.menu
  def listed = menu.options.map { |option| [option.key, option.label.strip] }
  def screen = game.screen.map { |line| line.gsub(/\e\[\d*m/, '') }

  it 'shows the sections, with All first and marked' do
    press('i')

    expect(screen).to include('< [All] | Weapons | Armour | Potions | Scrolls >')
  end

  it 'switches section with Right, keeping each item its letter' do
    press('i', right)

    expect(listed).to eq([['b', 'Short Sword']])
    expect(screen).to include('< All | [Weapons] | Armour | Potions | Scrolls >')

    press(right)
    expect(listed).to eq([['c', 'Leather Armor']])
  end

  it 'wraps with Left from All to Scrolls, and says when a section is empty' do
    press('i', left)

    expect(listed).to be_empty
    expect(screen).to include('No items here.')
  end

  it 'chooses an item by its letter inside a section' do
    press('i', right, right, right, 'd')

    expect(menu.title).to eq('Healing Potion')
  end

  it 'lists the keys for sections and search on the hint line' do
    press('i')

    expect(screen.last).to eq('a-d or up/down + enter   left/right section   / search   esc back')
  end

  describe 'search' do
    it 'filters by name as you type, ignoring case' do
      press('i', '/', 'P', 'o', 't')

      expect(listed).to eq([['d', 'Healing Potion']])
      expect(screen).to include('Search: Pot_')
      expect(screen.last).to eq('type to search   enter done   esc clear')
    end

    it 'searches every item, whatever section was open' do
      press('i', right, right, '/', 'a', 'p')

      expect(listed).to eq([%w[a Apple]])
      expect(screen).to include('< [All] | Weapons | Armour | Potions | Scrolls >')
    end

    it 'takes back a letter with Backspace' do
      press('i', '/', 'x', 'x', backspace, backspace, 's')

      expect(listed.map(&:last)).to eq(['Short Sword'])
    end

    it 'keeps the filter after Enter, and letters choose again' do
      press('i', '/', 'a', 'r', 'm', enter)
      expect(screen).to include('Search: arm')

      press('c')
      expect(menu.title).to eq('Leather Armor')
    end

    it 'types q into the search instead of quitting' do
      press('i', '/', 'q')

      expect(game.quit?).to be(false)
      expect(screen).to include('Search: q_')
    end

    it 'clears the search on Esc, then closes on a second Esc' do
      press('i', '/', 'z', 'z', enter)
      expect(listed).to be_empty
      expect(screen).to include('No items match.')

      press(esc)
      expect(listed.size).to eq(4)

      press(esc)
      expect(menu).to be_nil
    end

    it 'starts fresh the next time the inventory opens' do
      press('i', right, '/', 's', enter, esc, esc, esc)
      press('i')

      expect(listed.size).to eq(4)
    end
  end
end
