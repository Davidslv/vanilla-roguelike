# frozen_string_literal: true

require 'io/console'
require 'io/wait'

module Vanilla
  class KeyboardHandler
    ESCAPE = "\e"
    # An arrow key arrives as three bytes: Escape, '[', then A to D (#195).
    ESCAPE_SEQUENCE_LENGTH = 3
    # How long to wait after Escape for the rest of a sequence. The bytes of
    # one key press arrive together, so a short wait tells a lone Escape apart.
    ESCAPE_TIMEOUT = 0.05

    # @param input [IO] the terminal to read from
    def initialize(input: $stdin)
      @input = input
    end

    # Blocks for one key press. Returns a single character, or a whole
    # escape sequence such as "\e[A" for an arrow key.
    def wait_for_input
      @input.raw do
        key = @input.getc
        key == ESCAPE ? read_escape_sequence(key) : key
      end
    end

    # Input is read inside a `raw` block, which restores the terminal mode
    # after each read, so there is nothing to tear down here.
    def cleanup; end

    private

    def read_escape_sequence(key)
      key += @input.getc while key.length < ESCAPE_SEQUENCE_LENGTH && @input.wait_readable(ESCAPE_TIMEOUT)
      key
    end
  end
end
