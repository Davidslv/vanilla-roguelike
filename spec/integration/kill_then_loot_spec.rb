# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #254: the drop was logged before the kill, so with the newest message at the
# bottom (#238) the log read "The orc drops 10 gold" above "You slay the orc!".
RSpec.describe 'Kill and loot messages', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow across CombatSystem, LootSystem and MessageSystem
  let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

  before do
    game.start
    'jkjkjkllllljkljkjk1'.each_char { |key| game.press(key) } # walk to the orc and attack
  end

  after { game.cleanup }

  # Oldest first, as the panel shows them.
  def keys_in_order
    game.recent_messages(20).reverse.map { |message| message.content.to_s }
  end

  it 'logs the kill before the loot' do
    expect(keys_in_order.last(2)).to eq(%w[combat.player_kill loot.dropped])
  end

  it 'still opens the loot menu' do
    expect(game.selection_mode?).to be(true)
    expect(game.recent_messages(1).first.options.map { |option| option[:key] }).to eq(%w[1 2])
  end
end
