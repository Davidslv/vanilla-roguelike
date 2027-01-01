# frozen_string_literal: true

require_relative 'tone'

module Vanilla
  module Messages
    # The MessagePanel draws the lines under the map (#238, Proposal 014 Part 2):
    #
    #   (blank)
    #     An orc appears! (x2)        <- older lines start with two spaces
    #   > ! The orc hits you for 3.   <- this turn's lines start with >
    #   (blank)
    #   +-- Inventory ----------+     <- only while a menu is open
    #   | [1] Dagger            |
    #   +-----------------------+
    #   hjkl/arrows move   m menu    <- the keys that work right now
    #
    # The last MESSAGE_COUNT messages, oldest at the top so the newest sits next
    # to the menu and hint. Repeats in a row collapse into one line. "!" marks
    # danger and "+" good news (see Tone), so the tone reads without colour.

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

      MESSAGE_COUNT = 5
      # Rows kept for messages, so the menu and hint line don't jump when a
      # message wraps. Older messages drop out before a wrapped one is cut.
      MESSAGE_ROWS = 6
      THIS_TURN = '>'
      EARLIER = ' '

      # Option callbacks that mean the inventory menu is open (#157).
      INVENTORY_CALLBACKS = [:select_item, :use_item, :drop_item].freeze

      # The focused option of a menu on the menu stack is drawn in reverse
      # video as well as marked with ">", so it reads without colour (#239).
      REVERSE_VIDEO = "\e[7m"
      NORMAL_VIDEO = "\e[0m"
      FOCUS_MARK = '>'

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
      # @param menu [Vanilla::UI::Menu, nil] the open menu on the menu stack
      def render(renderer, selection_mode = false, menu = nil)
        rows = lines(selection_mode, menu)
        renderer ? renderer.write_lines(rows) : puts(rows)
      end

      # @return [Array<String>] a blank line, the messages, a blank line, the
      #   menu box when a menu is open, then the hint line
      def lines(selection_mode = false, menu = nil)
        rows = ['', *message_rows, '']
        return rows.concat(stack_menu_box(menu)) << stack_menu_hint(menu) if menu

        rows.concat(menu_box) if selection_mode
        rows << hint_line(selection_mode)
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

      # --- Messages ---

      # The last messages, oldest first, padded at the top to MESSAGE_ROWS.
      def message_rows
        blocks = collapsed_messages.first(MESSAGE_COUNT).reverse.map { |entry| message_block(*entry) }
        blocks.shift while blocks.sum(&:size) > MESSAGE_ROWS
        rows = blocks.flatten
        Array.new(MESSAGE_ROWS - rows.size, '') + rows
      end

      # @return [Array<Array(Message, Integer)>] newest first: the newest copy
      #   of each run of equal messages, and how many there were in a row
      def collapsed_messages
        @message_log.messages
                    .reject { |msg| OPTION_ONLY_MESSAGES.include?(msg.content.to_s) }
                    .chunk_while { |newer, older| newer.translated_text == older.translated_text }
                    .map { |run| [run.first, run.size] }
      end

      # "> ! The orc hits you", then wrapped rows indented under the text
      def message_block(message, count)
        text = message.translated_text.to_s
        text += " (x#{count})" if count > 1
        marker = message.turn == Vanilla.game_turn ? THIS_TURN : EARLIER
        prefix = [marker, Tone.prefix_for(message.content)].compact.join(' ') + ' '
        wrap(text, @width - prefix.length).each_with_index.map do |row, index|
          (index.zero? ? prefix : ' ' * prefix.length) + row
        end
      end

      # --- Menu ---

      def menu_box
        title = inventory_menu? ? I18n.t('menu.inventory_title').delete('[]') : 'Options'
        ["+#{"-- #{title} ".ljust(box_width, '-')}+", *option_lines.map { |text| box_line(text) }, "+#{'-' * box_width}+"]
      end

      def option_lines
        options = @message_log.options
        return ["No options available, press 'm' to close"] if options.empty?

        options.map { |opt| "[#{opt[:key]}] #{opt[:content]}" } << "[m] #{I18n.t('menu.close')}"
      end

      # --- Menus on the menu stack (#239) ---

      # +-- Fight the orc? ------+
      # | > 1  Attack            |   (focused, in reverse video)
      # |   2  Run away          |
      # +------------------------+
      def stack_menu_box(menu)
        rows = menu.options.each_with_index.map { |option, index| focus_line(option, index == menu.focus) }
        ["+#{"-- #{menu.title} ".ljust(box_width, '-')}+", *rows, "+#{'-' * box_width}+"]
      end

      def focus_line(option, focused)
        inner = box_width - 1
        text = "#{focused ? FOCUS_MARK : ' '} #{option.key}  #{option.label}"[0, inner].ljust(inner)
        focused ? "| #{REVERSE_VIDEO}#{text}#{NORMAL_VIDEO}|" : "| #{text}|"
      end

      # "1-2 or up/down + enter   esc leave   q quit", or "you must choose"
      def stack_menu_hint(menu)
        parts = ["#{key_label(menu.keys)} or up/down + enter"]
        parts << (menu.must_choose? ? 'you must choose' : "esc #{menu.cancel.label}")
        parts << Vanilla::Keys.hint([Vanilla::Keys::QUIT])
        parts.join(Vanilla::Keys::HINT_GAP)
      end

      # The box's inner width, inside the + or | at each end.
      def box_width
        @width - 5
      end

      # One row inside the border, e.g. "| [1] Dagger |". Text that does not fit is cut.
      def box_line(text)
        inner = box_width - 1
        "| #{text[0, inner].ljust(inner)}|"
      end

      # --- Hint line ---

      def hint_line(selection_mode)
        return Vanilla::Keys.hint(Vanilla::Keys::MAP) unless selection_mode

        bindings = []
        keys = @message_log.options.map { |opt| opt[:key].to_s }
        bindings << Vanilla::Keys::Binding.new(keys: keys, label: key_label(keys), action: 'choose') unless keys.empty?
        bindings << Vanilla::Keys::CLOSE_MENU
        bindings << Vanilla::Keys::QUIT
        Vanilla::Keys.hint(bindings)
      end

      # "1-3", or "1-2 b" when letters follow the numbers
      def key_label(keys)
        numbers, letters = keys.partition { |key| key.match?(/\A\d\z/) }
        sorted = numbers.map(&:to_i).sort
        range = if sorted.size > 1 && sorted.each_cons(2).all? { |a, b| b == a + 1 }
                  "#{sorted.first}-#{sorted.last}"
                else
                  sorted.join(' ')
                end
        [range, *letters].reject(&:empty?).join(' ')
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
