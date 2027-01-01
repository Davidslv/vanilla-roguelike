# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Components::RenderComponent do
  before do
    # Reset component registry to avoid test interference
    allow(Vanilla::Components::Component).to receive(:component_classes).and_return({})
    # Register component for testing
    Vanilla::Components::Component.register(described_class)
  end

  describe '#initialize' do
    # Entities are drawn over the grid (#186), so a glyph needn't be a map tile
    it 'accepts any single visible character' do
      expect(described_class.new(character: 'T').character).to eq('T')
    end

    it 'rejects an empty, blank or longer glyph' do
      ['', ' ', 'AB', nil].each do |glyph|
        expect { described_class.new(character: glyph) }.to raise_error(ArgumentError)
      end
    end

    it 'sets character, color, and layer' do
      component = described_class.new(character: '@', color: :red, layer: 5)
      expect(component.character).to eq('@')
      expect(component.color).to eq(:red)
      expect(component.layer).to eq(5)
    end

    it 'defaults layer to 0' do
      component = described_class.new(character: '@')
      expect(component.layer).to eq(0)
    end

    it 'defaults color to nil' do
      component = described_class.new(character: '@')
      expect(component.color).to be_nil
    end

    it 'defaults entity_type to character if not provided' do
      component = described_class.new(character: '@')
      expect(component.entity_type).to eq('@')
    end

    it 'allows specifying entity_type' do
      component = described_class.new(character: '@', entity_type: 'player')
      expect(component.entity_type).to eq('player')
    end
  end

  describe '#type' do
    it 'returns :render' do
      component = described_class.new(character: '@')
      expect(component.type).to eq(:render)
    end
  end

  describe '#to_hash' do
    it 'serializes render component data' do
      component = described_class.new(character: '@', color: :blue, layer: 3, entity_type: 'player')
      expect(component.to_hash).to eq(
        {
          character: '@',
          color: :blue,
          layer: 3,
          entity_type: 'player'
        }
      )
    end
  end

  describe '.from_hash' do
    it 'deserializes render component data' do
      hash = {
        character: '@',
        color: :green,
        layer: 7,
        entity_type: 'monster'
      }

      component = described_class.from_hash(hash)
      expect(component.character).to eq('@')
      expect(component.color).to eq(:green)
      expect(component.layer).to eq(7)
      expect(component.entity_type).to eq('monster')
    end

    it 'handles missing layer in hash' do
      hash = {
        character: '@',
        color: :yellow
      }

      component = described_class.from_hash(hash)
      expect(component.character).to eq('@')
      expect(component.color).to eq(:yellow)
      expect(component.layer).to eq(0) # Default value
      expect(component.entity_type).to eq('@') # Default to character
    end
  end
end
