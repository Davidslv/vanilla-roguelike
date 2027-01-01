# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #240 (Proposal 014): p or Ctrl-P shows the message history, and ? shows
# help built from the key table, both as full screens.
RSpec.describe 'Message history and help', type: :integration do # rubocop:disable RSpec/DescribeClass -- flows through InputSystem, MessageSystem and the renderer
  let(:game) { HeadlessGame.new(seed: 3) }
  let(:esc) { "\e" }
  let(:up) { "\e[A" }
  let(:page_up) { "\e[5~" }
  let(:ctrl_p) { "\u0010" }

  before do
    game.start
    game.flush_pending_events
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  def menu = game.message_system.menu
  def screen = game.screen.map { |line| line.gsub(/\e\[\d*m/, '') }

  def log_lines(count)
    count.times { |index| game.message_system.add_message("Line #{index + 1}.") }
    game.message_system.update(nil)
  end

  describe 'history' do
    it 'opens with p, full screen, each line with its turn, newest at the bottom' do
      log_lines(3)
      press('p')

      expect(screen.grep(/\A\+---\+/)).to be_empty
      expect(screen.grep(/Line \d/)).to eq(['  Turn 0   Line 1.', '  Turn 0   Line 2.', '  Turn 0   Line 3.'])
      expect(screen).to include(start_with('Messages'))
    end

    it 'opens with Ctrl-P too, and closes with Esc' do
      press(ctrl_p)
      expect(menu.id).to eq(:history)

      press(esc)
      expect(menu).to be_nil
    end

    it 'keeps 100 messages' do
      log_lines(120)

      expect(game.recent_messages(200).size).to eq(100)
    end

    it 'shows the latest page, and scrolls back with up and Page Up' do
      log_lines(60)
      press('p')
      expect(screen.grep(/Line/).last).to end_with('Line 60.')
      expect(screen).not_to include(end_with('Line 1.'))

      press(up)
      expect(screen.grep(/Line/).last).to end_with('Line 59.')

      press(page_up, page_up, page_up)
      expect(screen.grep(/Line/).first).to end_with('Line 1.')
    end

    it 'searches with /' do
      log_lines(30)
      press('p', '/', '2', '5')

      expect(screen.grep(/Line/)).to eq(['  Turn 0   Line 25.'])
      expect(screen).to include('Search: 25_')
    end

    it 'lists its keys on the hint line' do
      press('p')

      expect(screen.last).to eq('up/down scroll   pgup/pgdn page   / search   esc back')
    end
  end

  describe 'help' do
    it 'opens with ? and lists every key in the key table' do
      press('?')

      Vanilla::Keys::HELP.each do |heading, bindings|
        expect(screen).to include(heading)
        bindings.each { |binding| expect(screen).to include(match(/\A  #{Regexp.escape(binding.label)} +#{Regexp.escape(binding.action)}\z/)) }
      end
    end

    it 'closes with Esc' do
      press('?', esc)

      expect(menu).to be_nil
    end
  end

  it 'names p and ? on the map hint line' do
    expect(screen.last).to eq('hjkl move   . rest   i items   p messages   ? help   q quit')
  end
end
