# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #254: the drop was logged before the kill, so with the newest message at the
# bottom (#238) the log read "The rattlesnake drops 10 gold" above "You slay the rattlesnake!".
RSpec.describe 'Kill and loot messages', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow across CombatSystem, LootSystem and MessageSystem
  # The bat on this seed drops 4 gold, an apple and a mace.
  let(:game) { HeadlessGame.new(seed: 298_552_098_027_957_014_844_115_317_445_844_451_772) }

  before do
    game.start
    'jjjjjjjlhklllll1'.each_char { |key| game.press(key) } # walk to the bat and attack
  end

  after { game.cleanup }

  # Oldest first, as the panel shows them.
  def keys_in_order
    game.recent_messages(20).reverse.map { |message| message.content.to_s }
  end

  it 'logs the kill before the loot' do
    expect(keys_in_order.last(2)).to eq(%w[combat.player_kill loot.picked_up_gold])
  end

  it 'then opens the loot menu for the items' do
    expect(game.message_system.menu.title).to eq('The bat dropped an apple and a mace')
  end
end
