# frozen_string_literal: true

require 'spec_helper'

# The six monsters (Proposal 013, #187)
RSpec.describe Vanilla::Monsters do
  it 'has six monsters, each with its own glyph and a trait' do
    expect(described_class::TABLE.map { |kind| [kind.name, kind.glyph] }).to eq(
      [%w[Bat B], %w[Rattlesnake R], %w[Zombie Z], %w[Cutpurse C], ['Acid Slime', 'S'], %w[Troll T]]
    )
    expect(described_class::TABLE.map(&:trait)).to all(be_a(Symbol))
  end

  it 'offers only the weaker monsters on the first floor' do
    expect(described_class.at_depth(1).map(&:name)).to eq(%w[Bat Rattlesnake])
  end

  it 'offers every monster by floor 7' do
    expect(described_class.at_depth(7)).to eq(described_class::TABLE)
  end

  it 'makes monsters that appear deeper worth at least as much XP' do
    by_depth = described_class::TABLE.sort_by(&:first_depth).map(&:base_xp)

    expect(by_depth).to eq(by_depth.sort)
  end

  it 'finds a monster by name' do
    expect(described_class.find('Troll').glyph).to eq('T')
  end
end
