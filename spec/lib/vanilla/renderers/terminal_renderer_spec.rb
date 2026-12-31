# frozen_string_literal: true

require 'spec_helper'

# Covers the HUD lines above the maze. These were only checked by eye before,
# through a manual script (scripts/test_display.rb, now removed).
RSpec.describe Vanilla::Renderers::TerminalRenderer do
  subject(:renderer) { described_class.new(screen: screen) }

  let(:output) { StringIO.new }
  let(:screen) { Vanilla::Renderers::Screen.new(output: output) }
  let(:grid) { Vanilla::MapUtils::Grid.new(2, 3) }

  def hud_lines(dev_mode: nil)
    renderer.draw_grid(grid, 'BinaryTree', dev_mode: dev_mode)
    renderer.frame.first(4)
  end

  # #237: drawing builds a frame; only #present writes, through the screen.
  describe '#present' do
    it 'writes nothing while the frame is drawn' do
      renderer.draw_grid(grid, 'BinaryTree')
      renderer.write_lines(['- You see a goblin.'])

      expect(output.string).to eq('')
    end

    it 'writes the grid and the added lines in one synchronized frame' do
      renderer.draw_grid(grid, 'BinaryTree')
      renderer.write_lines(['- You see a goblin.'])

      renderer.present

      expect(output.string).to start_with("\e[?2026h").and include('+---+---+---+', '- You see a goblin.')
    end

    it 'starts a new frame on #clear' do
      renderer.write_lines(['old'])
      renderer.clear

      expect(renderer.frame).to eq([])
    end
  end

  # Proposal 014, #235: one label word per value, gold on screen, depth
  # spelled out so it can't be read as the character level.
  describe '#draw_grid' do
    before do
      renderer.set_game_info(seed: 12_345, difficulty: 2, turn: 14)
      renderer.set_player_health(current: 100, max: 100)
      renderer.player_gold = 10
      renderer.set_player_experience(level: 2, xp: 14)
      renderer.set_player_hunger(status: :ok)
    end

    it 'shows depth and turn on the first line' do
      expect(hud_lines[0]).to eq('Vanilla   Depth 2   Turn 14')
    end

    # A seed is usually 39 digits. On its own line it never wraps, and it is
    # shown whole because a shortened seed can't replay the game.
    it 'shows the whole seed on its own line under the player line' do
      expect(hud_lines[2]).to eq('Seed 12345')
    end

    it 'shows HP, gold, level and hunger on the second line' do
      expect(hud_lines[1]).to eq('HP 100/100   Gold 10   Lv 2 (XP 14/20)   Not hungry')
    end

    it 'names the hunger status when the player is hungry' do
      renderer.set_player_hunger(status: :hungry)

      expect(hud_lines[1]).to end_with('   Hungry')
    end

    it 'never says Level:, which read like the character level' do
      expect(hud_lines.join("\n")).not_to include('Level')
    end

    it 'marks HP as low at half health or below, in words' do
      renderer.set_player_health(current: 50, max: 100)

      expect(hud_lines[1]).to start_with('HP 50/100 (low)   Gold')
    end

    it 'marks HP as critical at a quarter or below' do
      renderer.set_player_health(current: 25, max: 100)

      expect(hud_lines[1]).to start_with('HP 25/100 (critical)   Gold')
    end

    it 'adds no cue above half health' do
      renderer.set_player_health(current: 51, max: 100)

      expect(hud_lines[1]).to start_with('HP 51/100   Gold')
    end

    it 'leaves grid size and algorithm out of normal play' do
      expect(hud_lines[3]).to eq('')
    end

    it 'shows grid size, algorithm and FOV state in dev mode' do
      dev_mode = instance_double(Vanilla::Components::DevModeComponent, fov_disabled: true)

      expect(hud_lines(dev_mode: dev_mode)[3]).to eq('Dev   Rows 2   Columns 3   Algorithm BinaryTree   FOV off')
    end
  end

  # The map's outer wall is always drawn, explored or not. Before #238 the
  # message box's top border hid the missing bottom edge.
  describe 'the map border with field of view on' do
    let(:nothing_seen) do
      instance_double(Vanilla::Components::VisibilityComponent, tile_visible?: false, tile_explored?: false)
    end

    def map_rows
      renderer.draw_grid(grid, 'BinaryTree', visibility: nothing_seen)
      renderer.frame.drop_while { |line| !line.start_with?('+---') }
    end

    it 'draws the bottom edge under unexplored cells' do
      expect(map_rows.last).to eq('+---+---+---+')
    end

    it 'draws the left and right edges on every cell row' do
      cell_rows = map_rows[1..].each_slice(2).map(&:first)
      expect(cell_rows).to all(start_with('|').and(end_with('|')))
    end
  end

  describe 'before game info is set' do
    it 'shows only the title and an empty player line' do
      expect(hud_lines.first(2)).to eq(['Vanilla', ''])
    end
  end
end
