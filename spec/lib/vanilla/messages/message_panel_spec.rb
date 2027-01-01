# frozen_string_literal: true

require 'spec_helper'
require 'yaml'

# #171: long messages wrap at word boundaries.
# #238 (Proposal 014, Part 2): the last 5 messages, oldest at the top, this
# turn's lines marked with >, repeats collapsed, ! for danger and + for good
# news, then a hint line listing the keys that work.
RSpec.describe Vanilla::Messages::MessagePanel do
  let(:log) { Vanilla::Messages::MessageLog.new }
  let(:panel) { described_class.new(0, 0, 60, 5, log) }
  let(:turn) { 7 }

  # The longest message text in the locale file, with each placeholder
  # filled by a plausible word.
  let(:longest_message) do
    flatten = lambda do |value|
      value.is_a?(Hash) ? value.values.flat_map(&flatten) : [value.to_s]
    end
    locale = YAML.load_file(File.expand_path('../../../../config/locales/en.yml', __dir__))
    flatten.call(locale.fetch('en')).max_by(&:length).gsub(/%\{\w+\}/, 'Troll')
  end

  before { allow(Vanilla).to receive(:game_turn).and_return(turn) }

  def say(text, on_turn: turn, **metadata)
    log.add_message(Vanilla::Messages::Message.new(text, turn: on_turn, metadata: metadata))
  end

  # The message rows, under the blank line that separates them from the map.
  def message_rows(selection_mode: false)
    panel.lines(selection_mode)[1, described_class::MESSAGE_ROWS]
  end

  def hint(selection_mode: false)
    panel.lines(selection_mode).last
  end

  describe 'message order' do
    it 'shows the newest message at the bottom' do
      say('First.', on_turn: 5)
      say('Second.', on_turn: 6)

      expect(message_rows.last(2)).to eq(['  First.', '  Second.'])
    end

    it 'shows the last 5 messages' do
      %w[One Two Three Four Five Six].each_with_index { |word, index| say("#{word}.", on_turn: index) }

      expect(message_rows.reject(&:empty?).map(&:strip)).to eq(%w[Two. Three. Four. Five. Six.])
    end

    it 'keeps the same number of message rows, padding above the oldest' do
      say('Only one.', on_turn: 1)

      expect(message_rows.size).to eq(described_class::MESSAGE_ROWS)
      expect(message_rows.last).to eq('  Only one.')
    end
  end

  describe 'this-turn marker' do
    it "starts this turn's lines with > and older lines with two spaces" do
      say('Old news.', on_turn: turn - 1)
      say('Just now.')

      expect(message_rows.last(2)).to eq(['  Old news.', '> Just now.'])
    end
  end

  describe 'repeats' do
    it 'collapses the same message in a row into one line with a count' do
      say('monster.spawned', monster: 'An orc', on_turn: 1)
      say('monster.spawned', monster: 'An orc', on_turn: 2)

      expect(message_rows.reject(&:empty?)).to eq(['  An orc appears! (x2)'])
    end

    it 'marks a collapsed line as this turn when its newest copy is' do
      say('monster.spawned', monster: 'An orc', on_turn: turn - 1)
      say('monster.spawned', monster: 'An orc')

      expect(message_rows.last).to eq('> An orc appears! (x2)')
    end

    it 'keeps repeats apart when another message comes between them' do
      say('monster.spawned', monster: 'An orc', on_turn: 1)
      say('Something else.', on_turn: 2)
      say('monster.spawned', monster: 'An orc', on_turn: 3)

      expect(message_rows.last(3).map(&:strip)).to eq(['An orc appears!', 'Something else.', 'An orc appears!'])
    end
  end

  describe 'tone' do
    it 'starts danger with !' do
      say('combat.enemy_hit', enemy: 'orc', damage: 3)

      expect(message_rows.last).to eq('> ! The orc hits you for 3 damage!')
    end

    it 'starts good news with +' do
      say('combat.player_kill', enemy: 'orc')

      expect(message_rows.last).to eq('> + You slay the orc!')
    end

    it 'leaves other messages plain' do
      say('combat.collision', enemy: 'an orc')

      expect(message_rows.last).to eq('> You bump into an orc.')
    end
  end

  describe 'wrapping (#171)' do
    it 'wraps the longest locale message at word boundaries instead of cutting it' do
      say(longest_message)

      expect(longest_message.length).to be > 58
      expect(message_rows.map(&:strip).join(' ')).to end_with(longest_message)
    end

    it 'indents wrapped rows under the text, past the marker' do
      say('death.player_dies', enemy: 'cave troll of the northern deep')

      first, second = message_rows.last(2)
      expect(first).to start_with('> ! You have fallen')
      expect(second).to start_with('    ')
    end

    it 'keeps every row within the panel width' do
      3.times { |index| say(longest_message, on_turn: index) }

      expect(panel.lines.map(&:length).max).to be <= 60
    end

    it 'drops the oldest messages before cutting a wrapped one' do
      5.times { |index| say(longest_message, on_turn: index) }

      expect(message_rows.size).to eq(described_class::MESSAGE_ROWS)
      expect(message_rows.reject(&:empty?).first).to match(/\A[> ] \S/)
    end
  end

  describe 'hint line' do
    it 'lists the map keys when no menu is open' do
      expect(hint).to eq('hjkl move   . rest   i items   p messages   ? help   q quit')
    end
  end

  # #239: a menu on the menu stack, drawn with its question as the title.
  describe 'a menu on the menu stack' do
    let(:fight) do
      Vanilla::UI::Menu.new(title: 'Fight the orc?', focus: 1, cancel: nil,
                            options: [Vanilla::UI::Option.new(key: '1', label: 'Attack', detail: nil, action: :attack),
                                      Vanilla::UI::Option.new(key: '2', label: 'Run away', detail: nil, action: :run_away)])
    end
    let(:loot) do
      leave = Vanilla::UI::Option.new(key: 'esc', label: 'leave', detail: nil, action: :leave_loot)
      fight.with(title: 'The orc dropped a dagger', focus: 0, cancel: leave)
    end

    def plain(lines) = lines.map { |line| line.gsub(/\e\[\d*m/, '') }

    it 'titles the box with the question' do
      expect(plain(panel.lines(false, fight))).to include(start_with('+-- Fight the orc? ---'))
    end

    it 'marks the focused option with > and reverse video' do
      lines = panel.lines(false, fight)

      expect(plain(lines)).to include(start_with('|   1  Attack'), start_with('| > 2  Run away'))
      expect(lines).to include(start_with("| \e[7m> 2  Run away"))
    end

    it 'keeps every box line the width of its border' do
      box = plain(panel.lines(false, fight)).select { |line| line.start_with?('+', '|') }

      expect(box.map(&:length).uniq).to eq([box.first.length])
    end

    it 'says you must choose when there is no Esc' do
      expect(panel.lines(false, fight).last).to eq('1-2 or up/down + enter   you must choose   q quit')
    end

    it 'names what Esc does when there is one' do
      expect(panel.lines(false, loot).last).to eq('1-2 or up/down + enter   esc leave   q quit')
    end
  end

  # #240: a menu drawn in place of the map.
  describe '#screen_lines' do
    let(:back) { Vanilla::UI::Option.new(key: 'esc', label: 'back', action: :close) }
    let(:inventory) do
      Vanilla::UI::Menu.new(title: 'Inventory 2/20', view: :screen, cancel: back,
                            options: [Vanilla::UI::Option.new(key: 'a', label: 'Dagger', action: :select_item),
                                      Vanilla::UI::Option.new(key: 'b', label: 'Apple', action: :select_item)])
    end

    def plain(lines) = lines.map { |line| line.gsub(/\e\[\d*m/, '') }

    it 'shows the title, the options with the focus marked, and the hint' do
      expect(plain(panel.screen_lines(inventory))).to eq(['Inventory 2/20', '', ' > a  Dagger', '   b  Apple', '',
                                                          'a-b or up/down + enter   esc back   q quit'])
    end

    it 'shows no messages' do
      say('combat.player_kill', enemy: 'goblin')

      expect(panel.screen_lines(inventory).join).not_to include('slay')
    end

    it 'shows detail lines under the title, and no keys when there are no options' do
      empty = inventory.with(options: [], detail: ['Your inventory is empty.'])

      expect(plain(panel.screen_lines(empty))).to eq(['Inventory 2/20', '', 'Your inventory is empty.', '', 'esc back   q quit'])
    end
  end
end
