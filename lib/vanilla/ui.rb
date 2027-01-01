# frozen_string_literal: true

module Vanilla
  # The interface model (Proposal 014, Part 1). Systems describe what is on
  # screen with these values, and the presentations draw them. UI state only:
  # never saved, and never read by game systems.
  module UI
    # One choice in a menu. key: what the player presses ("1", "a", "esc").
    # action: a Symbol the menu's owner acts on. target: what it acts on,
    # such as an item id.
    Option = Data.define(:key, :label, :detail, :action, :target) do
      def initialize(key:, label:, action:, detail: nil, target: nil)
        super
      end
    end

    # A question with options. focus: the index of the focused option.
    # cancel: the Option Esc chooses, or nil when the player must choose.
    # view: :box under the map, or :screen in place of it (#240).
    # detail: lines of text under the title. id: which menu this is, when its
    # owner handles more keys than choosing (the inventory's sections and
    # search). extra_keys: those keys, for the hint line. hint: a whole hint
    # line in place of the usual one (while typing a search).
    Menu = Data.define(:title, :options, :focus, :cancel, :view, :detail, :id, :extra_keys, :hint) do
      def initialize(title:, options:, cancel:, focus: 0, view: :box, detail: [], id: nil, extra_keys: [], hint: nil)
        super
      end

      def focused_option
        options[focus]
      end

      def must_choose?
        cancel.nil?
      end

      def keys
        options.map(&:key)
      end

      # Lettered lists (the inventory) use j and k as item letters, so only
      # the arrow keys move the focus there.
      def lettered?
        keys.any? { |key| key.match?(/\A[a-z]\z/) }
      end
    end

    # A drawn option line: "| > 1  Attack" in a box, " > a  Apple" on a screen.
    OPTION_LINE = /\A(?:\| | )[ >] (\S+)  \S/
    ANSI_CODE = /\e\[\d*m/

    # The option key drawn on a line of the screen, or nil. A mouse click
    # names a row; this finds the option there (#241).
    def self.option_key_in(line)
      line.to_s.gsub(ANSI_CODE, '')[OPTION_LINE, 1]
    end
  end
end

require_relative 'ui/menu_stack'
