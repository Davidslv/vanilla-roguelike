# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../support/headless_game'

# #245 (Proposal 014, Part 4): self-voicing. It speaks the lines screen
# reader mode prints, danger first; any key stops it; r repeats.
RSpec.describe Vanilla::Systems::SpeechSystem do
  let(:orc_seed) { 192_443_229_114_273_934_045_147_824_572_330_136_675 }
  let(:game) { HeadlessGame.new(seed: orc_seed) }
  let(:voice) { game.voice }
  let(:bell) { game.bell.string }

  before do
    Vanilla::ServiceRegistry.register(:settings, Vanilla::Settings::DEFAULT.with(speech: true, speech_rate: 220))
    game.start
  end

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  def spoken = voice.spoken.map(&:first)

  it 'speaks the new lines, with the rate from the settings' do
    press('j', 'k')

    expect(spoken.join("\n")).to include('turn 1: A rattlesnake appears!')
    expect(voice.spoken.map(&:last).uniq).to eq([220])
  end

  it 'says nothing once speech is off' do
    Vanilla::ServiceRegistry.register(:settings, Vanilla::Settings::DEFAULT)

    expect { press('j', 'k', 't') }.not_to(change { voice.spoken.size })
  end

  it 'speaks danger first' do
    press(*'jkjkjkllllljkl'.chars, '1')

    utterance = spoken.last.split("\n")
    expect(utterance.first).to eq('combat: ! The rattlesnake hits you for 1 damage!')
    expect(utterance).to include('combat: + You slay the rattlesnake!')
  end

  # The menu opens while this frame's events are handled; it is spoken in
  # the same frame, not a key later.
  it 'speaks a menu the frame it opens' do
    press(*'jkjkjkllllljkl'.chars)

    expect(spoken.last).to include('menu: Fight the rattlesnake? 2 options.', 'Choose 1 or 2. You must choose.')
  end

  it 'speaks the t summary the frame it is asked for' do
    press('t')

    expect(spoken.last).to start_with('status: HP 100 of 100. Gold 0.')
  end

  it 'stops speaking when any key is pressed' do
    press('j')
    stops = voice.stops
    press('k')

    expect(voice.stops).to eq(stops + 1)
  end

  it 'repeats the last thing it said on r' do
    press('j', 'k')
    last = spoken.last
    press('r')

    expect(spoken.last).to eq(last)
  end

  it 'speaks an unchanged status again only after 10 seconds' do
    press('t')
    press('t')
    expect(spoken.grep(/HP 100 of 100\. Gold/).size).to eq(1)

    game.clock.advance(11)
    press('t')
    expect(spoken.grep(/HP 100 of 100\. Gold/).size).to eq(2)
  end

  it 'rings the bell once when a menu opens, twice when a screen opens' do
    press(*'jkjkjkllllljkl'.chars)
    expect(bell).to eq("\a")

    press('2', 'p')
    expect(bell).to eq("\a\a\a")
  end

  it 'turns on with --speak and takes --speech-rate' do
    allow(Vanilla::Events::EventManager).to receive(:new).and_wrap_original do |original, *|
      original.call(store_config: { file: false })
    end
    allow(Signal).to receive(:trap)
    Vanilla::ServiceRegistry.clear
    real = Vanilla::Game.new(seed: 1, speak: true, speech_rate: 260)

    expect(Vanilla::Settings.current).to have_attributes(speech: true, speech_rate: 260)
  ensure
    real&.cleanup
  end
end
