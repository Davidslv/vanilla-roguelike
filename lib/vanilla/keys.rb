# frozen_string_literal: true

module Vanilla
  # Every key, with the words the hint line and the help screen show for it
  # (#238, #240, Proposal 014 key map). A spec checks that InputHandler acts
  # on every map key, so the hint line never names a key that does nothing.
  module Keys
    # keys: what the keyboard sends; label: how the hint line names them.
    Binding = Data.define(:keys, :label, :action)

    MAP = [
      Binding.new(keys: ['h', 'j', 'k', 'l', "\e[A", "\e[B", "\e[C", "\e[D"], label: 'hjkl', action: 'move'),
      Binding.new(keys: ['.', 'z'], label: '.', action: 'rest'),
      Binding.new(keys: ['i', 'm'], label: 'i', action: 'items'),
      Binding.new(keys: ['p', "\u0010"], label: 'p', action: 'messages'),
      Binding.new(keys: ['?'], label: '?', action: 'help'),
      Binding.new(keys: ['q', "\u0003"], label: 'q', action: 'quit')
    ].freeze

    QUIT = MAP.last

    # Map keys help lists that the hint line has no room for
    MAP_MORE = [
      Binding.new(keys: ['o'], label: 'o', action: 'settings'),
      Binding.new(keys: ['t'], label: 't', action: 'status summary')
    ].freeze

    # The hint line says hjkl to fit under the map; help names the arrows too.
    MAP_HELP = [MAP.first.with(label: 'hjkl/arrows'), *MAP[1...-1], *MAP_MORE, MAP.last].freeze

    # Keys in the fight, loot and item menus
    MENU = [
      Binding.new(keys: ('1'..'9').to_a, label: '1-9', action: 'choose'),
      Binding.new(keys: ["\e[A", "\e[B", 'k', 'j'], label: 'up/down or k/j', action: 'move the focus'),
      Binding.new(keys: ["\r"], label: 'enter', action: 'choose the focused option'),
      Binding.new(keys: ["\e"], label: 'esc', action: 'back, unless the menu says you must choose')
    ].freeze

    # Keys on the inventory screen, on top of the menu keys
    INVENTORY = [
      Binding.new(keys: (('a'..'u').to_a - ['q']), label: 'a-u', action: 'choose an item (q always quits)'),
      Binding.new(keys: ["\e[D", "\e[C"], label: 'left/right', action: 'switch section'),
      Binding.new(keys: ['/'], label: '/', action: 'search by name')
    ].freeze

    # Keys on the message history screen
    HISTORY = [
      Binding.new(keys: ["\e[A", "\e[B"], label: 'up/down', action: 'scroll one line'),
      Binding.new(keys: ["\e[5~", "\e[6~"], label: 'pgup/pgdn', action: 'scroll one page'),
      Binding.new(keys: ['/'], label: '/', action: 'search')
    ].freeze

    # Keys that work only with speech on (#245)
    SPEECH = [
      Binding.new(keys: ['r'], label: 'r', action: 'repeat the last thing said'),
      Binding.new(keys: [], label: 'any key', action: 'stop speaking')
    ].freeze

    # The help screen (?), one heading per place the keys work
    HELP = [
      ['On the map', MAP_HELP],
      ['In a menu', MENU],
      ['In the inventory', INVENTORY],
      ['In the message history', HISTORY],
      ['With speech on', SPEECH]
    ].freeze

    HINT_GAP = '   '
    HELP_LABEL_WIDTH = 16

    # "hjkl move   . rest   i items   p messages   ? help   q quit"
    def self.hint(bindings)
      bindings.map { |binding| "#{binding.label} #{binding.action}" }.join(HINT_GAP)
    end

    # "On the map", then "  hjkl/arrows      move", and so on
    def self.help_lines
      HELP.flat_map do |heading, bindings|
        [heading, *bindings.map { |binding| "  #{binding.label.ljust(HELP_LABEL_WIDTH)} #{binding.action}" }, '']
      end[0...-1]
    end
  end
end
