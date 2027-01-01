# frozen_string_literal: true

module Vanilla
  module Systems
    # Slow natural healing (#184, Proposal 013). An entity with a
    # RegenerationComponent heals HEAL_AMOUNT after INTERVAL turns without
    # taking damage. Any damage starts the count again. A starving entity
    # does not heal.
    #
    # A monster with the :regenerate trait (the troll, #190) heals
    # HEAL_AMOUNT every turn instead, hit or not.
    class RegenerationSystem < System
      INTERVAL = 8
      HEAL_AMOUNT = 1
      REGENERATE_TRAIT = :regenerate

      def initialize(world)
        super(world)
        @world.subscribe(:turn_ended, self)
        @world.subscribe(:combat_damage, self)
        @world.subscribe(:starvation_damage, self)
        @world.subscribe(:poison_damage, self)
      end

      # Regeneration moves on turns, not frames.
      def update(_delta_time); end

      def handle_event(event_type, data)
        case event_type
        when :turn_ended then end_turn
        when :combat_damage then hurt(data[:target_id])
        when :starvation_damage, :poison_damage then hurt(data[:entity_id])
        end
      end

      private

      def end_turn
        entities_with(:regeneration, :health).each { |entity| tick(entity) }
        regenerators.each { |entity| heal(entity) }
      end

      def regenerators
        entities_with(:trait, :health).select { |entity| entity.get_component(:trait).name == REGENERATE_TRAIT }
      end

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
