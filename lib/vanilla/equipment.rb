# frozen_string_literal: true

module Vanilla
  # Equipment rules (Proposal 013, #135).
  #
  # EquippableComponent stores the slot and the stat modifiers. The rules live
  # here. Effective stats are computed at attack time from what is equipped,
  # so CombatComponent keeps only the base stats and cannot drift out of sync.
  module Equipment
    module_function

    # @param entity [Entity]
    # @return [Integer] base attack plus the attack modifiers of equipped items
    def effective_attack(entity)
      entity.get_component(:combat).attack_power + modifier_total(entity, :attack)
    end

    # @param entity [Entity]
    # @return [Integer] base defense plus the defense modifiers of equipped items
    def effective_defense(entity)
      entity.get_component(:combat).defense + modifier_total(entity, :defense)
    end

    # @param entity [Entity]
    # @return [Array<Entity>] the items the entity has equipped
    def equipped_items(entity)
      inventory = entity.get_component(:inventory)
      return [] unless inventory

      inventory.items.select { |item| item.get_component(:equippable)&.equipped }
    end

    # @param entity [Entity]
    # @param stat [Symbol] :attack or :defense
    # @return [Integer]
    def modifier_total(entity, stat)
      equipped_items(entity).sum { |item| item.get_component(:equippable).stat_modifiers.fetch(stat, 0) }
    end
  end
end
