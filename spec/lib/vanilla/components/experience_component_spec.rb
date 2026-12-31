# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::ExperienceComponent do
  it 'starts at level 1 with no XP and worth nothing' do
    component = described_class.new

    expect([component.level, component.xp, component.xp_value]).to eq([1, 0, 0])
  end

  it 'has the :experience type' do
    expect(described_class.new.type).to eq(:experience)
  end

  it 'round-trips through to_hash and from_hash' do
    original = described_class.new(level: 3, xp: 27, xp_value: 5)
    copy = described_class.from_hash(original.to_hash)

    expect([copy.level, copy.xp, copy.xp_value]).to eq([3, 27, 5])
  end

  it 'is registered, so Component.from_hash can rebuild it' do
    expect(Vanilla::Components::Component.get_class(:experience)).to eq(described_class)
  end
end
