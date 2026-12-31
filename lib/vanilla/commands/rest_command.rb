# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # Pass one turn in place (#191). Monsters act and hunger ticks, as for
    # any action that takes time.
    class RestCommand < Command
      def execute(world)
        world.end_turn
        @executed = true
      end
    end
  end
end
