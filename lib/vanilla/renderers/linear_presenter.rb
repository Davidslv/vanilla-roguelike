# frozen_string_literal: true

require_relative '../messages/tone'

module Vanilla
  module Renderers
    # The linear presentation, for screen readers (#244, Proposal 014 Part 3).
    # It follows Claude Code's screen reader mode and Cataclysm DDA's notes:
    #
    # - no map, no redraw and no alternate screen: only new lines are printed,
    #   so the terminal's own scrollback keeps the whole run
    # - every line has a label: turn N:, combat:, item:, status:, menu:
    # - the status prints only when a value changes, with the old value
    # - a menu prints as a numbered list, name then position, then a prompt
    #   naming the keys; a lettered list prints only the focused item
    # - the cursor rests at the start of the newest line
    class LinearPresenter
      ITEM_KEYS = ['loot.', 'inventory.', 'item.', 'items.'].freeze
      ENDS_SENTENCE = /[.?!]\z/
      # The inventory's section bar, "< [All] | Weapons | ... >"
      SECTION_BAR = /\A< .*\[(.+?)\].* >\z/
      NEWLINE = "\n"
      # Back to the start of the line just printed, where a screen reader reads
      CARRIAGE_RETURN = "\r"

      # @param output [IO, nil] where to write; nil means $stdout at write time
      def initialize(output: nil)
        @output = output
        @printed = {}.compare_by_identity
        @status = nil
        @menu_signature = nil
        @focus = nil
      end

      # Print what changed since the last call.
      def present(world, message_system)
        lines = lines(world, message_system)
        write(lines) unless lines.empty?
      end

      # What changed since the last call, as lines, without printing them.
      # The speech system speaks these (#245).
      def lines(world, message_system)
        lines = []
        lines << I18n.t('linear.intro', depth: depth(world)) unless @status
        lines.concat(message_lines(message_system)) if @status
        lines.concat(status_lines(world)) # after the messages that explain it
        lines.concat(message_lines(message_system))
        lines.concat(menu_lines(message_system&.menu))
      end

      private

      # --- Status ---

      def status_lines(world)
        now = status(world)
        return [] unless now

        before = @status
        @status = now
        return ["status: #{I18n.t('linear.status_first', **now)}"] unless before

        changes = now.keys.reject { |key| now[key] == before[key] }
        return [] if changes.empty?

        ["status: #{changes.map { |key| change(key, now, before) }.join(', ')}."]
      end

      def status(world)
        player = world.find_entity_by_tag(:player)
        health = player&.get_component(:health)
        return unless health

        nutrition = player.get_component(:nutrition)
        hunger = nutrition && Vanilla::Hunger.label(Vanilla::Hunger.status(nutrition.food_left))
        { current: health.current_health, max: health.max_health, gold: player.get_component(:currency)&.value || 0,
          depth: depth(world), level: player.get_component(:experience)&.level || 1,
          hunger: (hunger || 'not hungry').downcase }
      end

      # "HP 99 of 100 (was 100)", "gold 10 (was 0)"
      def change(key, now, before)
        case key
        when :current then "HP #{now[:current]} of #{now[:max]} (was #{before[:current]})"
        when :hunger then "#{now[:hunger]} (was #{before[:hunger]})"
        else "#{key} #{now[key]} (was #{before[key]})"
        end
      end

      def depth(world)
        world.current_level&.difficulty || 1
      end

      # --- Messages ---

      # New messages, oldest first, each with its label
      def message_lines(message_system)
        return [] unless message_system

        fresh = message_system.get_recent_messages(Vanilla::Messages::MessageManager::HISTORY_SIZE)
                              .reject { |message| @printed[message] }
        fresh.reverse.map do |message|
          @printed[message] = true
          "#{label(message)}: #{[Vanilla::Messages::Tone.prefix_for(message.content), message.translated_text].compact.join(' ')}"
        end
      end

      def label(message)
        key = message.content.to_s
        return 'status' if message.category == :status
        return 'combat' if message.category == :combat || key.start_with?('combat.')
        return 'item' if ITEM_KEYS.any? { |prefix| key.start_with?(prefix) }

        "turn #{message.turn}"
      end

      # --- Menus ---

      def menu_lines(menu)
        unless menu
          @menu_signature = nil
          return []
        end

        signature = [menu.id, menu.title, menu.options.map(&:label), menu.detail]
        if signature != @menu_signature
          @menu_signature = signature
          @focus = menu.focus
          whole_menu(menu)
        elsif menu.focus != @focus
          @focus = menu.focus
          [option_line(menu, menu.focus)]
        else
          []
        end
      end

      # "menu: Fight the orc? 2 options.", the options, then the prompt
      def whole_menu(menu)
        count = menu.options.size
        kind = menu.lettered? ? 'linear.menu_items' : 'linear.menu_options'
        details = menu.detail.reject(&:empty?).map { |line| readable(line) }
        lines = ["menu: #{sentence(menu.title)} #{I18n.t(kind, count: count)}", *details]
        shown = menu.lettered? ? [menu.focus] : (0...count).to_a
        lines.concat(shown.map { |index| option_line(menu, index) }) unless count.zero?
        lines << prompt(menu)
      end

      # "1 Attack, 1 of 2"; a padded inventory label reads as single spaces
      def option_line(menu, index)
        option = menu.options[index]
        "#{option.key} #{option.label.split.join(' ')}, " \
          "#{I18n.t('linear.position', position: index + 1, count: menu.options.size)}"
      end

      def prompt(menu)
        keys = menu.keys
        choose = case keys.size
                 when 0 then nil
                 when 1 then I18n.t('linear.choose_one', key: keys.first)
                 when 2 then I18n.t(menu.lettered? ? 'linear.choose_letters' : 'linear.choose_two', first: keys.first, last: keys.last)
                 else I18n.t(menu.lettered? ? 'linear.choose_letters' : 'linear.choose_range', first: keys.first, last: keys.last)
                 end
        leave = menu.must_choose? ? I18n.t('linear.must_choose') : I18n.t("linear.esc.#{menu.cancel.action}")
        [choose, leave].compact.join(' ')
      end

      # The section bar reads as words, not brackets and bars
      def readable(line)
        section = line[SECTION_BAR, 1]
        section ? I18n.t('linear.section', section: section) : line
      end

      def sentence(text)
        text.match?(ENDS_SENTENCE) ? text : "#{text}."
      end

      def write(lines)
        output = @output || $stdout
        output.write("#{NEWLINE if @written}#{lines.join(NEWLINE)}#{CARRIAGE_RETURN}")
        output.flush
        @written = true
      end
    end
  end
end
