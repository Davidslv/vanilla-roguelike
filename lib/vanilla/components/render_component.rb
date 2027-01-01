# frozen_string_literal: true

module Vanilla
  module Components
    # RenderComponent stores visual representation data for entities.
    # It defines how an entity appears in the rendering system, including
    # its character, color, and rendering layer (z-index).
    class RenderComponent < Component
      attr_reader :character, :color, :layer, :entity_type

      # Initialize a new render component
      # @param character [String] The character to display
      # @param color [Symbol, nil] The color to use, or nil for default
      # @param layer [Integer] The rendering layer (z-index)
      # @param entity_type [String, nil] The entity type, defaults to character
      # @raise [ArgumentError] If the character is not one visible character
      def initialize(character:, color: nil, layer: 0, entity_type: nil)
        # Any glyph: entities are drawn over the grid, not stored in it (#186)
        unless character.is_a?(String) && character.match?(/\A\S\z/)
          raise ArgumentError, "Invalid character: #{character.inspect}"
        end

        @character = character
        @color = color
        @layer = layer
        @entity_type = entity_type || character # Default entity_type to character if not provided
        super()
      end

      # Get the component type
      # @return [Symbol] The component type
      def type
        :render
      end

      # Convert to hash for serialization
      # @return [Hash] Serialized component data as hash
      def to_hash
        {
          character: @character,
          color: @color,
          layer: @layer,
          entity_type: @entity_type
        }
      end

      # Create a component from serialized data
      # @param hash [Hash] Serialized component data
      # @return [RenderComponent] The deserialized component
      def self.from_hash(hash)
        new(
          character: hash[:character],
          color: hash[:color],
          layer: hash[:layer] || 0,
          entity_type: hash[:entity_type]
        )
      end
    end

    # Register component within the module definition
    Component.register(RenderComponent)
  end
end

