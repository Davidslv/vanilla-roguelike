# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # Equip or unequip an item from the inventory (#180). Takes a turn only if it happens.
    class EquipItemCommand < Command
      attr_reader :entity, :item

      def initialize(entity, item)
        super()
        @entity = entity
        @item = item
      end

      # @return [Boolean] true if the item was equipped or unequipped
      def execute(world)
        return false if @executed

        @executed = true
        system = world.systems.find { |s, _| s.is_a?(Vanilla::Systems::EquipmentSystem) }&.first
        unless system
          @logger.error("[EquipItemCommand] No EquipmentSystem found")
          return false
        end

        done = system.toggle_equip(@entity, @item)
        world.end_turn if done
        done
      end
    end
  end
end
