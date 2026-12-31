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

  # #238: the fight menu in a box under the messages, with its keys on the hint line.
  it 'draws the fight menu' do
    play('jkjkjkllllljkljkjk')

    actual, expected = snapshot('fight_menu')
    expect(actual).to eq(expected)
  end
end
