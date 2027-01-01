# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Monsters are drawn over the grid from their RenderComponent, not stamped
# into cell.tile as 'M' (#186). So each monster can have its own glyph.
RSpec.describe 'Entity overlay', type: :integration do # rubocop:disable RSpec/DescribeClass -- draws the real map
  let(:game) { HeadlessGame.new(seed: 3) }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  before { game.start }

  def monsters = game.world.entities.values.select { |entity| entity.has_tag?(:monster) }

  def give_glyph(monster, glyph)
    monster.remove_component(:render)
    monster.add_component(Vanilla::Components::RenderComponent.new(character: glyph, color: :red))
  end

  def show_everything
    game.player.add_component(Vanilla::Components::DevModeComponent.new(fov_disabled: true))
  end

  def glyph_at(monster)
    position = monster.get_component(:position)
    game.drawn_at(position.row, position.column)
  end

  it 'draws two monsters with different glyphs' do
    show_everything
    first, second = monsters
    give_glyph(first, 'T')
    give_glyph(second, 'B')

    game.press('.')

    expect(glyph_at(first)).to eq('T')
    expect(glyph_at(second)).to eq('B')
  end

  it 'leaves the cell under a monster as floor' do
    game.press('.')

    monsters.each do |monster|
      position = monster.get_component(:position)
      expect(game.grid[position.row, position.column].tile).not_to eq(Vanilla::Support::TileType::MONSTER)
    end
  end

  it 'hides monsters the player cannot see' do
    visibility = game.player.get_component(:visibility)
    game.press('.')

    unseen = monsters.reject do |monster|
      position = monster.get_component(:position)
      visibility.tile_visible?(position.row, position.column)
    end
    expect(unseen).not_to be_empty
    unseen.each { |monster| expect(glyph_at(monster)).not_to eq('M') }
  end
end
