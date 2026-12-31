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
      HIDE_CURSOR = "\e[?25l"
      SHOW_CURSOR = "\e[?25h"
      CLEAR_SCREEN = "\e[2J"
      CLEAR_TO_END_OF_LINE = "\e[K"

      # @param output [IO, nil] where to write; nil means $stdout at write time
      def initialize(output: nil)
        @output = output
        @previous = []
        @active = false
      end

      # Switch to the alternate screen, clear it and hide the cursor.
      def enter
        return if @active

        write(ALTERNATE_SCREEN + HIDE_CURSOR + CLEAR_SCREEN)
        invalidate
        @active = true
      end

      # Show the cursor and return to the main screen. Safe to call twice.
      def leave
        return unless @active

        write(SHOW_CURSOR + MAIN_SCREEN)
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

      # Forget the last frame, so the next one is written in full. Call it
      # after anything else has written to the screen.
      def invalidate
        @previous = []
      end

      private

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
