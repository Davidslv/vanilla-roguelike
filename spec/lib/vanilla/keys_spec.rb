# frozen_string_literal: true

require 'spec_helper'

# #238 (Proposal 014, key map): the hint line is built from one key table, and
# every key it names must work on the map.
RSpec.describe Vanilla::Keys do
  let(:world) { Vanilla::World.new }
  let(:player) { Vanilla::EntityFactory.create_player(0, 0) }
  let(:input_handler) { Vanilla::InputHandler.new(world) }

  before { world.add_entity(player) }

  it 'builds the map hint from the table' do
    expect(described_class.hint(described_class::MAP)).to eq('hjkl move   . rest   i items   p messages   ? help   q quit')
  end

  it 'lists only keys the input handler acts on' do
    keys = (described_class::MAP + described_class::MAP_MORE).flat_map(&:keys)
    ignored = keys.select { |key| input_handler.send(:process_command, key, player).is_a?(Vanilla::Commands::NullCommand) }

    expect(ignored).to be_empty
  end

  it 'names every key in a binding by its label' do
    expect(described_class::MAP.map(&:label)).to all(be_a(String).and(satisfy { |label| !label.empty? }))
  end
end
