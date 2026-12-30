# frozen_string_literal: true

module Vanilla
  module Systems
    # Turns kills into levels (#182). CombatSystem emits experience_gained
    # when a kill is worth XP. This system adds it to the killer and emits
    # level_up for each threshold crossed.
    class ProgressionSystem < System
      def initialize(world)
        super(world)
        @world.subscribe(:experience_gained, self)
      end

      # Progression moves on kills, not frames.
      def update(_delta_time); end

      def handle_event(event_type, data)
        return unless event_type == :experience_gained

        experience = @world.get_entity(data[:killer_id])&.get_component(:experience)
        return unless experience

        experience.xp += data[:xp]
        level_up(data[:killer_id], experience) while experience.xp >= Vanilla::Progression.xp_for_next_level(experience.level)
      end

      private

      def level_up(entity_id, experience)
        experience.level += 1
        emit_event(:level_up, { entity_id: entity_id, level: experience.level })
      end
    end
  end
end
