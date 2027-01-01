# frozen_string_literal: true

module Vanilla
  # Colour themes (#242, Proposal 014 Part 6). Each maps a role (the player,
  # a monster, danger, a title) to a colour. Colour only adds to what the
  # words and symbols already say: a spec checks that every screen with its
  # colour codes removed reads the same as in mono.
  #
  # - standard: the 16 ANSI colours, so it follows the terminal's palette
  # - high-contrast: white, yellow and cyan on black, at least 7:1
  # - colour-blind: the Okabe-Ito palette; ! and + still mark danger and good news
  # - mono: no colour; bold titles and a reversed focus only
  class Theme
    # What --theme accepts, and the key in THEMES
    NAMES = {
      'standard' => :standard,
      'high-contrast' => :high_contrast,
      'colour-blind' => :colour_blind,
      'mono' => :mono
    }.freeze

    BLACK = [0, 0, 0].freeze
    BOLD = { ansi: '1' }.freeze
    REVERSE = { ansi: '7' }.freeze
    FAINT = { ansi: '2' }.freeze

    # ansi: the 16-colour code; rgb: the truecolor value, used only when the
    # terminal supports it. background: what a truecolor theme draws on.
    # minimum_contrast: the WCAG 2 ratio each rgb colour must reach on it.
    THEMES = {
      standard: {
        colours: {
          player: { ansi: '1;33' }, monster: { ansi: '31' }, stairs: { ansi: '36' }, item: { ansi: '32' },
          danger: { ansi: '31' }, good: { ansi: '32' }, dim: FAINT, title: BOLD, focus: REVERSE
        }
      },
      high_contrast: {
        background: BLACK, minimum_contrast: 7.0,
        colours: {
          player: { ansi: '93', rgb: [255, 255, 0] }, monster: { ansi: '95', rgb: [255, 128, 255] },
          stairs: { ansi: '96', rgb: [0, 255, 255] }, item: { ansi: '92', rgb: [128, 255, 128] },
          danger: { ansi: '91', rgb: [255, 136, 136] }, good: { ansi: '92', rgb: [128, 255, 128] },
          title: BOLD, focus: REVERSE # no dimming: it lowers contrast
        }
      },
      colour_blind: {
        background: BLACK, minimum_contrast: 4.5,
        # Okabe-Ito yellow, vermillion, sky blue and bluish green. Its blue
        # (0, 114, 178) is left out: 4.3:1 on black is under 4.5.
        colours: {
          player: { ansi: '93', rgb: [240, 228, 66] }, monster: { ansi: '31', rgb: [213, 94, 0] },
          stairs: { ansi: '96', rgb: [86, 180, 233] }, item: { ansi: '32', rgb: [0, 158, 115] },
          danger: { ansi: '31', rgb: [213, 94, 0] }, good: { ansi: '32', rgb: [0, 158, 115] },
          dim: FAINT, title: BOLD, focus: REVERSE
        }
      },
      mono: { colours: { title: BOLD, focus: REVERSE } }
    }.freeze

    TRUECOLOR_THEMES = [:high_contrast, :colour_blind].freeze
    TRUECOLOR_TERMS = ['truecolor', '24bit'].freeze
    RESET = "\e[0m"

    attr_reader :name

    # @param env [Hash] the environment: NO_COLOR, COLORTERM
    # @param no_color [Boolean] --no-color
    # @param name [String, nil] --theme, e.g. "high-contrast"
    # @return [Theme]
    def self.select(env:, no_color: false, name: nil)
      return build(:mono) if no_color || !env['NO_COLOR'].to_s.empty?

      key = name ? NAMES.fetch(name) { raise ArgumentError, "Unknown theme #{name}. Themes: #{NAMES.keys.join(', ')}" } : :standard
      build(key, truecolor: TRUECOLOR_TERMS.include?(env['COLORTERM']))
    end

    def self.build(name, truecolor: false)
      new(name, THEMES.fetch(name), truecolor)
    end

    # The theme the game chose, or mono when none was (specs, the harness).
    def self.current
      Vanilla::ServiceRegistry.get(:theme) || MONO
    end

    def initialize(name, spec, truecolor)
      @name = name
      @spec = spec
      @truecolor = truecolor && TRUECOLOR_THEMES.include?(name)
    end

    def truecolor?
      @truecolor
    end

    # The text in its role's colour, then back to the theme's background.
    def paint(role, text)
      colour = @spec[:colours][role]
      return text unless colour

      "#{code(colour)}#{text}#{RESET}#{background}"
    end

    # A whole frame line on the theme's background.
    def line(text)
      "#{background}#{text}"
    end

    private

    def code(colour)
      return "\e[38;2;#{colour[:rgb].join(';')}m" if truecolor? && colour[:rgb]

      "\e[#{colour[:ansi]}m"
    end

    def background
      truecolor? && @spec[:background] ? "\e[48;2;#{@spec[:background].join(';')}m" : ''
    end

    MONO = build(:mono)
  end
end
