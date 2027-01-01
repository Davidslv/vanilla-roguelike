# frozen_string_literal: true

require 'spec_helper'

# #239 (Proposal 014, Part 1): one menu at a time, with focus, and an event
# for every change so the log and tapes show what the player chose.
RSpec.describe Vanilla::UI::MenuStack do
  subject(:stack) { described_class.new(emit: ->(type, data) { events << [type, data] }) }

  let(:events) { [] }
  let(:fight) do
    Vanilla::UI::Menu.new(title: 'Fight the orc?',
                          options: [Vanilla::UI::Option.new(key: '1', label: 'Attack', detail: nil, action: :attack),
                                    Vanilla::UI::Option.new(key: '2', label: 'Run away', detail: nil, action: :run_away)],
                          focus: 0, cancel: nil)
  end
  let(:loot) do
    Vanilla::UI::Menu.new(title: 'The orc dropped a dagger',
                          options: [Vanilla::UI::Option.new(key: '1', label: 'Pick it up', detail: nil, action: :pick_up)],
                          focus: 0,
                          cancel: Vanilla::UI::Option.new(key: 'esc', label: 'leave it', detail: nil, action: :leave))
  end

  def types = events.map(&:first)

  it 'starts with no menu' do
    expect(stack.top).to be_nil
    expect(stack).to be_empty
  end

  describe '#open' do
    it 'shows the menu and says so' do
      stack.open(fight)

      expect(stack.top).to eq(fight)
      expect(events.last).to eq([:menu_opened, { title: 'Fight the orc?', keys: %w[1 2], view: :box }])
    end

    it 'replaces the open menu, so stale options cannot survive (#208)' do
      stack.open(fight)
      stack.open(loot)

      expect(stack.depth).to eq(1)
      expect(stack.top).to eq(loot)
      expect(types).to eq([:menu_opened, :menu_closed, :menu_opened])
    end
  end

  describe '#push and #pop' do
    it 'puts a menu above the open one, and pop goes back to it' do
      stack.open(fight)
      stack.push(loot)
      stack.pop

      expect(stack.top).to eq(fight)
      expect(types).to eq([:menu_opened, :menu_opened, :menu_closed])
    end
  end

  describe '#move_focus' do
    before { stack.open(fight) }

    it 'moves down and wraps from the last option to the first' do
      stack.move_focus(1)
      expect(stack.top.focus).to eq(1)

      stack.move_focus(1)
      expect(stack.top.focus).to eq(0)
    end

    it 'wraps from the first option to the last going up' do
      stack.move_focus(-1)

      expect(stack.top.focus).to eq(1)
    end

    it 'says where the focus went' do
      stack.move_focus(1)

      expect(events.last).to eq([:menu_focus_moved, { title: 'Fight the orc?', key: '2', label: 'Run away' }])
    end
  end

  describe '#choose' do
    before { stack.open(fight) }

    it 'closes the menu and returns the option for a key' do
      option = stack.choose('2')

      expect(option.action).to eq(:run_away)
      expect(stack).to be_empty
      expect(events.last(2)).to eq([[:menu_option_chosen, { title: 'Fight the orc?', key: '2', action: :run_away }],
                                    [:menu_closed, { title: 'Fight the orc?' }]])
    end

    it 'chooses the focused option' do
      stack.move_focus(1)

      expect(stack.choose_focused.action).to eq(:run_away)
    end

    it 'ignores a key no option has, and keeps the menu open' do
      expect(stack.choose('9')).to be_nil
      expect(stack.top).to eq(fight)
    end
  end

  describe '#cancel' do
    it 'returns the cancel option and closes a menu that has one' do
      stack.open(loot)

      expect(stack.cancel.action).to eq(:leave)
      expect(stack).to be_empty
    end

    it 'refuses to close a menu the player must answer' do
      stack.open(fight)

      expect(stack.cancel).to be_nil
      expect(stack.top).to eq(fight)
    end
  end

  it 'empties on #clear' do
    stack.open(fight)
    stack.clear

    expect(stack).to be_empty
  end
end
