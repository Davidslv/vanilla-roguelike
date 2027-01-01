# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #239 (Proposal 014, Part 1): the fight and loot menus on the menu stack,
# with focus, Enter and Esc, and gold straight into the purse (D4).
RSpec.describe 'Menus', type: :integration do
  let(:esc) { "\e" }
  let(:enter) { "\r" }
  let(:down) { "\e[B" }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def press(keys)
    keys.each { |key| game.press(key) }
  end

  def menu
    game.message_system.menu
  end

  def texts
    game.recent_messages(20).map { |message| message.translated_text.to_s }
  end

  def screen_text
    game.screen.join("\n").gsub(/\e\[[\d;]*m/, '')
  end

  # The option keys in the menu box on screen: "| > 1  Attack" or "| [1] Apple".
  def keys_on_screen
    game.screen.filter_map { |line| line.gsub(/\e\[\d*m/, '')[/\A\| (?:> |  )?(?:\[(\w)\]|(\w)  )/] && (::Regexp.last_match(1) || ::Regexp.last_match(2)) }
  end

  describe 'the fight menu' do
    let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

    before do
      game.start
      press('jkjkjkllllljkljkjk'.chars) # walk into the rattlesnake
    end

    it 'asks the question in the title, with Attack and Run away' do
      expect(menu.title).to eq('Fight the rattlesnake?')
      expect(menu.options.map { |option| [option.key, option.label] }).to eq([%w[1 Attack], ['2', 'Run away']])
      expect(screen_text).to include('+-- Fight the rattlesnake? ', '> 1  Attack', '  2  Run away')
    end

    it 'must be answered: Esc and m leave it open, and the hint says so' do
      press([esc, 'm'])

      expect(menu.title).to eq('Fight the rattlesnake?')
      expect(game.screen.last).to eq('1-2 or up/down + enter   you must choose   q quit')
    end

    it 'moves the focus with down and j, wrapping, and Enter chooses it' do
      press([down])
      expect(menu.focused_option.label).to eq('Run away')

      press(['j'])
      expect(menu.focused_option.label).to eq('Attack')

      press(['k', enter])
      expect(menu).to be_nil
      expect(game.events(:menu_option_chosen).last.data).to include(action: :run_away)
    end

    it 'puts gold straight into the purse, with no loot menu (D4)' do
      press(['1'])

      expect(menu).to be_nil
      expect(game.selection_mode?).to be(false)
      expect(game.player.get_component(:currency).value).to eq(10)
      expect(texts.first).to eq('You pick up 10 gold. You have 10 gold.')
    end

    it 'records the menu in the event stream' do
      press(['1'])

      expect(game.events(:menu_opened).map { |event| event.data[:title] }).to eq(['Fight the rattlesnake?'])
      expect(game.events(:menu_option_chosen).map { |event| event.data[:action] }).to eq([:attack])
      expect(game.events(:menu_closed).size).to eq(1)
    end

    # #208: Attack on a menu whose monster has gone left selection mode on
    # with no options.
    it 'closes when Attack is chosen and the monster is gone' do
      rattlesnake = game.world.entities.values.find { |entity| entity.name == 'Rattlesnake' && entity.has_tag?(:monster) && game.world.get_entity(entity.id) }
      game.world.remove_entity(rattlesnake.id)
      game.current_level.remove_entity(rattlesnake)

      press(['1'])

      expect(menu).to be_nil
      expect(game.selection_mode?).to be(false)
    end
  end

  describe 'the loot menu' do
    # The bat on this seed drops 4 gold, an apple and a mace.
    let(:game) { HeadlessGame.new(seed: 298_552_098_027_957_014_844_115_317_445_844_451_772) }

    before do
      game.start
      press('jjjjjjjlhklllll1'.chars) # walk into the bat and attack
    end

    it 'takes the gold at once and asks about the items in the title' do
      expect(game.player.get_component(:currency).value).to eq(4)
      expect(texts.first).to eq('You pick up 4 gold. You have 4 gold.')
      expect(menu.title).to eq('The bat dropped an apple and a mace')
    end

    it 'picks the items up' do
      press(['1'])

      expect(game.player.get_component(:inventory).items.map(&:name)).to eq(%w[Apple Mace])
      expect(texts.first).to eq('You pick up an apple and a mace.')
      expect(menu).to be_nil
    end

    it 'leaves the items on Esc, and the hint says so' do
      expect(game.screen.last).to eq('1-2 or up/down + enter   esc leave   q quit')

      press([esc])

      expect(game.player.get_component(:inventory).items).to be_empty
      expect(texts.first).to eq('You leave the loot behind.')
      expect(menu).to be_nil
    end
  end

  # Proposal 014, Testing: one key, one meaning; and Esc works in every menu
  # or the hint line says "you must choose".
  describe 'every menu on the way' do
    let(:game) { HeadlessGame.new(seed: 298_552_098_027_957_014_844_115_317_445_844_451_772) }

    def each_menu_screen
      game.start
      press('jjjjjjjlhklllll'.chars)
      yield 'fight'
      press(['1'])
      yield 'loot'
      press(%w[1 m])
      yield 'menu'
      press(['i'])
      yield 'inventory'
      press(['1'])
      yield 'item actions'
    end

    it 'never shows two options with the same key' do
      each_menu_screen do |name|
        expect(keys_on_screen.tally.select { |_key, count| count > 1 }).to be_empty, "#{name}: #{keys_on_screen.inspect}"
      end
    end

    it 'closes with Esc, or says you must choose' do
      each_menu_screen do |name|
        expect(game.screen.last).to match(/esc |you must choose/), "#{name}: #{game.screen.last}"
      end
    end

    it 'closes the inventory menus with Esc' do
      each_menu_screen { |_name| nil }
      press([esc])

      expect(game.selection_mode?).to be(false)
    end
  end
end
