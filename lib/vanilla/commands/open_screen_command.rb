# frozen_string_literal: true

require_relative 'command'

module Vanilla
  module Commands
    # p or Ctrl-P, ? and o on the map: open the message history, help or
    # settings as a full screen (#240, #243). A free action, so it never ends the turn.
    class OpenScreenCommand < Command
      # @param screen [Symbol] :history, :help or :settings
      def initialize(screen)
        super()
        @screen = screen
      end

      def execute(_world)
        message_system = Vanilla::ServiceRegistry.get(:message_system)
        return @logger.error("[OpenScreenCommand] No message system found") unless message_system

        message_system.open_screen(@screen)
        @executed = true
      end
    end
  end
end
