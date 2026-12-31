# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    class LootSystem < System
      EQUIPMENT_CHANCE = 0.1

      def initialize(world)
        super(world)
        @logger = Vanilla::Logger.instance
      end

      # Generate loot when a monster dies
      # @param depth [Integer] the current level, which gates the equipment that can drop
      # @return [Hash] Loot hash with :gold (Integer) and :items (Array) keys
      def generate_loot(depth: 1)
        loot = { gold: 0, items: [] }

        # 90% chance for gold (1-10 coins)
        if rand < 0.9
          loot[:gold] = rand(1..10)
        end

        # 30% chance for apple
        if rand < 0.3
          loot[:items] << create_apple
        end

        # 10% chance for one piece of equipment found at this depth
        if rand < EQUIPMENT_CHANCE
          loot[:items] << Vanilla::Equipment.build(Vanilla::Equipment.drop_for(depth, rand))
        end

        @logger.debug("[LootSystem] Generated loot: #{loot[:gold]} gold, #{loot[:items].size} items")
        loot
      end

      # Create an apple entity
      # @return [Entity] Apple entity with consumable component
      def create_apple
        apple = Vanilla::Entities::Entity.new
        apple.name = "Apple"
        
        # Add item component
        apple.add_component(Vanilla::Components::ItemComponent.new(
          name: "Apple",
          item_type: :food,
          stackable: false
        ))
        
        # Add consumable component with heal effect
        apple.add_component(Vanilla::Components::ConsumableComponent.new(
          charges: 1,
          effects: [
            { type: :heal, amount: 20 }, # Restore 20 HP
            { type: :nourish, amount: Vanilla::Hunger::APPLE_FOOD }
          ],
          auto_identify: true
        ))
        
        apple
      end
    end
  end
end

