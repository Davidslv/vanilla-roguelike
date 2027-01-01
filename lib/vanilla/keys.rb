# frozen_string_literal: true

module Vanilla
  # The keys that work on the map, with the words the hint line shows for them
  # (#238, Proposal 014 key map). A spec checks that InputHandler acts on every
  # key listed here, so the hint line never names a key that does nothing.
  module Keys
    # keys: what the keyboard sends; label: how the hint line names them.
    Binding = Data.define(:keys, :label, :action)

    MAP = [
      Binding.new(keys: ['h', 'j', 'k', 'l', "\e[A", "\e[B", "\e[C", "\e[D"], label: 'hjkl/arrows', action: 'move'),
      Binding.new(keys: ['.', 'z'], label: '.', action: 'rest'),
      Binding.new(keys: ['m'], label: 'm', action: 'menu'),
      Binding.new(keys: ['q', "\u0003"], label: 'q', action: 'quit')
    ].freeze

    # Shown on the hint line after a menu's own keys.
    CLOSE_MENU = Binding.new(keys: ["\e", 'm'], label: 'esc', action: 'close')
    QUIT = MAP.last

    HINT_GAP = '   '

    # "hjkl/arrows move   . rest   m menu   q quit"
    def self.hint(bindings)
      bindings.map { |binding| "#{binding.label} #{binding.action}" }.join(HINT_GAP)
    end
  end
end
