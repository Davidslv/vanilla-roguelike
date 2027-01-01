# frozen_string_literal: true

module Vanilla
  module Systems
    class MonsterSystem < System
      MAX_MONSTERS = {
        1 => 2,
        2 => 4,
        3 => 6,
        4 => 8
      }.freeze

      # A kill is worth the monster's base XP (Vanilla::Monsters), plus
      # XP_PER_LEVEL for each dungeon level below the first (#181).
      DEFAULT_BASE_XP = 1
      XP_PER_LEVEL = 1
      BASE_HEALTH = 10
      HEALTH_PER_LEVEL = 2
      BASE_DAMAGE = 1

      attr_reader :monsters

      # @param monster_type [String]
      # @param level [Integer] the dungeon level
      # @return [Integer] XP a kill of this monster is worth
      def self.xp_value(monster_type, level)
        (Vanilla::Monsters.find(monster_type)&.base_xp || DEFAULT_BASE_XP) + (XP_PER_LEVEL * (level - 1))
      end

      def initialize(world, player:, logger: nil)
        super(world)
        @player = player
        @monsters = []
        @logger = logger || Vanilla::Logger.instance
      end

      # Spawn monsters based on the current level difficulty
      # @param level [Integer] The current difficulty level
      # @param grid [Vanilla::MapUtils::Grid] The grid to spawn monsters in
      def spawn_monsters(level, grid)
        @monsters.clear
        count = determine_monster_count(level)
        @logger.info("Spawning #{count} monsters at level #{level}")
        count.times { spawn_monster(level, grid) }
      end

      # Update monster states, removing dead ones
      # @param _delta_time [Float, nil] Unused, kept for system interface compatibility
      def update(_delta_time = nil)
        @monsters.reject! do |monster|
          health = monster.get_component(:health)
          dead = health.current_health <= 0
          if dead
            @world.remove_entity(monster.id)
            @world.current_level&.remove_entity(monster) # Safe check if level exists
            emit_event(:monster_despawned, { monster_id: monster.id })
            @logger.debug("Monster #{monster.id} despawned due to health reaching 0")
          end
          dead
        end
      end

      # Find a monster at a specific position
      # @param row [Integer] The row to check
      # @param column [Integer] The column to check
      # @return [Entity, nil] The monster at the position or nil if none
      def monster_at(row, column)
        @monsters.find do |monster|
          position = monster.get_component(:position)
          position.row == row && position.column == column
        end
      end

      # Check if the player has collided with a monster
      # @return [Boolean] True if a monster is at the player’s position
      def player_collision?
        player_pos = @player.get_component(:position)
        monster_at(player_pos.row, player_pos.column) != nil
      end

      private

      # Determine how many monsters to spawn based on level.
      # Draws from the global RNG (srand-pinned), never a private Random:
      # spawning must replay under the same seed — the determinism tripwire
      # spec guards this.
      # @param level [Integer] The current difficulty level
      # @return [Integer] The number of monsters to spawn
      def determine_monster_count(level)
        max = MAX_MONSTERS[level] || MAX_MONSTERS.values.last
        rand((max / 2.0).ceil..max)
      end

      # Spawn a single monster at a valid location
      # @param level [Integer] The current difficulty level
      # @param grid [Vanilla::MapUtils::Grid] The grid to spawn the monster in
      # @return [Entity, nil] The spawned monster or nil if no valid location
      def spawn_monster(level, grid)
        cell = find_spawn_location(grid)
        return nil unless cell

        kind = choose_kind(level)
        health = BASE_HEALTH + (level * HEALTH_PER_LEVEL) + kind.extra_health
        damage = BASE_DAMAGE + (level / 2) + kind.extra_damage
        monster_type = kind.name

        monster = Vanilla::EntityFactory.create_monster(monster_type, cell.row, cell.column, health, damage,
                                                        xp_value: self.class.xp_value(monster_type, level),
                                                        glyph: kind.glyph, trait: kind.trait)
        @monsters << monster
        @world.add_entity(monster) # Add to World entities, Level sync happens later
        @logger.info("Spawned #{monster_type} at [#{cell.row}, #{cell.column}] with #{health} HP and #{damage} damage")

        # Emit event for Goal 2 integration
        # monster_type is in the payload so run-to-run comparisons (the
        # determinism tripwire, replay tapes) can see type divergence, not
        # just position divergence.
        emit_event(:monster_spawned,
                   { monster_id: monster.id, monster_type: monster_type,
                     position: { row: cell.row, column: cell.column } })

        monster
      end

      # Find a valid spawn location for a monster
      # @param grid [Vanilla::MapUtils::Grid] The grid to search for a spawn location
      # @return [Cell, nil] A suitable cell or nil if none available
      def find_spawn_location(grid)
        walkable_cells = []
        grid.each_cell do |cell|
          next unless cell.tile == Vanilla::Support::TileType::EMPTY

          player_pos = @player.get_component(:position)
          distance = (cell.row - player_pos.row).abs + (cell.column - player_pos.column).abs
          next if distance < 5 # Ensure distance from player

          has_nearby_monster = @monsters.any? do |m|
            m_pos = m.get_component(:position)
            nearby_distance = (cell.row - m_pos.row).abs + (cell.column - m_pos.column).abs
            nearby_distance < 3
          end
          next if has_nearby_monster # Avoid clustering

          walkable_cells << cell
        end
        walkable_cells.empty? ? nil : walkable_cells.sample
      end

      # A monster for this floor, weighted among those allowed there
      # @param level [Integer] the dungeon level
      # @return [Vanilla::Monsters::Kind]
      def choose_kind(level)
        kinds = Vanilla::Monsters.at_depth(level)
        # rand * total, not rand(total): Kernel#rand truncates a Float max to
        # an Integer (rand(1.0) is always 0), which would collapse the roll.
        roll = rand * kinds.sum(&:weight)
        running_total = 0
        kinds.each do |kind|
          running_total += kind.weight
          return kind if roll < running_total
        end
        kinds.last
      end
    end
  end
end
