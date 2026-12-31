# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Messages::Words do
  describe '.noun' do
    it 'lower-cases a monster name for use mid-sentence' do
      expect(described_class.noun('Orc')).to eq('orc')
    end

    it 'falls back to "monster" when there is no name' do
      expect(described_class.noun(nil)).to eq('monster')
    end
  end

  describe '.with_article' do
    it 'uses "an" before a vowel' do
      expect(described_class.with_article('Orc')).to eq('an orc')
    end

    it 'uses "a" before a consonant' do
      expect(described_class.with_article('Goblin')).to eq('a goblin')
    end
  end

  describe '.sentence_start' do
    it 'capitalises the first letter only' do
      expect(described_class.sentence_start('an orc')).to eq('An orc')
    end
  end

  describe '.list' do
    it 'joins two things with "and"' do
      expect(described_class.list(['10 gold', 'a dagger'])).to eq('10 gold and a dagger')
    end

    it 'joins three or more with commas and a final "and"' do
      expect(described_class.list(%w[a b c])).to eq('a, b and c')
    end

    it 'returns a single thing as it is' do
      expect(described_class.list(['10 gold'])).to eq('10 gold')
    end
  end
end
