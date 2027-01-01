# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    # Drives hostile monsters to hunt the player.
    #
    # Monsters act once per turn, after the player: on turn_ended, which a
    # player action that takes time emits once it has run. Free actions end no
    # turn, so monsters stand still for them (#224). Acting every frame, before
    # the player's move command ran, let a monster and the player swap cells
    # without a fight (#229).
    #
    # Each monster that can SEE a hostile target (line of sight via its
    # VisibilityComponent, refreshed by FOVSystem) takes one step toward that
    # target along the maze's shortest path, descending a Dijkstra distance
    # field rooted at the target. A step into the player's cell is a bump:
    # MovementSystem refuses it and emits entities_collided, which raises the
    # Fight/Run menu (see #player_monster_pair in MessageSystem).
    #
    # Scope (Phase 2, Proposal 011): monsters target the PLAYER only. Targeting
    # is gated by Vanilla::Factions.hostile?, so extending to arbitrary hostile
    # factions (monster infighting, allied NPCs) is a later, small change.
    #
    # Movement traits (#188): a monster with :slow (the zombie) acts only on
    # even turns. A monster with :erratic (the bat) takes a random step
    # ERRATIC_CHANCE of the time instead of heading for its target. A monster
    # with a FleeingComponent (a cutpurse with stolen gold, #189) walks away.
    class MonsterAISystem < System
      ERRATIC_CHANCE = 0.5

      def initialize(world)
        super
        @world.subscribe(:turn_ended, self)
      end

      def handle_event(event_type, data)
        act(data[:turn]) if event_type == :turn_ended
      end

      private

      # One step for every monster that can see the player.
      # @param turn [Integer] the turn that just ended
      def act(turn)
        target = @world.find_entity_by_tag(:player)
        return unless target

        grid = @world.grid
        return unless grid

        target_cell = cell_for(grid, target)
        return unless target_cell

        # Distance from the target to every reachable cell; monsters walk down it.
        distances = target_cell.distances

        monsters.each do |monster|
          next unless Vanilla::Factions.hostile?(monster, target)
          next unless can_see?(monster, target)
          next if resting?(monster, turn)

          if monster.has_component?(:fleeing)
            step_away(monster, grid, distances)
          elsif erratic_step?(monster)
            step_randomly(monster, grid)
          else
            step_toward(monster, grid, distances)
          end
        end
      end

      # @return [Symbol, nil] the monster's trait, such as :slow
      def trait(monster)
        monster.get_component(:trait)&.name
      end

      # A slow monster skips every odd turn.
      def resting?(monster, turn)
        trait(monster) == :slow && turn.to_i.odd?
      end

      # Rolls only for erratic monsters, so other monsters use no randomness.
      def erratic_step?(monster)
        trait(monster) == :erratic && rand < ERRATIC_CHANCE
      end

      # Move the monster to any cell linked to its own.
      def step_randomly(monster, grid)
        monster_cell = cell_for(grid, monster)
        next_cell = monster_cell&.links&.sample
        return unless next_cell

        direction = direction_between(monster_cell, next_cell)
        movement_system&.move(monster, direction) if direction
      end

      # A thief with stolen gold (#189) climbs the distance field instead.
      def step_away(monster, grid, distances)
        monster_cell = cell_for(grid, monster)
        current_distance = monster_cell && distances[monster_cell]
        return unless current_distance

        next_cell = monster_cell.links.select { |cell| distances[cell] }.max_by { |cell| distances[cell] }
        return unless next_cell && distances[next_cell] > current_distance

        direction = direction_between(monster_cell, next_cell)
        movement_system&.move(monster, direction) if direction
      end

      # Living, hunt-capable monsters (have position, movement, sight and faction).
      # @return [Array<Entity>]
      def monsters
        entities_with(:position, :movement, :visibility, :faction).select do |entity|
          entity.has_tag?(:monster)
        end
      end

      # Whether the monster currently has line of sight to the target's tile.
      # @return [Boolean]
      def can_see?(monster, target)
        visibility = monster.get_component(:visibility)
        position = target.get_component(:position)
        visibility.tile_visible?(position.row, position.column)
      end

      # Move the monster one cell down the distance gradient toward the target.
      def step_toward(monster, grid, distances)
        monster_cell = cell_for(grid, monster)
        return unless monster_cell

        current_distance = distances[monster_cell]
        return unless current_distance # target unreachable from the monster's cell

        next_cell = monster_cell.links
                                .select { |cell| distances[cell] }
                                .min_by { |cell| distances[cell] }
        return unless next_cell && distances[next_cell] < current_distance

        direction = direction_between(monster_cell, next_cell)
        return unless direction

        movement_system&.move(monster, direction)
      end

      # Resolve the cardinal direction from a cell to one of its linked neighbours.
      # @return [Symbol, nil]
      def direction_between(from_cell, to_cell)
        return :north if to_cell == from_cell.north
        return :south if to_cell == from_cell.south
        return :east if to_cell == from_cell.east
        return :west if to_cell == from_cell.west

        nil
      end

      # @return [Cell, nil] the grid cell an entity currently occupies
      def cell_for(grid, entity)
        position = entity.get_component(:position)
        grid[position.row, position.column]
      end

      # The MovementSystem actually executes (and validates) the step, keeping
      # all grid/tile bookkeeping in one place. Looked up the same way commands
      # locate sibling systems.
      def movement_system
        @movement_system ||= @world.systems.find do |system, _priority|
          system.is_a?(Vanilla::Systems::MovementSystem)
        end&.first
      end
    end
  end
end
