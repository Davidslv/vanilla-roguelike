# frozen_string_literal: true

module Vanilla
  module Systems
    # Turns kills into levels (#182). CombatSystem emits experience_gained
    # when a kill is worth XP. This system adds it to the killer and emits
    # level_up for each threshold crossed. Each new level raises max HP,
    # attack and (on even levels) defense (#183).
    class ProgressionSystem < System
      def initialize(world)
        super(world)
        @world.subscribe(:experience_gained, self)
      end

      # Progression moves on kills, not frames.
      def update(_delta_time); end

      def handle_event(event_type, data)
        return unless event_type == :experience_gained

        entity = @world.get_entity(data[:killer_id])
        experience = entity&.get_component(:experience)
        return unless experience

        experience.xp += data[:xp]
        level_up(entity, experience) while experience.xp >= Vanilla::Progression.xp_for_next_level(experience.level)
      end

      private

      def level_up(entity, experience)
        experience.level += 1
        raise_health(entity.get_component(:health))
        raise_combat(entity.get_component(:combat), experience.level)
        emit_event(:level_up, { entity_id: entity.id, level: experience.level })
      end

      def raise_health(health)
        return unless health

        health.max_health += Vanilla::Progression::HP_PER_LEVEL
        health.current_health += Vanilla::Progression::HP_PER_LEVEL
      end

      def raise_combat(combat, level)
        return unless combat

        combat.attack_power += Vanilla::Progression::ATTACK_PER_LEVEL
        combat.defense += Vanilla::Progression.defense_gain(level)
      end
    end
  end
end
