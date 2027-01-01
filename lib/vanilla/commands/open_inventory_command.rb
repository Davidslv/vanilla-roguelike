# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # i or m on the map: open the inventory as a full screen (#240). A free
    # action, so it never ends the turn.
    class OpenInventoryCommand < Command
      def execute(_world)
        message_system = Vanilla::ServiceRegistry.get(:message_system)
        return @logger.error("[OpenInventoryCommand] No message system found") unless message_system

        message_system.open_inventory
        @executed = true
      end
    end
  end
end
