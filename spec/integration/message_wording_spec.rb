# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #236 (Proposal 014, Part 8): messages state events in plain sentences.
# Seed and keys from the play session behind Proposal 014: walk to the orc,
# bump it, kill it with one hit, pick up its 10 gold.
RSpec.describe 'Message wording', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow across systems and the panel
  let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

  before { game.start }
  after { game.cleanup }

  def texts
    game.flush_pending_events
    game.recent_messages(20).map { |message| message.translated_text.to_s }
  end

  def walk_to_orc = 'jkjkjkllllljkljkjk'.each_char { |key| game.press(key) }

  it 'does not log a message for each step' do
    'jkjk'.each_char { |key| game.press(key) }

    expect(texts).not_to include(a_string_matching(/You moved/))
  end

  it 'names the monster with the right article when the player bumps it' do
    walk_to_orc

    expect(texts.first).to eq('You bump into an orc.')
  end

  it 'offers the attack with the monster named in lower case' do
    walk_to_orc

    expect(game.recent_messages(1).first.options.map { |option| option[:content] }).to eq(['Attack the orc', 'Run away'])
  end

  it 'reports a kill once' do
    walk_to_orc
    game.press('1')

    expect(texts.grep(/slay|no more/)).to eq(['You slay the orc!'])
  end

  # #249: the orc hits back and dies in the same fight, so it is gone from
  # the world by the time the message is written.
  it 'names the monster that hits the player' do
    walk_to_orc
    game.press('1')

    expect(texts).to include('The orc hits you for 1 damage!')
    expect(texts.grep(/monster/)).to be_empty
  end

  it 'says what the monster dropped' do
    walk_to_orc
    game.press('1')

    expect(texts).to include('The orc drops 10 gold. Pick it up?')
  end

  it 'states the new gold total after a pickup' do
    walk_to_orc
    game.press('1')
    game.press('1')

    expect(texts.first).to eq('You pick up 10 gold. You have 10 gold.')
  end
end
