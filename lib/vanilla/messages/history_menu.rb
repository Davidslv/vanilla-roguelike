# frozen_string_literal: true

require_relative '../ui'
require_relative '../keys'

module Vanilla
  module Messages
    # Builds the message history and help screens (#240, Proposal 014).
    # Pure, so MessageSystem only decides when to show them.
    #
    #   Messages   turns 3-14, newest at the bottom
    #
    #     Turn 3   An orc appears! (x2)
    #     Turn 11  You bump into an orc.
    module HistoryMenu
      module_function

      # Lines shown at once; Page Up and Page Down move this many.
      PAGE = 20
      WIDTH = 60
      # "Turn 3   ", "Turn 12  ": the text lines up for turns below 10000
      TURN_WIDTH = 4
      INDENT = '  '
      SEARCH_CURSOR = '_'
      EXTRA_KEYS = ['up/down scroll', 'pgup/pgdn page', '/ search'].freeze

      # @param messages [Array<Message>] oldest first
      # @param query [String] search text; lines that contain it
      # @param typing [Boolean] whether the player is typing the search
      # @param scroll [Integer] lines back from the newest; see .max_scroll
      # @return [UI::Menu]
      def history_menu(messages, query: '', typing: false, scroll: 0, **)
        lines = lines(messages, query)
        stop = lines.size - scroll
        window = lines[[stop - PAGE, 0].max...stop]
        detail = []
        detail << "#{I18n.t('menu.search.label')} #{query}#{SEARCH_CURSOR if typing}" if typing || !query.empty?
        detail.concat(window.empty? ? [empty_line(messages, query)] : window)
        UI::Menu.new(title: title(messages), options: [], view: :screen, id: :history, detail: detail,
                     extra_keys: EXTRA_KEYS, hint: typing ? I18n.t('menu.search.typing_hint') : nil,
                     cancel: back)
      end

      # How far back the history can scroll: all but the last page.
      def max_scroll(messages, query)
        [lines(messages, query).size - PAGE, 0].max
      end

      # @return [UI::Menu] every key, from the key table, so help can't drift
      def help_menu
        UI::Menu.new(title: I18n.t('menu.title.help'), options: [], view: :screen, id: :help,
                     detail: Vanilla::Keys.help_lines, cancel: back)
      end

      # One entry per run of equal messages, each "Turn 3   text (x2)",
      # wrapped under its text; only entries that match the search
      def lines(messages, query)
        messages.chunk_while { |older, newer| older.translated_text == newer.translated_text }
                .map { |run| [run.last.turn, with_count(run.last.translated_text.to_s, run.size)] }
                .select { |_turn, text| text.downcase.include?(query.downcase) }
                .flat_map { |turn, text| entry_lines(turn, text) }
      end

      def with_count(text, count)
        count > 1 ? "#{text} (x#{count})" : text
      end

      def entry_lines(turn, text)
        prefix = "#{INDENT}#{I18n.t('menu.history.turn')} #{turn.to_s.ljust(TURN_WIDTH)}"
        wrap(text, WIDTH - prefix.length).each_with_index.map do |row, index|
          (index.zero? ? prefix : ' ' * prefix.length) + row
        end
      end

      # Splits text into rows of at most `width` characters, between words.
      def wrap(text, width)
        text.split.each_with_object([]) do |word, rows|
          if rows.empty? || rows.last.length + 1 + word.length > width
            rows << word.dup
          else
            rows.last << " #{word}"
          end
        end
      end

      def title(messages)
        return I18n.t('menu.title.history') if messages.empty?

        I18n.t('menu.title.history_turns', first: messages.first.turn, last: messages.last.turn)
      end

      def empty_line(messages, query)
        I18n.t(messages.empty? || query.empty? ? 'menu.history.none' : 'menu.search.no_match_messages')
      end

      def back
        UI::Option.new(key: 'esc', label: I18n.t('menu.option.back'), action: :close)
      end
    end
  end
end
