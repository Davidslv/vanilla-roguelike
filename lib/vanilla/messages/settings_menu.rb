# frozen_string_literal: true

require_relative '../ui'
require_relative '../settings'

module Vanilla
  module Messages
    # Builds the settings screen (o) and the first-launch presets (#243).
    # Pure, so MessageSystem only decides when to show them.
    #
    #   Settings
    #
    #    > 1  Theme             high-contrast *
    #      2  Messages          normal
    module SettingsMenu
      module_function

      LABEL_WIDTH = 18
      CHANGED_MARK = ' *'
      PRESET_WIDTH = 14

      # @param settings [Settings]
      # @param focus_key [Symbol, nil] the setting to focus, e.g. after changing it
      def settings_menu(settings, focus_key = nil)
        keys = Settings::CHOICES.keys
        options = keys.each_with_index.map do |key, index|
          UI::Option.new(key: (index + 1).to_s, label: setting_label(settings, key), action: :change_setting, target: key)
        end
        UI::Menu.new(title: I18n.t('menu.title.settings'), options: options, view: :screen, id: :settings,
                     focus: keys.index(focus_key) || 0, detail: [I18n.t('menu.settings.saved')],
                     cancel: UI::Option.new(key: 'esc', label: I18n.t('menu.option.back'), action: :close))
      end

      # "Theme             high-contrast *"
      def setting_label(settings, key)
        "#{I18n.t("menu.settings.#{key}").ljust(LABEL_WIDTH)}#{shown(settings.public_send(key))}" \
          "#{CHANGED_MARK if settings.changed?(key)}"
      end

      # true and false read as on and off
      def shown(value)
        return value unless [true, false].include?(value)

        I18n.t("menu.settings.#{value ? 'on' : 'off'}")
      end

      # The first launch: must be answered, so the player always picks.
      def presets_menu
        options = Settings::PRESETS.keys.each_with_index.map do |name, index|
          label = "#{I18n.t("menu.presets.#{name}.name").ljust(PRESET_WIDTH)}#{I18n.t("menu.presets.#{name}.about")}"
          UI::Option.new(key: (index + 1).to_s, label: label, action: :choose_preset, target: name)
        end
        UI::Menu.new(title: I18n.t('menu.title.presets'), options: options, view: :screen, id: :presets,
                     detail: [I18n.t('menu.presets.later')], cancel: nil)
      end
    end
  end
end
