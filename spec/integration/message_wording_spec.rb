# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #236 (Proposal 014, Part 8): messages state events in plain sentences.
# Seed and keys from the play session behind Proposal 014: walk to the rattlesnake,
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

    expect(texts.first).to eq('You bump into a rattlesnake.')
  end

  it 'names the monster in lower case in the fight question (#239)' do
    walk_to_orc

    expect(game.message_system.menu.title).to eq('Fight the rattlesnake?')
  end

  it 'reports a kill once' do
    walk_to_orc
    game.press('1')

    expect(texts.grep(/slay|no more/)).to eq(['You slay the rattlesnake!'])
  end

  # #249: the rattlesnake hits back and dies in the same fight, so it is gone from
  # the world by the time the message is written.
  it 'names the monster that hits the player' do
    walk_to_orc
    game.press('1')

    expect(texts).to include('The rattlesnake hits you for 1 damage!')
    expect(texts.grep(/monster/)).to be_empty
  end

  # The rattlesnake drops only gold, which goes straight into the purse (#239, D4).
  it 'states the gold picked up and the new total' do
    walk_to_orc
    game.press('1')

    expect(texts.first).to eq('You pick up 10 gold. You have 10 gold.')
  end
end
