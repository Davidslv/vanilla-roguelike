# frozen_string_literal: true

require 'io/console'
require 'io/wait'

module Vanilla
  class KeyboardHandler
    ESCAPE = "\e"
    # An arrow key arrives as three bytes: Escape, '[', then A to D (#195).
    # Page Up and Page Down are four: "\e[5~" and "\e[6~" (#240). A sequence
    # ends at its final byte, a character from @ to ~. Mouse reports
    # ("\e[<0;12;30M") and kitty keys ("\e[99;5u") are longer (#241).
    MAX_SEQUENCE_LENGTH = 20
    FINAL_BYTE = /[@-~]/
    # A key in the kitty keyboard protocol: "\e[<code>;<modifiers>u" (#241)
    KITTY_KEY = /\A\e\[(\d+)(?:;(\d+))?u\z/
    # Modifiers are sent as 1 + a bit mask; Ctrl is the bit worth 4.
    CTRL_BIT = 4
    # Ctrl plus a letter is that letter's control character: Ctrl-C is 3.
    CONTROL_OFFSET = 96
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
        key == ESCAPE ? decode(read_escape_sequence(key)) : key
      end
    end

    # Input is read inside a `raw` block, which restores the terminal mode
    # after each read, so there is nothing to tear down here.
    def cleanup; end

    private

    # Kitty keys back to the keys the game already knows: CSI 27 u is Esc,
    # CSI 99;5 u is Ctrl-C. Anything else is returned as it came.
    def decode(sequence)
      match = KITTY_KEY.match(sequence)
      return sequence unless match

      char = match[1].to_i.chr(Encoding::UTF_8)
      ctrl = match[2] && ((match[2].to_i - 1) & CTRL_BIT).positive?
      ctrl && char.match?(/[a-z]/) ? (char.ord - CONTROL_OFFSET).chr : char
    end

    def read_escape_sequence(key)
      while key.length < MAX_SEQUENCE_LENGTH && @input.wait_readable(ESCAPE_TIMEOUT)
        key += @input.getc
        break if key.length > 2 && key[-1].match?(FINAL_BYTE)
      end
      key
    end
  end
end
