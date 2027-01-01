# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::PoisonComponent do
  it 'has the :poison type' do
    expect(described_class.new(turns_left: 4).type).to eq(:poison)
  end

  it 'round-trips through to_hash and from_hash' do
    expect(described_class.from_hash(described_class.new(turns_left: 3).to_hash).turns_left).to eq(3)
  end

  it 'is registered, so Component.from_hash can rebuild it' do
    expect(Vanilla::Components::Component.get_class(:poison)).to eq(described_class)
  end
end
