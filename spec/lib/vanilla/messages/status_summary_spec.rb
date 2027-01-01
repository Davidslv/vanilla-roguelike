# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../support/headless_game'

# #244 (Proposal 014): t prints the whole situation as one line, in every
# presentation (Dawncaster's turn summary, COGA 4.7.5).
RSpec.describe Vanilla::Messages::StatusSummary do
  let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

  before { game.start }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  it 'says so when no monster is in view' do
    expect(described_class.text(game.world)).to include('No monsters in view.')
  end

  it 'gives each monster in view with its direction' do
    'jkjkjklllllj'.each_char { |key| game.press(key) }

    expect(described_class.text(game.world)).to include('1 monster in view: rattlesnake, 1 north, 3 east.')
  end

  it 'logs the summary when t is pressed on the map' do
    game.press('t')

    expect(game.recent_messages(1).first.translated_text).to start_with('HP 100 of 100. Gold 0. Depth 1.')
  end
end
