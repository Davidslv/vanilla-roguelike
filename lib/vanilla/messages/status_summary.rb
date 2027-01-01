# frozen_string_literal: true

require_relative 'words'

module Vanilla
  module Messages
    # What t says (#244, Proposal 014): the whole situation as one line, in
    # every presentation. Dawncaster's turn summary; COGA 4.7.5.
    #
    #   HP 99 of 100. Gold 10. Depth 1. Not hungry. 1 monster in view: orc,
    #   2 east. Stairs not found yet.
    module StatusSummary
      module_function

      # @param world [World]
      # @return [String]
      def text(world)
        player = world.find_entity_by_tag(:player)
        return '' unless player

        [health(player), gold(player), depth(world), hunger(player), monsters(world, player), stairs(world, player)]
          .compact.join(' ')
      end

      def health(player)
        health = player.get_component(:health)
        I18n.t('summary.hp', current: health.current_health, max: health.max_health) if health
      end

      def gold(player)
        I18n.t('summary.gold', gold: player.get_component(:currency)&.value || 0)
      end

      def depth(world)
        I18n.t('summary.depth', depth: world.current_level&.difficulty || 1)
      end

      def hunger(player)
        nutrition = player.get_component(:nutrition)
        return unless nutrition

        label = Vanilla::Hunger.label(Vanilla::Hunger.status(nutrition.food_left))
        label ? I18n.t('summary.hunger', label: label) : I18n.t('summary.not_hungry')
      end

      # "1 monster in view: orc, 2 east." or "No monsters in view."
      def monsters(world, player)
        visibility = player.get_component(:visibility)
        origin = player.get_component(:position)
        seen = world.query_entities([:position]).select do |entity|
          position = entity.get_component(:position)
          entity.has_tag?(:monster) && (visibility.nil? || visibility.tile_visible?(position.row, position.column))
        end
        return I18n.t('summary.none_in_view') if seen.empty?

        list = seen.map { |monster| "#{Words.noun(monster.name)}, #{direction(origin, monster.get_component(:position))}" }
        I18n.t('summary.in_view', count: seen.size, list: list.join('; '))
      end

      # "2 east", "1 north, 3 west"
      def direction(from, to)
        rows = to.row - from.row
        columns = to.column - from.column
        parts = []
        parts << "#{rows.abs} #{I18n.t(rows.negative? ? 'summary.north' : 'summary.south')}" unless rows.zero?
        parts << "#{columns.abs} #{I18n.t(columns.negative? ? 'summary.west' : 'summary.east')}" unless columns.zero?
        parts.join(', ')
      end

      def stairs(world, player)
        stairs = world.find_entity_by_tag(:stairs)&.get_component(:position)
        visibility = player.get_component(:visibility)
        found = stairs && (visibility.nil? || visibility.tile_explored?(stairs.row, stairs.column))
        I18n.t(found ? 'summary.stairs_found' : 'summary.stairs_not_found')
      end
    end
  end
end
