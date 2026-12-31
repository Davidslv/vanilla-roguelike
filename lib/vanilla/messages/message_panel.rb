# frozen_string_literal: true

module Vanilla
  module Messages
    # The MessagePanel class displays a panel of messages beneath the game map in a roguelike game.
    # It shows recent messages (e.g., "You moved to (3, 5)") and, in selection mode, options for the player
    # to choose from (e.g., "[1] Attack Monster"). The panel supports scrolling to view older messages and
    # uses a renderer to draw to the screen. It observes the message log for updates, ensuring the display
    # stays current with the game state.

    class MessagePanel
      # Color mappings for importance and category (shared between methods)
      IMPORTANCE_COLORS = {
        critical: :red,
        danger: :red,
        warning: :yellow,
        success: :green
      }.freeze

      CATEGORY_COLORS = {
        combat: :red,
        item: :green,
        movement: :cyan,
        exploration: :blue,
        system: :white
      }.freeze

      # Messages that only carry menu options. Their text ("Inventory",
      # "Inventory Items:") repeats the options, so the panel hides it (#157).
      OPTION_ONLY_MESSAGES = %w[menu.inventory inventory.items].freeze

      MESSAGE_PREFIX = '- '
      CONTINUATION_PREFIX = '  '

      # Option callbacks that mean the inventory menu is open (#157).
      INVENTORY_CALLBACKS = [:select_item, :use_item, :drop_item].freeze

      attr_reader :x, :y, :width, :height, :message_log

      # --- Initialization ---
      # Initialize a new message panel
      # @param x [Integer] X coordinate (column) for top-left corner
      # @param y [Integer] Y coordinate (row) for top-left corner
      # @param width [Integer] Width of the panel
      # @param height [Integer] Height of the panel (number of visible messages)
      # @param message_log [MessageLog] The message log to display
      def initialize(x, y, width, height, message_log)
        @x = x
        @y = y
        @width = width
        @height = height
        @message_log = message_log
        @scroll_offset = 0

        # Register as an observer of the message log to get updates
        @message_log.add_observer(self) if @message_log.respond_to?(:add_observer)
      end

      # --- Core Lifecycle Methods ---
      # Adds the panel's rows to the renderer's frame (#237). With no renderer
      # (some specs), prints them.
      def render(renderer, selection_mode = false)
        rows = lines(selection_mode)
        renderer ? renderer.write_lines(rows) : puts(rows)
      end

      # @return [Array<String>] the panel, top border to bottom border
      def lines(selection_mode = false)
        rows = []
        # Adjust the width to account for borders (| on each side), so the content fits inside
        # Currently this is manually set to 5 to account for the borders and padding.
        width_adjusted = @width - 5

        # Draw the top border: a + followed by dashes (e.g., +------+) to frame the panel
        rows << "+#{'-' * width_adjusted}+"

        # Get the current game turn (e.g., 42) to show in the header
        turn = Vanilla.game_turn

        # Create the header text, e.g., "Messages (Turn 42):", or "[Inventory]"
        # while the inventory menu is open
        header = inventory_menu? ? I18n.t('menu.inventory_title') : "Messages (Turn #{turn}):"

        # Calculate padding to right-align the header within the adjusted width
        # - 1 for the padding accounting the pipe character to be aligned with the top border.
        padding = width_adjusted - header.length - 1

        # Draw the header line, e.g., "| Messages (Turn 42):    |" (padded with spaces)
        rows << "| #{header}#{' ' * padding}|"

        # Determine how many messages to show: reduce height by 2 (for header and bottom border),
        # or by 3 if in selection mode (to make room for options)
        visible_message_count = @height - (selection_mode ? 3 : 2)

        # The most recent messages, newest first, wrapped at word boundaries
        # (#171) and limited to the visible line count
        message_lines(visible_message_count, width_adjusted - 1).each { |text| rows << panel_line(text, width_adjusted) }

        # If in selection mode, show a menu of options for the player to choose from
        if selection_mode
          # Draw a separator line for the options section, e.g., "| Options:    |"
          rows << panel_line('Options:', width_adjusted)

          # Check if there are any options to display
          if @message_log.options.empty?
            # If no options, show a message indicating how to close the menu
            rows << panel_line("No options available, press 'm' to close", width_adjusted)
          else
            # For each option, draw a line with the option key and content
            @message_log.options.each do |opt|
              # Format the option, e.g., "[1] Attack Monster", truncated to fit
              rows << panel_line("[#{opt[:key]}] #{opt[:content]}", width_adjusted)
            end

            # Check if this is a combat collision or loot drop (player must make a decision)
            is_combat_collision = @message_log.messages.any? do |msg|
              msg.content.to_s == "combat.collision" && !msg.options.empty?
            end
            
            is_loot_drop = @message_log.messages.any? do |msg|
              msg.content.to_s == "loot.dropped" && !msg.options.empty?
            end

            # Only show "Close Menu" option if NOT a combat collision or loot drop
            unless is_combat_collision || is_loot_drop
              rows << panel_line("[m] #{I18n.t('menu.close')}", width_adjusted)
            end
          end
        end

        # Draw the bottom border, matching the top: +------+
        rows << "+#{'-' * width_adjusted}+"
        rows
      end

      def cleanup
        @message_log.remove_observer(self) if @message_log.respond_to?(:remove_observer)
      end

      # --- Interaction Methods ---
      def update
        # No-op: panel updates on next render (Observer pattern)
      end

      def scroll_up
        # Increment offset to show older messages
        max_scroll = [@message_log.messages.size - @height, 0].max
        @scroll_offset = [(@scroll_offset + 1), max_scroll].min
      end

      def scroll_down
        # Decrement offset to show newer messages
        @scroll_offset = [(@scroll_offset - 1), 0].max
      end

      # --- Private Implementation Details ---
      private

      # One row inside the border, e.g. "| - You moved |", as wide as the
      # top border. Text that does not fit is cut.
      def panel_line(text, width_adjusted)
        inner = width_adjusted - 1
        "| #{text[0, inner].ljust(inner)}|"
      end

      # @return [Array<String>] up to `count` rows of message text
      def message_lines(count, width)
        @message_log.messages
                    .reject { |msg| OPTION_ONLY_MESSAGES.include?(msg.content.to_s) }
                    .lazy
                    .flat_map { |msg| message_rows(msg, width) }
                    .first(count)
      end

      # "- first row", then "  continued" for each wrapped row
      def message_rows(msg, width)
        rows = wrap(msg.translated_text.to_s, width - MESSAGE_PREFIX.length)
        rows.each_with_index.map { |row, index| (index.zero? ? MESSAGE_PREFIX : CONTINUATION_PREFIX) + row }
      end

      # Splits text into rows of at most `width` characters, breaking between
      # words. A word longer than a row is split.
      def wrap(text, width)
        text.split.each_with_object([]) do |word, rows|
          word.scan(/.{1,#{width}}/).each do |piece|
            if rows.empty? || rows.last.length + 1 + piece.length > width
              rows << piece.dup
            else
              rows.last << " #{piece}"
            end
          end
        end
      end

      def inventory_menu?
        @message_log.options.any? { |opt| INVENTORY_CALLBACKS.include?(opt[:callback]) }
      end

      def render_message_object(renderer, message, y_pos)
        x_offset = 0
        if message.selectable?
          is_selected = @message_log.current_selection_index &&
                        @message_log.get_selectable_messages[@message_log.current_selection_index] == message
          indicator = is_selected ? ">" : "*"
          renderer.draw_character(y_pos, @x, indicator, :cyan)
          x_offset += 1

          if message.has_shortcut?
            shortcut_text = "#{message.shortcut_key})"
            shortcut_text.each_char.with_index do |char, char_idx|
              renderer.draw_character(y_pos, @x + x_offset + char_idx, char, :cyan)
            end
            x_offset += shortcut_text.length
          end

          x_offset += 1
        end

        text = format_message_object(message, @width - x_offset)
        color = get_color_for_message(message)
        text.each_char.with_index do |char, char_idx|
          renderer.draw_character(y_pos, @x + char_idx + x_offset, char, color)
        end
      end

      def render_hash_message(renderer, message, y_pos)
        text = format_hash_message(message, @width)
        color = get_color_for_hash_message(message)
        text.each_char.with_index do |char, char_idx|
          renderer.draw_character(y_pos, @x + char_idx, char, color)
        end
      end

      def draw_separator_line(renderer)
        renderer.draw_character(@y, @x, "+")
        width.times do |i|
          char = (i % 2 == 0) ? "=" : "-"
          renderer.draw_character(@y, @x + i + 1, char)
        end
        renderer.draw_character(@y, @x + width + 1, "+")
      end

      def draw_message_count(renderer, visible_count)
        count_text = "**[#{visible_count}/#{@message_log.messages.size}]**"
        count_text.each_char.with_index do |char, i|
          renderer.draw_character(@y, @x + width - count_text.length + i, char)
        end
      end

      def format_message_object(message, max_width)
        text = message.translated_text.to_s
        prefix = case message.importance
                 when :critical then "!! "
                 when :warning then "* "
                 when :success then "+ "
                 else "> "
                 end
        prefixed_text = prefix + text
        prefixed_text.length > max_width ? prefixed_text[0...(max_width - 3)] + "..." : prefixed_text
      end

      def format_hash_message(message, max_width)
        text = message[:text].to_s
        prefix = case message[:importance]
                 when :critical, :danger then "!! "
                 when :warning then "* "
                 when :success then "+ "
                 else "> "
                 end
        prefixed_text = prefix + text
        prefixed_text.length > max_width ? prefixed_text[0...(max_width - 3)] + "..." : prefixed_text
      end

      def get_color_for_message(message)
        # Check if the importance has a specific color
        importance_color = IMPORTANCE_COLORS[message.importance]
        return importance_color if importance_color

        # Otherwise, use the category color, defaulting to :white if not found
        CATEGORY_COLORS[message.category] || :white
      end

      def get_color_for_hash_message(hash_message)
        # Extract importance and category, defaulting to :normal and :system
        importance = hash_message[:importance] || :normal
        category = hash_message[:category] || :system

        # Check if the importance has a specific color
        importance_color = IMPORTANCE_COLORS[importance]
        return importance_color if importance_color

        # Otherwise, use the category color, defaulting to :white if not found
        CATEGORY_COLORS[category] || :white
      end
    end
  end
end
