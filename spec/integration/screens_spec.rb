# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Screen snapshots (Proposal 014, Testing). Each spec plays a seed and keys
# headlessly and compares the whole frame with a file in spec/fixtures/screens/.
# A change to a screen means re-recording it on purpose and reading the diff:
#
#   UPDATE_SCREENS=1 bundle exec rspec spec/integration/screens_spec.rb
RSpec.describe 'Screens', type: :integration do
  let(:seed) { 192_443_229_114_273_934_045_147_824_572_330_136_675 }
  let(:game) { HeadlessGame.new(seed: seed) }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def snapshot(name)
    path = File.expand_path("../fixtures/screens/#{name}.txt", __dir__)
    text = "#{game.screen.join("\n")}\n"
    File.write(path, text) if ENV['UPDATE_SCREENS']
    [text, File.read(path)]
  end

  def play(keys)
    game.start
    keys.each_char { |key| game.press(key) }
  end

  # #238: messages oldest first, this turn's lines marked with >, repeats
  # collapsed, and the map keys on the hint line.
  it 'draws the exploring screen' do
    play('jkjkjk')

    actual, expected = snapshot('exploring')
    expect(actual).to eq(expected)
  end

  # #240: every message with its turn, newest at the bottom.
  it 'draws the message history' do
    play('jkjkjkllllljkljkjk1p')

    actual, expected = snapshot('history')
    expect(actual).to eq(expected)
  end

  # #240: every key, from the key table.
  it 'draws help' do
    play('?')

    actual, expected = snapshot('help')
    expect(actual).to eq(expected)
  end

  # #239: the fight question as the box title, focus on Attack, no Esc.
  it 'draws the fight menu' do
    play('jkjkjkllllljkljkjk')

    actual, expected = snapshot('fight_menu')
    expect(actual).to eq(expected)
  end

  # #239: gold already in the purse, the items named in the title, Esc leaves.
  context 'with a goblin that drops items' do
    let(:seed) { 298_552_098_027_957_014_844_115_317_445_844_451_772 }

    it 'draws the loot menu' do
      play('jjjjjjjlhklllll1')

      actual, expected = snapshot('loot_menu')
      expect(actual).to eq(expected)
    end

    # #240: the inventory in place of the map, items keyed by letter.
    it 'draws the inventory screen' do
      play('jjjjjjjlhklllll11i')

      actual, expected = snapshot('inventory')
      expect(actual).to eq(expected)
    end

    # #240: one item, a line of detail, numbered actions, Esc back.
    it 'draws the item actions screen' do
      play('jjjjjjjlhklllll11ib')

      actual, expected = snapshot('item_actions')
      expect(actual).to eq(expected)
    end
  end
end
