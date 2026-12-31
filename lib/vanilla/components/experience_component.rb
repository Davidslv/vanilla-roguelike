# frozen_string_literal: true

module Vanilla
  module Components
    # Experience for an entity (#181). Data only: ProgressionSystem applies
    # the rules.
    #
    # - level and xp are what the entity has earned (the player).
    # - xp_value is what the entity is worth to whoever kills it (monsters).
    class ExperienceComponent < Component
      attr_accessor :level, :xp
      attr_reader :xp_value

      def initialize(level: 1, xp: 0, xp_value: 0)
        super()
        @level = level
        @xp = xp
        @xp_value = xp_value
      end

      def type
        :experience
      end

      def to_hash
        { type: type, level: @level, xp: @xp, xp_value: @xp_value }
      end

      def self.from_hash(hash)
        new(level: hash[:level], xp: hash[:xp], xp_value: hash[:xp_value])
      end
    end

    Component.register(ExperienceComponent)
  end
end
