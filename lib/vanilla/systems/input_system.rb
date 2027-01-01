# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    class InputSystem < System
      # Quit works from any mode (#146). In raw mode Ctrl+C arrives as a byte,
      # not a SIGINT.
      QUIT_KEYS = ['q', "\u0003"].freeze
      # SGR mouse report: "\e[<button;column;row" then M (press) or m (release)
      MOUSE_REPORT = /\A\e\[<(\d+);(\d+);(\d+)([Mm])\z/
      LEFT_BUTTON = 0
      PRESS = 'M'

      def initialize(world)
        super(world)
        @logger = Vanilla::Logger.instance
        @input_handler = InputHandler.new(world)
        @quit = false
      end

      def update(_unused)
        key = @world.display.keyboard_handler.wait_for_input # Blocking I/O
        # Any key stops speech (#245; XAG 106: let players interrupt)
        Vanilla::ServiceRegistry.get(:speech)&.interrupt
        message_system = Vanilla::ServiceRegistry.get(:message_system)

        # While typing an inventory search, q is a letter; Ctrl-C still quits (#240)
        if QUIT_KEYS.include?(key) && !(key == 'q' && message_system&.typing?)
          @world.queue_command(Vanilla::Commands::ExitCommand.new)
          return
        end

        # A mouse report never moves the player: it can only choose an option (#241)
        return handle_click(key, message_system) if key.is_a?(String) && key.match?(MOUSE_REPORT)

        # An open menu takes every key (#239, #240)
        if message_system&.menu
          message_system.handle_menu_key(key)
          @logger.debug("[InputSystem] Menu key: #{key.inspect}")
          return
        end

        @input_handler.handle_input(key)
      end

      # A left-button press on an option line chooses that option. Releases,
      # other buttons and clicks elsewhere are ignored.
      def handle_click(key, message_system)
        button, _column, row, kind = key.match(MOUSE_REPORT).captures
        return unless button.to_i == LEFT_BUTTON && kind == PRESS && message_system&.menu

        line = Vanilla::ServiceRegistry.get(:screen)&.line(row.to_i - 1)
        option_key = Vanilla::UI.option_key_in(line)
        message_system.handle_menu_key(option_key) if message_system.valid_menu_option?(option_key)
      end

      def quit?
        @quit
      end
    end
  end
end
