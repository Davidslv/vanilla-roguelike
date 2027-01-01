# frozen_string_literal: true

require 'io/console'
require 'io/wait'

module Vanilla
  module Renderers
    # Asks the terminal what it supports (#241, Proposal 014 Part 7):
    #
    # - the kitty keyboard protocol, with CSI ? u
    # - SGR mouse reports (mode 1006), with DECRQM
    #
    # Device attributes (CSI c) go last. Every terminal answers that one, so
    # the reply ends there and the game doesn't wait out the timeout.
    # Terminals that know neither feature still get today's input.
    module TerminalFeatures
      # What the terminal said it supports.
      Found = Data.define(:kitty_keyboard, :mouse) do
        def kitty_keyboard? = kitty_keyboard
        def mouse? = mouse
      end
      NONE = Found.new(kitty_keyboard: false, mouse: false)

      QUERY = "\e[?u\e[?1006$p\e[c"
      KITTY_REPLY = /\e\[\?\d*u/
      # Ps 1 or 2: the mode is known, set or reset. 0: not recognised.
      MOUSE_REPLY = /\e\[\?1006;[12]\$y/
      DEVICE_ATTRIBUTES_REPLY = /\e\[\?[\d;]*c/
      TIMEOUT = 0.2
      READ_SIZE = 64

      module_function

      # @param input [IO] the terminal the replies come back on
      # @param output [IO] the terminal the queries go to
      # @return [Found]
      def detect(input:, output:, timeout: TIMEOUT)
        return NONE unless input.respond_to?(:tty?) && input.tty?

        output.write(QUERY)
        output.flush
        reply = read_reply(input, timeout)
        Found.new(kitty_keyboard: reply.match?(KITTY_REPLY), mouse: reply.match?(MOUSE_REPLY))
      end

      # Raw mode, so the replies are read as they arrive and never echoed.
      def read_reply(input, timeout)
        reply = +''
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
        input.raw do
          until reply.match?(DEVICE_ATTRIBUTES_REPLY)
            remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)
            break unless remaining.positive? && input.wait_readable(remaining)

            reply << input.read_nonblock(READ_SIZE, exception: false).to_s
          end
        end
        reply
      end
    end
  end
end
