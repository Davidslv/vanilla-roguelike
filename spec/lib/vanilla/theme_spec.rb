# frozen_string_literal: true

require 'spec_helper'

# #242 (Proposal 014, Part 6): themes, NO_COLOR, truecolor only when the
# terminal says so, and contrast that is tested.
RSpec.describe Vanilla::Theme do
  describe '.select' do
    def select(env: {}, no_color: false, name: nil)
      described_class.select(env: env, no_color: no_color, name: name)
    end

    it 'uses standard when nothing is asked for' do
      expect(select.name).to eq(:standard)
    end

    it 'uses mono when NO_COLOR is set and not empty' do
      expect(select(env: { 'NO_COLOR' => '1' }).name).to eq(:mono)
    end

    it 'ignores an empty NO_COLOR' do
      expect(select(env: { 'NO_COLOR' => '' }).name).to eq(:standard)
    end

    it 'uses mono for --no-color, whatever theme is named' do
      expect(select(no_color: true, name: 'high-contrast').name).to eq(:mono)
    end

    it 'uses the named theme' do
      expect(select(name: 'colour-blind').name).to eq(:colour_blind)
    end

    it 'refuses a theme it does not know' do
      expect { select(name: 'neon') }.to raise_error(ArgumentError, /standard, high-contrast, colour-blind, mono/)
    end

    it 'uses truecolor only when COLORTERM says truecolor or 24bit' do
      expect(select(name: 'high-contrast').truecolor?).to be(false)
      expect(select(env: { 'COLORTERM' => 'truecolor' }, name: 'high-contrast').truecolor?).to be(true)
      expect(select(env: { 'COLORTERM' => '24bit' }, name: 'high-contrast').truecolor?).to be(true)
    end
  end

  describe '#paint' do
    it 'adds no colour in mono, only bold for titles and reverse for focus' do
      mono = described_class.build(:mono)

      expect(mono.paint(:monster, 'M')).to eq('M')
      expect(mono.paint(:title, 'Inventory')).to eq("\e[1mInventory\e[0m")
      expect(mono.paint(:focus, '> a')).to eq("\e[7m> a\e[0m")
    end

    it 'uses the 16 ANSI colours in standard' do
      expect(described_class.build(:standard).paint(:monster, 'M')).to eq("\e[31mM\e[0m")
    end

    it 'uses truecolor, on its own black background, in high-contrast when allowed' do
      theme = described_class.build(:high_contrast, truecolor: true)

      expect(theme.paint(:player, '@')).to eq("\e[38;2;255;255;0m@\e[0m\e[48;2;0;0;0m")
      expect(theme.line('x')).to eq("\e[48;2;0;0;0mx")
    end

    it 'falls back to 16 colours without truecolor' do
      expect(described_class.build(:high_contrast).paint(:player, '@')).to eq("\e[93m@\e[0m")
    end
  end

  # WCAG 2 contrast (1.4.3; XAG 102). A colour can't reach 4.5:1 against both
  # black and white, so each is checked against the background its theme
  # draws on.
  describe 'contrast' do
    def luminance(rgb)
      r, g, b = rgb.map do |channel|
        c = channel / 255.0
        c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4
      end
      (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
    end

    def ratio(first, second)
      light, dark = [luminance(first), luminance(second)].sort.reverse
      (light + 0.05) / (dark + 0.05)
    end

    described_class::TRUECOLOR_THEMES.each do |name|
      it "gives every #{name} colour at least its minimum ratio against the background" do
        theme = described_class::THEMES.fetch(name)
        low = theme[:colours].reject { |_role, colour| colour[:rgb].nil? }
                             .to_h { |role, colour| [role, ratio(colour[:rgb], theme[:background]).round(2)] }
                             .select { |_role, contrast| contrast < theme[:minimum_contrast] }

        expect(low).to be_empty
      end
    end

    it 'asks 7:1 of high-contrast and 4.5:1 of the others' do
      expect(described_class::THEMES.dig(:high_contrast, :minimum_contrast)).to eq(7.0)
      expect(described_class::THEMES.dig(:colour_blind, :minimum_contrast)).to eq(4.5)
    end
  end
end
