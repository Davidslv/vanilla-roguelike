# frozen_string_literal: true

require 'yaml'
require 'fileutils'
require_relative 'theme'

module Vanilla
  # The player's settings (#243, Proposal 014 Part 5), saved as YAML in
  # ~/.config/vanilla/settings.yml (or $XDG_CONFIG_HOME/vanilla). The first
  # launch, when there is no file yet, offers the presets.
  #
  # UI settings only: never read by game systems except to decide what to
  # show, and never part of a save or a replay.
  class Settings < Data.define(:presentation, :speech, :speech_rate, :theme, :verbosity, :menu_wrap, :mouse,
                               :pause_on_danger, :bump_to_attack)
    # The values each setting may take, in the order the settings screen steps through them.
    CHOICES = {
      # visual: the map and full screens; screen-reader: new lines only (#244)
      presentation: ['visual', 'screen-reader'],
      # Self-voicing through say, spd-say or espeak-ng (#245); rate in words per minute
      speech: [false, true],
      speech_rate: [175, 220, 260, 140],
      theme: Theme::NAMES.keys,
      verbosity: ['normal', 'brief'],
      menu_wrap: [true, false],
      mouse: [true, false],
      pause_on_danger: [false, true],
      bump_to_attack: [false, true]
    }.freeze

    DEFAULT = new(**CHOICES.transform_values(&:first))

    # The first-launch choices, in the order the presets screen lists them
    PRESETS = {
      standard: { settings: DEFAULT },
      vision: { settings: DEFAULT.with(presentation: 'screen-reader', speech: true) },
      low_vision: { settings: DEFAULT.with(theme: 'high-contrast') },
      reading: { settings: DEFAULT.with(verbosity: 'brief', pause_on_danger: true) },
      colour_blind: { settings: DEFAULT.with(theme: 'colour-blind') }
    }.freeze

    # Messages shown under the map for each verbosity
    MESSAGE_COUNTS = { 'normal' => 5, 'brief' => 3 }.freeze

    # @return [Settings, nil] nil when there is no file yet: the first launch
    def self.load(path)
      return nil unless File.exist?(path)

      saved = YAML.safe_load_file(path) || {}
      new(**DEFAULT.to_h.to_h do |key, default|
        value = saved[key.to_s]
        [key, CHOICES.fetch(key).include?(value) ? value : default]
      end)
    end

    def self.default_path(env = ENV)
      File.join(env['XDG_CONFIG_HOME'] || File.join(Dir.home, '.config'), 'vanilla', 'settings.yml')
    end

    # The settings in use, or the defaults (specs, the harness).
    def self.current
      Vanilla::ServiceRegistry.get(:settings) || DEFAULT
    end

    def save(path)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, to_h.transform_keys(&:to_s).to_yaml)
    end

    # The value after this one, wrapping: what choosing a setting does.
    def next_value(key)
      choices = CHOICES.fetch(key)
      # A value from the command line (--speech-rate=200) steps to the first choice
      choices[((choices.index(public_send(key)) || -1) + 1) % choices.size]
    end

    # Whether a setting differs from the default. The settings screen marks it *.
    def changed?(key)
      public_send(key) != DEFAULT.public_send(key)
    end

    def message_count
      MESSAGE_COUNTS.fetch(verbosity)
    end

    def screen_reader?
      presentation == 'screen-reader'
    end
  end
end
