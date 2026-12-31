# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    class RunAwayCommand < Command
      FLEE_CHANCE_MIN = 0.01  # 1%
      FLEE_CHANCE_MAX = 0.30  # 30%
      DIRECTION_OFFSETS = {
        north: [-1, 0],
        south: [1, 0],
        east: [0, 1],
        west: [0, -1]
      }.freeze

      attr_reader :player, :monster

      def initialize(player, monster)
        super()
        @player = player
        @monster = monster
        @logger = Vanilla::Logger.instance
        @logger.debug("[RunAwayCommand] Initializing run away command: player #{player&.id} from monster #{monster&.id}")
      end

      def execute(world)
        return if @executed

        unless @player && @monster
          @executed = true
          return
        end

        flee_chance = calculate_flee_chance
        @logger.info("[RunAwayCommand] Flee chance: #{(flee_chance * 100).round(2)}%")

        if rand < flee_chance && move_player_away(world)
          flee_succeeded(world)
        else
          flee_failed(world)
        end
        world.end_turn

        @executed = true
      end

      private

      def calculate_flee_chance
        # Random between 1-30%
        min = FLEE_CHANCE_MIN
        max = FLEE_CHANCE_MAX
        min + (rand * (max - min))
      end

      def flee_succeeded(world)
        world.emit_event(:combat_flee_success, { player_id: @player.id, monster_id: @monster.id })
        @logger.info("[RunAwayCommand] Player successfully fled from monster")
      end

      # A failed roll, or no cell to flee to: the monster gets an attack.
      def flee_failed(world)
        world.emit_event(:combat_flee_failed, { player_id: @player.id, monster_id: @monster.id })

        combat_system = find_system(world, Vanilla::Systems::CombatSystem)
        combat_system&.process_attack(@monster, @player)

        @logger.info("[RunAwayCommand] Player failed to flee, monster attacks")
      end

      # Step the player one cell away from the monster through MovementSystem,
      # so walls, collisions, FOV and level sync are handled as for any move.
      # Tries the directions that increase the distance to the monster, farthest first.
      # @return [Boolean] whether the player moved
      def move_player_away(world)
        movement_system = find_system(world, Vanilla::Systems::MovementSystem)
        player_pos = @player.get_component(:position)
        monster_pos = @monster.get_component(:position)
        return false unless movement_system && player_pos && monster_pos

        flee_directions(player_pos, monster_pos).any? do |direction|
          movement_system.move(@player, direction) == true
        end
      end

      def flee_directions(player_pos, monster_pos)
        current = distance(player_pos.row, player_pos.column, monster_pos)
        by_distance = DIRECTION_OFFSETS.map do |direction, (row_step, column_step)|
          [direction, distance(player_pos.row + row_step, player_pos.column + column_step, monster_pos)]
        end
        by_distance.select { |_direction, dist| dist > current }
                   .sort_by.with_index { |(_direction, dist), index| [-dist, index] }
                   .map(&:first)
      end

      # Squared straight-line distance, so the cell directly away from the
      # monster ranks above the cells to either side.
      def distance(row, column, monster_pos)
        ((row - monster_pos.row)**2) + ((column - monster_pos.column)**2)
      end

      def find_system(world, klass)
        world.systems.find { |system, _| system.is_a?(klass) }&.first
      end
    end
  end
end

