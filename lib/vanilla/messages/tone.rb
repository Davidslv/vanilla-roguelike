# frozen_string_literal: true

module Vanilla
  module Messages
    # Which messages are bad news and which are good (#238, Proposal 014 Part 8).
    # The message panel starts danger with "!" and good news with "+", so the
    # tone reads without colour. Keyed by locale key, because the importance
    # levels in MessageSystem mix both ("You slay" and "hits you" are both :high).
    module Tone
      DANGER_PREFIX = '!'
      GOOD_PREFIX = '+'

      DANGER = %w[
        combat.enemy_hit combat.flee_failed combat.gold_stolen combat.armor_corroded
        hunger.hungry hunger.weak hunger.starving
        status.poisoned status.poison_damage status.stunned status.starving
        items.cursed items.inventory_full
        exploration.trap_triggered environment.hazard
        events.low_health events.boss_appears
      ].freeze

      GOOD = %w[
        combat.player_kill combat.flee_success
        loot.picked_up loot.picked_up_gold
        progression.level_up progression.new_ability
        status.healed status.poison_ended hunger.ok exploration.secret_found events.achievement
      ].freeze

      # @param key [String, Symbol] a locale key such as "combat.enemy_hit"
      # @return [String, nil] "!", "+" or nil
      def self.prefix_for(key)
        key = key.to_s
        return DANGER_PREFIX if DANGER.include?(key) || key.start_with?('death.')

        GOOD_PREFIX if GOOD.include?(key)
      end
    end
  end
end
