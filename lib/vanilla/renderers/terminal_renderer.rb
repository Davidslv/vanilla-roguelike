# frozen_string_literal: true

module Vanilla
  module Renderers
    # The TerminalRenderer class handles drawing the game state to the terminal.
    # It's responsible for clearing the screen and rendering the game grid (e.g., maze layout)
    # as ASCII art, showing walls, paths, and tiles.
    # This class is part of the rendering system, taking data from the game world
    # and presenting it visually in a simple, text-based format.

    class TerminalRenderer < Renderer
      # Separates the values on the status lines (#235).
      FIELD_GAP = '   '
      # HP cues, in words so they read without colour (Proposal 014).
      HP_CUES = [[0.25, 'critical'], [0.5, 'low']].freeze
      NOT_HUNGRY = 'Not hungry'

      # The player's gold, shown on the status line (#235).
      attr_writer :player_gold

      def initialize
        @seed = nil
        @difficulty = nil
        @turn = nil
        @player_gold = nil
        @player_health = nil
        @player_max_health = nil
        @player_hunger = nil
        @player_experience = nil
      end

      def set_game_info(seed:, difficulty:, turn: nil)
        @seed = seed
        @difficulty = difficulty
        @turn = turn
      end

      def set_player_health(current:, max:)
        @player_health = current
        @player_max_health = max
      end

      # @param status [Symbol] from Vanilla::Hunger.status
      def set_player_hunger(status:)
        @player_hunger = status
      end

      # @param level [Integer] the player's experience level
      # @param xp [Integer] total XP earned
      def set_player_experience(level:, xp:)
        @player_experience = { level: level, xp: xp }
      end

      # --- Core Lifecycle Methods ---
      def draw_grid(grid, algorithm, visibility: nil, dev_mode: nil)
        Vanilla::Logger.instance.warn("[TerminalRenderer] Drawing grid with algorithm: #{algorithm}")

        fov_active = visibility && !dev_mode&.fov_disabled
        output = [game_line, player_line, seed_line, dev_line(grid, algorithm, dev_mode), ''].compact

        # Draw the top border: +---+---+... based on column count
        top_border = "+"
        grid.columns.times { top_border += "---+"; }
        output << top_border

        # For each row, draw cells and walls below them
        grid.rows.times do |row|
          row_cells = "|" # Start with left border
          row_walls = "+" # Start with corner
          grid.columns.times do |col|
            cell = grid[row, col]

            # Determine visibility state
            if fov_active
              is_visible = visibility.tile_visible?(row, col)
              is_explored = visibility.tile_explored?(row, col)

              if is_visible
                # Currently visible - render normally
                row_cells += " #{cell.tile || '.'} "
              elsif is_explored
                # Explored but not visible - render dimmed (walls only, no entities)
                # Show the terrain but replace entities with floor
                tile_char = dimmed_tile_for_cell(cell)
                row_cells += " #{tile_char} "
              else
                # Unexplored - render as blank
                row_cells += "   "
              end

              # Walls rendering
              if is_visible || is_explored
                # Show walls if tile has been explored
                row_cells += col == grid.columns - 1 ? "|" : (cell.linked?(cell.east) ? " " : "|")
                row_walls += cell.linked?(cell.south) ? "   +" : "---+"
              else
                # Unexplored walls
                row_cells += col == grid.columns - 1 ? "|" : " "
                row_walls += "   +"
              end
            else
              # FOV disabled - render normally
              row_cells += " #{cell.tile || '.'} "
              row_cells += col == grid.columns - 1 ? "|" : (cell.linked?(cell.east) ? " " : "|")
              row_walls += cell.linked?(cell.south) ? "   +" : "---+"
            end
          end
          output << row_cells # e.g., "| . | @ |"
          output << row_walls # e.g., "+---+   +"
        end

        print output.join("\n") + "\n" # Combine lines and print with final newline
      end

      def clear
        system("clear")
      end

      def present
        # TODO: To be decided ...
        # Currently the program is using #draw_grid to print the grid to the terminal
        # but it might be better to use #present to print the grid to the terminal
        # and #draw_grid to draw the grid to the screen buffer
        #
        # This will allow us to use the same code for both terminal and graphical output
        # and we can just swap out the #present method for a different implementation
        # for graphical output
      end

      private

      # "Vanilla   Depth 2   Turn 14"
      def game_line
        parts = ['Vanilla']
        parts << "Depth #{@difficulty}" if @difficulty
        parts << "Turn #{@turn}" if @turn
        parts.join(FIELD_GAP)
      end

      # The whole seed, on its own line so 39 digits never wrap. Players put it
      # in bug reports to replay a game, so it is never shortened.
      def seed_line
        "Seed #{@seed}" if @seed
      end

      # "HP 40/100 (low)   Gold 10   Lv 2 (XP 14/20)   Not hungry"
      def player_line
        return '' unless @player_health && @player_max_health

        parts = [health_label]
        parts << "Gold #{@player_gold}" if @player_gold
        parts << experience_label if @player_experience
        parts << (Vanilla::Hunger.label(@player_hunger) || NOT_HUNGRY) if @player_hunger
        parts.join(FIELD_GAP)
      end

      # Grid size and algorithm matter to developers, not players: dev mode only.
      def dev_line(grid, algorithm, dev_mode)
        return nil unless dev_mode

        fov = dev_mode.fov_disabled ? 'FOV off' : 'FOV on'
        ['Dev', "Rows #{grid.rows}", "Columns #{grid.columns}", "Algorithm #{algorithm}", fov].join(FIELD_GAP)
      end

      def health_label
        label = "HP #{@player_health}/#{@player_max_health}"
        share = @player_health.to_f / @player_max_health
        cue = HP_CUES.find { |limit, _word| share <= limit }&.last
        cue ? "#{label} (#{cue})" : label
      end

      # "Lv 2 (XP 14/20)": level, total XP and the total needed for the next level.
      def experience_label
        level = @player_experience[:level]
        "Lv #{level} (XP #{@player_experience[:xp]}/#{Vanilla::Progression.xp_for_next_level(level)})"
      end

      # Get dimmed tile character for explored but not visible cells
      # Shows terrain but not entities
      def dimmed_tile_for_cell(cell)
        tile = cell.tile

        # Check if tile represents an entity (player, monster, stairs)
        # These should be hidden when not visible
        case tile
        when Vanilla::Support::TileType::PLAYER,
             Vanilla::Support::TileType::MONSTER,
             Vanilla::Support::TileType::STAIRS
          # Replace entities with floor/empty
          Vanilla::Support::TileType::FLOOR
        else
          # Keep terrain tiles (floor, walls, etc.)
          tile || '.'
        end
      end
    end
  end
end
