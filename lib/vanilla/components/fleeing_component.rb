# frozen_string_literal: true

module Vanilla
  module Components
    # A monster running from the player with stolen gold (#189). Data only:
    # MonsterAISystem walks it away, and CombatSystem drops stolen_gold with
    # its loot when it is killed.
    class FleeingComponent < Component
      attr_accessor :stolen_gold

      def initialize(stolen_gold: 0)
        super()
        @stolen_gold = stolen_gold
      end

      def type
        :fleeing
      end

      def to_hash
        { type: type, stolen_gold: @stolen_gold }
      end

      def self.from_hash(hash)
        new(stolen_gold: hash[:stolen_gold])
      end
    end

    Component.register(FleeingComponent)
  end
end
