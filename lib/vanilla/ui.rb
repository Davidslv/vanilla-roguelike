# frozen_string_literal: true

module Vanilla
  # The interface model (Proposal 014, Part 1). Systems describe what is on
  # screen with these values, and the presentations draw them. UI state only:
  # never saved, and never read by game systems.
  module UI
    # One choice in a menu. key: what the player presses ("1", "esc").
    # action: a Symbol the menu's owner acts on.
    Option = Data.define(:key, :label, :detail, :action)

    # A question with options. focus: the index of the focused option.
    # cancel: the Option Esc chooses, or nil when the player must choose.
    Menu = Data.define(:title, :options, :focus, :cancel) do
      def focused_option
        options[focus]
      end

      def must_choose?
        cancel.nil?
      end

      def keys
        options.map(&:key)
      end
    end
  end
end

require_relative 'ui/menu_stack'
