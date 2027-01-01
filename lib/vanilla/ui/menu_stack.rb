# frozen_string_literal: true

module Vanilla
  module UI
    # The open menus, top one in front (#239). Opening a menu replaces
    # whatever was open, so options from an old question can't linger (#208).
    # Pushing puts a menu above the open one; popping goes back to it.
    #
    # Every change is announced through `emit`, so the log and the replay
    # tapes record what the player saw and chose.
    class MenuStack
      # @param emit [#call] called with (event_type, data) for each change
      # @param wrap [#call] whether the focus wraps at the ends (#243: the
      #   menu wrap setting)
      def initialize(emit:, wrap: -> { true })
        @emit = emit
        @wrap = wrap
        @menus = []
      end

      def top
        @menus.last
      end

      def empty?
        @menus.empty?
      end

      def depth
        @menus.size
      end

      # Replace every open menu with this one.
      def open(menu)
        clear
        push(menu)
      end

      def push(menu)
        @menus.push(menu)
        @emit.call(:menu_opened, { title: menu.title, keys: menu.keys, view: menu.view })
      end

      def pop
        menu = @menus.pop
        @emit.call(:menu_closed, { title: menu.title }) if menu
        menu
      end

      def clear
        pop until empty?
      end

      # Swap the open menu for a new version of itself (a section or search
      # change), without announcing it as a new menu.
      def replace_top(menu)
        @menus[-1] = menu unless empty?
      end

      # Move the focus by `delta` options, wrapping at either end.
      def move_focus(delta)
        return if top.nil? || top.options.empty?

        last = top.options.size - 1
        focus = @wrap.call ? (top.focus + delta) % top.options.size : (top.focus + delta).clamp(0, last)
        menu = top.with(focus: focus)
        @menus[-1] = menu
        option = menu.focused_option
        @emit.call(:menu_focus_moved, { title: menu.title, key: option.key, label: option.label })
      end

      # @return [Option, nil] the option for `key`, after closing the menu;
      #   nil, with the menu left open, when no option has that key
      def choose(key)
        option = top&.options&.find { |candidate| candidate.key == key }
        option && close_with(option)
      end

      def choose_focused
        option = top&.focused_option
        option && close_with(option)
      end

      # @return [Option, nil] the cancel option, after closing the menu; nil,
      #   with the menu left open, when the player must choose
      def cancel
        option = top&.cancel
        option && close_with(option)
      end

      private

      def close_with(option)
        @emit.call(:menu_option_chosen, { title: top.title, key: option.key, action: option.action })
        pop
        option
      end
    end
  end
end
