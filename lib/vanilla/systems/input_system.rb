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

      ESCAPE = "\e"

      def update(_unused)
        key = @world.display.keyboard_handler.wait_for_input # Blocking I/O
        message_system = Vanilla::ServiceRegistry.get(:message_system)

        if QUIT_KEYS.include?(key)
          @world.queue_command(Vanilla::Commands::ExitCommand.new)
          return
        end

        # A menu on the menu stack (fight, loot) takes every key (#239)
        if message_system&.menu
          message_system.handle_menu_key(key)
          @logger.debug("[InputSystem] Menu key: #{key.inspect}")
          return
        end

        # 'm' opens and closes the menu; Esc also closes it (#239)
        if key == 'm' || (key == ESCAPE && message_system&.selection_mode?)
          @world.queue_command(Vanilla::Commands::ToggleMenuModeCommand.new)
          @logger.debug("[InputSystem] Queued ToggleMenuModeCommand for key: #{key}")
          return
        end

        # Check for menu options first (regardless of selection mode)
        # This ensures options work immediately even if selection mode hasn't been set yet
        if message_system && key.is_a?(String) && key.length == 1 && message_system.valid_menu_option?(key)
          message_system.handle_input(key)
          @logger.debug("[InputSystem] Handled menu option: #{key}")
          return
        end

        if message_system&.selection_mode?
          # In menu mode, ignore non-option keys
          @logger.debug("[InputSystem] Ignoring non-option key in menu mode: #{key}")
        else
          # Normal mode: process as normal input (movement, etc.)
          @input_handler.handle_input(key)
        end
      end

      def quit?
        @quit
      end
    end
  end
end
