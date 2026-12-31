# frozen_string_literal: true

module Vanilla
  # Equipment rules (Proposal 013, #135).
  #
  # EquippableComponent stores the slot and the stat modifiers. The rules live
  # here. Effective stats are computed at attack time from what is equipped,
  # so CombatComponent keeps only the base stats and cannot drift out of sync.
  module Equipment
    WEAPON = { item_type: :weapon, character: Vanilla::Support::TileType::WEAPON, color: :cyan }.freeze
    ARMOR = { item_type: :armor, character: Vanilla::Support::TileType::ARMOR, color: :blue }.freeze

    # Every piece of equipment the dungeon can hold. from_level is the
    # shallowest depth it can be found at. Deeper tiers drop less often:
    # the drop weight comes from TIER_WEIGHTS by from_level.
    EQUIPMENT = {
      dagger: { name: 'Dagger', slot: :right_hand, modifiers: { attack: 2 }, from_level: 1, **WEAPON },
      mace: { name: 'Mace', slot: :right_hand, modifiers: { attack: 3 }, from_level: 1, **WEAPON },
      long_sword: { name: 'Long Sword', slot: :right_hand, modifiers: { attack: 5 }, from_level: 3, **WEAPON },
      two_handed_sword: { name: 'Two-Handed Sword', slot: :both_hands, modifiers: { attack: 7 }, from_level: 5,
                          **WEAPON },
      leather_armor: { name: 'Leather Armor', slot: :body, modifiers: { defense: 2 }, from_level: 1, **ARMOR },
      chain_mail: { name: 'Chain Mail', slot: :body, modifiers: { defense: 4 }, from_level: 3, **ARMOR }
    }.freeze

    # Drop weight by from_level. Weaker tiers are more common.
    TIER_WEIGHTS = { 1 => 4, 3 => 2, 5 => 1 }.freeze

    # Equipping into a slot also takes off whatever is in these slots.
    # A two-handed weapon needs both hands; a one-handed weapon ends two-handed grip.
    HAND_SLOTS = [:right_hand, :left_hand].freeze
    SLOT_CONFLICTS = {
      both_hands: HAND_SLOTS,
      right_hand: [:both_hands],
      left_hand: [:both_hands]
    }.freeze

    module_function

    # Build an item entity from a row of EQUIPMENT.
    # @param key [Symbol] a key of EQUIPMENT
    # @return [Entity]
    # @raise [KeyError] for an unknown key
    def build(key)
      row = EQUIPMENT.fetch(key)
      item = Vanilla::Entities::Entity.new
      item.name = row[:name]
      item.add_component(Vanilla::Components::ItemComponent.new(name: row[:name], item_type: row[:item_type]))
      item.add_component(Vanilla::Components::EquippableComponent.new(slot: row[:slot],
                                                                      stat_modifiers: row[:modifiers].dup))
      item.add_component(Vanilla::Components::RenderComponent.new(character: row[:character], color: row[:color]))
      item
    end

    # Pick which equipment drops at a depth.
    # @param depth [Integer] the current level
    # @param roll [Float] a number in 0...1 from the global seed
    # @return [Symbol] a key of EQUIPMENT found at or above the depth
    def drop_for(depth, roll)
      eligible = EQUIPMENT.select { |_, row| row[:from_level] <= depth }
      target = roll * eligible.sum { |_, row| TIER_WEIGHTS.fetch(row[:from_level]) }
      eligible.each do |key, row|
        target -= TIER_WEIGHTS.fetch(row[:from_level])
        return key if target.negative?
      end
      eligible.keys.last
    end

    # @param slot [Symbol] the slot being equipped
    # @return [Array<Symbol>] the slots that must be emptied first, including slot itself
    def slots_freed_by(slot)
      [slot, *SLOT_CONFLICTS.fetch(slot, [])]
    end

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
