# frozen_string_literal: true

module Vanilla
  module Systems
    # Slow natural healing (#184, Proposal 013). An entity with a
    # RegenerationComponent heals HEAL_AMOUNT after INTERVAL turns without
    # taking damage. Any damage starts the count again. A starving entity
    # does not heal.
    class RegenerationSystem < System
      INTERVAL = 8
      HEAL_AMOUNT = 1

      def initialize(world)
        super(world)
        @world.subscribe(:turn_ended, self)
        @world.subscribe(:combat_damage, self)
        @world.subscribe(:starvation_damage, self)
      end

      # Regeneration moves on turns, not frames.
      def update(_delta_time); end

      def handle_event(event_type, data)
        case event_type
        when :turn_ended then entities_with(:regeneration, :health).each { |entity| tick(entity) }
        when :combat_damage then hurt(data[:target_id])
        when :starvation_damage then hurt(data[:entity_id])
        end
      end

      private

      def tick(entity)
        regeneration = entity.get_component(:regeneration)
        regeneration.quiet_turns += 1
        return if regeneration.quiet_turns < INTERVAL

        regeneration.quiet_turns = 0
        heal(entity)
      end

      def heal(entity)
        health = entity.get_component(:health)
        return if health.current_health >= health.max_health || starving?(entity)

        health.current_health += HEAL_AMOUNT
        emit_event(:health_regenerated, { entity_id: entity.id, amount: HEAL_AMOUNT, current_health: health.current_health })
      end

      def hurt(entity_id)
        regeneration = @world.get_entity(entity_id)&.get_component(:regeneration)
        regeneration.quiet_turns = 0 if regeneration
      end

      def starving?(entity)
        nutrition = entity.get_component(:nutrition)
        nutrition && Vanilla::Hunger.status(nutrition.food_left) == :starving
      end
    end
  end
end
