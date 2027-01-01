# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::FleeingComponent do
  it 'starts with no stolen gold' do
    expect(described_class.new.stolen_gold).to eq(0)
  end

  it 'has the :fleeing type' do
    expect(described_class.new.type).to eq(:fleeing)
  end

  it 'round-trips through to_hash and from_hash' do
    expect(described_class.from_hash(described_class.new(stolen_gold: 7).to_hash).stolen_gold).to eq(7)
  end

  it 'is registered, so Component.from_hash can rebuild it' do
    expect(Vanilla::Components::Component.get_class(:fleeing)).to eq(described_class)
  end
end
