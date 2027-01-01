# frozen_string_literal: true

module Vanilla
  module Renderers
    # Writes frames to the terminal (#237, Proposal 014 Part 7).
    #
    # A frame is an array of lines. Each one is sent in a single write wrapped
    # in synchronized output (DEC mode 2026), so the terminal shows it at once.
    # Only the rows that differ from the last frame are rewritten, in place of
    # clearing the screen and printing everything again. Terminals without
    # mode 2026 ignore its codes.
    #
    # #enter switches to the alternate screen, so the game leaves the shell's
    # scrollback alone; #leave switches back and shows the cursor again.
    class Screen
      SYNC_START = "\e[?2026h"
      SYNC_END = "\e[?2026l"
      ALTERNATE_SCREEN = "\e[?1049h"
      MAIN_SCREEN = "\e[?1049l"
      # A theme may leave its background on (high-contrast); reset it on the way out (#242)
      RESET_ATTRIBUTES = "\e[0m"
      HIDE_CURSOR = "\e[?25l"
      SHOW_CURSOR = "\e[?25h"
      CLEAR_SCREEN = "\e[2J"
      CLEAR_TO_END_OF_LINE = "\e[K"
      # #241: kitty keyboard protocol flag 1 (Esc arrives as CSI 27 u), and
      # SGR mouse reports for button presses
      PUSH_KITTY_KEYBOARD = "\e[>1u"
      POP_KITTY_KEYBOARD = "\e[<u"
      MOUSE_ON = "\e[?1000h\e[?1006h"
      MOUSE_OFF = "\e[?1006l\e[?1000l"

      # @param output [IO, nil] where to write; nil means $stdout at write time
      def initialize(output: nil)
        @output = output
        @previous = []
        @active = false
        @features = TerminalFeatures::NONE
      end

      # Switch to the alternate screen, clear it and hide the cursor, then
      # switch on the terminal features that were found (#241).
      # @param features [TerminalFeatures::Found]
      def enter(features: TerminalFeatures::NONE)
        return if @active

        @features = features
        write(ALTERNATE_SCREEN + HIDE_CURSOR + CLEAR_SCREEN + feature_codes(PUSH_KITTY_KEYBOARD, MOUSE_ON))
        invalidate
        @active = true
      end

      # Show the cursor and return to the main screen. Safe to call twice.
      def leave
        return unless @active

        write(RESET_ATTRIBUTES + feature_codes(POP_KITTY_KEYBOARD, MOUSE_OFF) + SHOW_CURSOR + MAIN_SCREEN)
        @active = false
      end

      def active?
        @active
      end

      # @param lines [Array<String>] the whole frame, top row first
      def draw(lines)
        write(SYNC_START + changed_rows(lines) + move_to(lines.size) + SYNC_END)
        @previous = lines.dup
      end

      # A row of the last frame, counting from 0, or nil. A mouse click names
      # a row; this says what was drawn there (#241).
      def line(row)
        @previous[row]
      end

      # Forget the last frame, so the next one is written in full. Call it
      # after anything else has written to the screen.
      def invalidate
        @previous = []
      end

      private

      def feature_codes(kitty_code, mouse_code)
        (@features.kitty_keyboard? ? kitty_code : '') + (@features.mouse? ? mouse_code : '')
      end

      def changed_rows(lines)
        row_count = [lines.size, @previous.size].max
        (0...row_count).filter_map do |row|
          next if lines[row] == @previous[row]

          "#{move_to(row)}#{lines[row]}#{CLEAR_TO_END_OF_LINE}"
        end.join
      end

      # Cursor to the start of a row; rows count from 0 here, from 1 in the code.
      def move_to(row)
        "\e[#{row + 1};1H"
      end

      def write(text)
        output = @output || $stdout
        output.write(text)
        output.flush
      end
    end
  end
end
