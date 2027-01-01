# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # t on the map: log a summary of the whole situation (#244). A free
    # action, so it never ends the turn.
    class StatusSummaryCommand < Command
      def execute(_world)
        message_system = Vanilla::ServiceRegistry.get(:message_system)
        return @logger.error("[StatusSummaryCommand] No message system found") unless message_system

        message_system.add_status_summary
        @executed = true
      end
    end
  end
end
