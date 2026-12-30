# frozen_string_literal: true

module Vanilla
  module Components
    # Lets an entity heal slowly over time (#184). Data only: the rules are in
    # RegenerationSystem.
    #
    # quiet_turns counts turns since the entity last healed or took damage.
    class RegenerationComponent < Component
      attr_accessor :quiet_turns

      def initialize(quiet_turns: 0)
        super()
        @quiet_turns = quiet_turns
      end

      def type
        :regeneration
      end

      def to_hash
        { type: type, quiet_turns: @quiet_turns }
      end

      def self.from_hash(hash)
        new(quiet_turns: hash[:quiet_turns])
      end
    end

    Component.register(RegenerationComponent)
  end
end
