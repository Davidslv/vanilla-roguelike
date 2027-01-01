# frozen_string_literal: true

module Vanilla
  module Components
    # An entity that is poisoned (#189). Data only: MonsterTraitSystem deals
    # the damage each turn and takes the component off when turns_left runs out.
    class PoisonComponent < Component
      attr_accessor :turns_left

      def initialize(turns_left:)
        super()
        @turns_left = turns_left
      end

      def type
        :poison
      end

      def to_hash
        { type: type, turns_left: @turns_left }
      end

      def self.from_hash(hash)
        new(turns_left: hash[:turns_left])
      end
    end

    Component.register(PoisonComponent)
  end
end
