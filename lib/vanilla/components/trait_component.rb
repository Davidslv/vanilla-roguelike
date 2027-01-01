# frozen_string_literal: true

module Vanilla
  module Components
    # A monster's trait, such as :erratic or :poison (#187). Data only: the
    # systems for each trait apply it (#188, #189, #190).
    class TraitComponent < Component
      attr_reader :name

      def initialize(name:)
        super()
        @name = name
      end

      def type
        :trait
      end

      def to_hash
        { type: type, name: @name }
      end

      def self.from_hash(hash)
        new(name: hash[:name].to_sym)
      end
    end

    Component.register(TraitComponent)
  end
end
