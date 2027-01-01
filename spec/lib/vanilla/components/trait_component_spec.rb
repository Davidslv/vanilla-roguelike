# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::TraitComponent do
  it 'holds a trait name' do
    expect(described_class.new(name: :erratic).name).to eq(:erratic)
  end

  it 'round-trips through a hash' do
    component = described_class.from_hash(described_class.new(name: :poison).to_hash)

    expect([component.type, component.name]).to eq([:trait, :poison])
  end
end
