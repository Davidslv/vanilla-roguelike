# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    class InputSystem < System
      # Quit works from any mode (#146). In raw mode Ctrl+C arrives as a byte,
      # not a SIGINT.
      QUIT_KEYS = ['q', "\u0003"].freeze

      def initialize(world)
        super(world)
        @logger = Vanilla::Logger.instance
        @input_handler = InputHandler.new(world)
        @quit = false
      end

      def update(_unused)
        key = @world.display.keyboard_handler.wait_for_input # Blocking I/O
        message_system = Vanilla::ServiceRegistry.get(:message_system)

        # While typing an inventory search, q is a letter; Ctrl-C still quits (#240)
        if QUIT_KEYS.include?(key) && !(key == 'q' && message_system&.typing?)
          @world.queue_command(Vanilla::Commands::ExitCommand.new)
          return
        end

        # An open menu takes every key (#239, #240)
        if message_system&.menu
          message_system.handle_menu_key(key)
          @logger.debug("[InputSystem] Menu key: #{key.inspect}")
          return
        end

        @input_handler.handle_input(key)
      end

      def quit?
        @quit
      end
    end
  end
end
