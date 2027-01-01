# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #244 (Proposal 014, Part 3): the linear presentation for screen readers.
# No map, no redraw: only new lines, each with a label, menus as numbered
# lists with a prompt, and the cursor at the start of the newest line.
RSpec.describe 'Screen reader mode', type: :integration do # rubocop:disable RSpec/DescribeClass -- flows through the systems and the linear presenter
  let(:orc_seed) { 192_443_229_114_273_934_045_147_824_572_330_136_675 }
  let(:goblin_seed) { 298_552_098_027_957_014_844_115_317_445_844_451_772 }
  let(:seed) { orc_seed }
  let(:game) { HeadlessGame.new(seed: seed, linear: true) }
  let(:down) { "\e[B" }

  before { game.start }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def press(*keys) = keys.each { |key| game.press(key) }
  # The fight menu opens on the 14th key
  def walk_to_orc = press(*'jkjkjkllllljkl'.chars)
  def lines = game.transcript.split("\n").map { |line| line.delete("\r") }

  it 'starts with a line saying where you are and how to get help, then the status' do
    expect(lines.first(2)).to eq(['Vanilla. Depth 1. Press ? for help, t for a status summary.',
                                  'status: HP 100 of 100, gold 0, depth 1, level 1, not hungry.'])
  end

  # Messages reach the log a frame after their event, on the map too
  it 'labels each message' do
    press('j', 'k')

    expect(lines).to include('turn 1: A rattlesnake appears!')
  end

  it 'prints no map, no boxes and no escape codes' do
    walk_to_orc

    expect(game.transcript).not_to match(/\e|\+---|\|/)
  end

  it 'prints nothing new for a step with no news' do
    press('j', 'k')
    before = lines.size
    press('j', 'k')

    expect(lines.size).to eq(before)
  end

  it 'reads a menu as a numbered list, with positions and a prompt' do
    walk_to_orc

    expect(lines.last(5)).to eq(['combat: You bump into a rattlesnake.',
                                 'menu: Fight the rattlesnake? 2 options.',
                                 '1 Attack, 1 of 2',
                                 '2 Run away, 2 of 2',
                                 'Choose 1 or 2. You must choose.'])
  end

  it 'reads only the newly focused option when the focus moves' do
    walk_to_orc
    press(down)

    expect(lines.last).to eq('2 Run away, 2 of 2')
  end

  it 'prints what changed in the status, with the old value' do
    walk_to_orc
    press('1')

    expect(lines).to include('status: HP 99 of 100 (was 100), gold 10 (was 0).')
    expect(lines).to include('combat: + You slay the rattlesnake!')
  end

  it 'leaves the cursor at the start of the newest line' do
    expect(game.transcript).to end_with("\r")
  end

  context 'with a lettered list' do
    let(:seed) { goblin_seed }

    it 'reads only the focused item, then the next one as the focus moves' do
      press(*'jjjjjjjlhklllll11i'.chars)
      expect(lines.last(4)).to eq(['menu: Inventory 2/20. 2 items.', 'Section: All. Left and right to change.',
                                   'a Apple, 1 of 2', 'Choose a to b, or up and down then Enter. Esc to go back.'])

      press(down)
      expect(lines.last).to eq('b Mace, 2 of 2')
    end
  end

  describe 't: the status summary' do
    it 'says HP, gold, depth, hunger, what is in view and the stairs' do
      press(*'jkjkjkllllljk'.chars, 't')

      expect(lines.last).to eq('status: HP 100 of 100. Gold 0. Depth 1. Not hungry. 1 monster in view: rattlesnake, 2 east. ' \
                               'Stairs not found yet.')
    end
  end

  # The cursor rests at the start of the newest line, so the game's own
  # closing lines must start a new line instead of writing over it.
  describe 'the real game' do
    it 'starts a new line before the replay line, and never switches screens' do
      allow(Vanilla::Events::EventManager).to receive(:new).and_wrap_original do |original, *|
        original.call(store_config: { file: false })
      end
      allow(Signal).to receive(:trap)
      real = Vanilla::Game.new(seed: orc_seed, screen_reader: true)
      keyboard = HeadlessGame::ScriptedKeyboard.new
      keyboard.push('q')
      real.world.display.instance_variable_set(:@keyboard_handler, keyboard)

      new_line_then_replay = satisfy { |text| text.include?("\r\nPlay this dungeon again") }
      no_screen_switch = satisfy { |text| !text.include?("\e[?1049h") }

      expect { real.start }.to output(new_line_then_replay.and(no_screen_switch)).to_stdout
    ensure
      real&.cleanup
    end
  end

  describe 'turning it on' do
    def presentation(**options)
      game = Vanilla::Game.new(seed: 1, **options)
      Vanilla::Settings.current.presentation
    ensure
      game&.cleanup
      Vanilla::ServiceRegistry.clear
    end

    before do
      allow(Vanilla::Events::EventManager).to receive(:new).and_wrap_original do |original, *|
        original.call(store_config: { file: false })
      end
      allow(Signal).to receive(:trap)
    end

    it 'uses --screen-reader' do
      expect(presentation(screen_reader: true)).to eq('screen-reader')
    end

    it 'uses VANILLA_SCREEN_READER=1' do
      stub_const('ENV', ENV.to_h.merge('VANILLA_SCREEN_READER' => '1'))

      expect(presentation).to eq('screen-reader')
    end

    it 'uses the map otherwise' do
      expect(presentation).to eq('visual')
    end

    it 'offers Vision first among the presets' do
      expect(Vanilla::Settings::PRESETS.keys.first(2)).to eq([:standard, :vision])
      expect(Vanilla::Settings::PRESETS.dig(:vision, :settings).presentation).to eq('screen-reader')
    end
  end
end
