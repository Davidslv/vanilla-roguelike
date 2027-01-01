# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/headless_game'

# Issue #229: the player and a monster could swap cells without a fight.
# Monsters moved before the player's move command ran, and combat was only
# detected after both moves, so neither cell ever held two creatures.
RSpec.describe 'Bumping into monsters', type: :integration do # rubocop:disable RSpec/DescribeClass -- a flow across commands, systems and the menu
  let(:keys) { { north: 'k', south: 'j', east: 'l', west: 'h' } }

  after do
    game.cleanup
    Vanilla::ServiceRegistry.clear
  end

  def position_of(entity)
    position = entity.get_component(:position)
    [position.row, position.column]
  end

  def monsters
    game.world.entities.values.select { |e| e.has_tag?(:monster) }
  end

  # Moves in one key press that exchanged two entities' cells, as
  # [from, to] pairs (events themselves are too big to print in a failure).
  def swaps_in(moves)
    moves.combination(2).filter_map do |a, b|
      next unless a.data[:old_position] == b.data[:new_position] && a.data[:new_position] == b.data[:old_position]

      [a.data[:old_position], a.data[:new_position]]
    end
  end

  context 'with the seed and keys from the reported run' do
    let(:game) { HeadlessGame.new(seed: 192_443_229_114_273_934_045_147_824_572_330_136_675) }

    it 'never lets the player and a monster swap cells' do
      game.start
      swaps = 'jkjkjkllllljkljkjk'.chars.flat_map do |key|
        before = game.events(:entity_moved).size
        game.press(key)
        swaps_in(game.events(:entity_moved).drop(before))
      end

      expect(swaps).to be_empty
    end
  end

  context 'with one monster next to the player' do
    let(:game) { HeadlessGame.new(seed: 20_261_003) }
    let(:monster) { monsters.first }

    def player_cell
      game.grid[*game.player_position]
    end

    def open_direction
      keys.keys.find { |dir| player_cell.public_send(dir) && player_cell.linked?(player_cell.public_send(dir)) }
    end

    def walled_direction
      keys.keys.find { |dir| !(player_cell.public_send(dir) && player_cell.linked?(player_cell.public_send(dir))) }
    end

    # Keep one monster and stand it on the cell next to the player.
    def place_monster(cell)
      monsters.drop(1).each do |extra|
        game.world.remove_entity(extra.id)
        game.current_level.remove_entity(extra)
      end
      monster.get_component(:position).set_position(cell.row, cell.column)
      game.current_level.add_entity(monster) unless game.current_level.entities.include?(monster)
      game.current_level.update_grid_with_entities
    end

    before do
      game.start
      game.flush_pending_events
    end

    it 'opens the Fight/Run menu when the player walks into it, and nobody moves' do
      direction = open_direction
      target = player_cell.public_send(direction)
      place_monster(target)
      start = game.player_position

      game.press(keys[direction])

      expect(game.player_position).to eq(start)
      expect(position_of(monster)).to eq([target.row, target.column])
      expect(game.selection_mode?).to be(true)
      expect(game.events(:entities_collided)).not_to be_empty
    end

    it 'fights when the player picks Attack from the menu' do
      direction = open_direction
      place_monster(player_cell.public_send(direction))

      game.press(keys[direction])
      game.press('1')

      expect(game.events(:combat_attack)).not_to be_empty
    end

    it 'clears a monster killed by a bump-started fight from the map' do
      direction = open_direction
      target = player_cell.public_send(direction)
      place_monster(target)
      monster.get_component(:health).current_health = 1

      glyph = monster.get_component(:render).character
      game.press(keys[direction])
      expect(game.drawn_at(target.row, target.column)).to eq(glyph)
      game.press('1')

      expect(game.world.get_entity(monster.id)).to be_nil
      expect(game.drawn_at(target.row, target.column)).not_to eq(glyph)
    end

    it 'does not move the monster on a free action' do
      direction = open_direction
      target = player_cell.public_send(direction)
      far = target.public_send(direction)
      place_monster(far && target.linked?(far) ? far : target)
      before = position_of(monster)

      game.press(keys[walled_direction])

      expect(game.turn).to eq(0)
      expect(position_of(monster)).to eq(before)
    end
  end
end
