# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # r on the map, with speech on: say the last thing again (#245). A free
    # action, so it never ends the turn.
    class RepeatSpeechCommand < Command
      def execute(_world)
        Vanilla::ServiceRegistry.get(:speech)&.repeat
        @executed = true
      end
    end
  end
end
