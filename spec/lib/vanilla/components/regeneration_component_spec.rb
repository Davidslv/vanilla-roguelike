# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::RegenerationComponent do
  it 'starts with no quiet turns counted' do
    expect(described_class.new.quiet_turns).to eq(0)
  end

  it 'has the :regeneration type' do
    expect(described_class.new.type).to eq(:regeneration)
  end

  it 'round-trips through to_hash and from_hash' do
    expect(described_class.from_hash(described_class.new(quiet_turns: 5).to_hash).quiet_turns).to eq(5)
  end

  it 'is given to a new player' do
    expect(Vanilla::EntityFactory.create_player(0, 0).has_component?(:regeneration)).to be(true)
  end

  it 'is registered, so Component.from_hash can rebuild it' do
    expect(Vanilla::Components::Component.get_class(:regeneration)).to eq(described_class)
  end
end
