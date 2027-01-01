# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# #242 (Proposal 014, Testing): colour only adds to what the text already
# says. Every snapshot state, in every theme, with its codes removed, reads
# the same as in mono.
RSpec.describe 'Monochrome rule', type: :integration do # rubocop:disable RSpec/DescribeClass -- renders whole frames in every theme
  orc = 192_443_229_114_273_934_045_147_824_572_330_136_675
  goblin = 298_552_098_027_957_014_844_115_317_445_844_451_772
  states = {
    'exploring' => [orc, 'jkjkjk'],
    'fight menu' => [orc, 'jkjkjkllllljkljkjk'],
    'loot menu' => [goblin, 'jjjjjjjlhklllll1'],
    'inventory' => [goblin, 'jjjjjjjlhklllll11i'],
    'item actions' => [goblin, 'jjjjjjjlhklllll11ib'],
    'history' => [orc, 'jkjkjkllllljkljkjk1p'],
    'help' => [orc, '?']
  }
  sgr = /\e\[[\d;]*m/

  after { Vanilla::ServiceRegistry.clear }

  def render(seed, keys, theme)
    game = HeadlessGame.new(seed: seed)
    Vanilla::ServiceRegistry.register(:theme, theme)
    game.start
    keys.each_char { |key| game.press(key) }
    game.screen
  ensure
    game&.cleanup
  end

  themes = Vanilla::Theme::THEMES.keys.flat_map { |name| [[name, false], [name, true]] }

  states.each do |state, (seed, keys)|
    context "with the #{state} screen" do
      let(:mono) { render(seed, keys, Vanilla::Theme.build(:mono)).map { |line| line.gsub(sgr, '') } }

      themes.each do |name, truecolor|
        it "reads the same in #{name}#{' with truecolor' if truecolor} once colour is removed" do
          coloured = render(seed, keys, Vanilla::Theme.build(name, truecolor: truecolor))

          expect(coloured.map { |line| line.gsub(sgr, '') }).to eq(mono)
        end
      end

      # The full screens (inventory, history, help) have no map and no messages,
      # so standard adds little there.
      it 'uses colour in standard', if: ['exploring', 'fight menu', 'loot menu'].include?(state) do
        coloured = render(seed, keys, Vanilla::Theme.build(:standard))

        expect(coloured.join).to match(/\e\[(?:1;33|31|32|36|2)m/)
      end
    end
  end
end
