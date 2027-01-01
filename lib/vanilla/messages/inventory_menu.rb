# frozen_string_literal: true

require_relative '../ui'

module Vanilla
  module Messages
    # Builds the inventory and item action screens (#240, Proposal 014).
    # Pure, so MessageSystem only decides when to show them.
    #
    #   Inventory 3/20
    #
    #    > a  Short Sword           (wielded)
    #      b  Healing Potion        x3
    module InventoryMenu
      module_function

      # One letter per slot. q is left out so it always quits: a-p and r-u
      # cover all 20 slots.
      LETTERS = (('a'..'u').to_a - ['q']).freeze
      # Lines up the stack count and equipped mark after the names.
      NAME_WIDTH = 22
      # Slots that hold a weapon: an item there is wielded, anywhere else worn.
      HAND_SLOTS = [:left_hand, :right_hand, :both_hands].freeze

      # @param inventory [Components::InventoryComponent]
      # @return [UI::Menu] the inventory as a full screen, items keyed by letter
      def inventory_menu(inventory)
        items = inventory.items
        options = items.first(LETTERS.size).each_with_index.map do |item, index|
          UI::Option.new(key: LETTERS[index], label: list_label(item), action: :select_item, target: item.id)
        end
        UI::Menu.new(title: I18n.t('menu.title.inventory', count: items.size, max: inventory.max_size),
                     options: options, view: :screen,
                     detail: items.empty? ? [I18n.t('inventory.empty')] : [],
                     cancel: UI::Option.new(key: 'esc', label: I18n.t('menu.option.back'), action: :close))
      end

      # @param item [Entity]
      # @return [UI::Menu] one item: a line of detail, then numbered actions
      def actions_menu(item)
        description = item.get_component(:item)&.description.to_s
        UI::Menu.new(title: list_label(item), options: [first_action(item), drop_action(item)], view: :screen,
                     detail: description.empty? ? [] : [description],
                     cancel: UI::Option.new(key: 'esc', label: I18n.t('menu.option.back_to_inventory'), action: :back))
      end

      # @param item [Entity]
      # @return [String] the item's display name
      def name(item)
        item.get_component(:item)&.name || item.name || "Item"
      end

      # @param item [Entity]
      # @return [Boolean]
      def equipped?(item)
        item.get_component(:equippable)&.equipped || false
      end

      # "Healing Potion        x3", "Short Sword           (wielded)", "Apple"
      def list_label(item)
        notes = [stack_note(item), equipped_note(item)].compact
        return name(item) if notes.empty?

        "#{name(item).ljust(NAME_WIDTH)}#{notes.join('  ')}"
      end

      def stack_note(item)
        item_comp = item.get_component(:item)
        "x#{item_comp.stack_size}" if item_comp&.stackable? && item_comp.stack_size > 1
      end

      # "(wielded)" for a weapon in hand, "(worn)" for anything else equipped
      def equipped_note(item)
        return unless equipped?(item)

        slot = item.get_component(:equippable).slot
        I18n.t(HAND_SLOTS.include?(slot) ? 'menu.equipped.wielded' : 'menu.equipped.worn')
      end

      # Equip or Unequip for equipment, Use for everything else
      def first_action(item)
        if item.has_component?(:equippable)
          label = I18n.t(equipped?(item) ? 'menu.option.unequip' : 'menu.option.equip')
          UI::Option.new(key: '1', label: label, action: :toggle_equip, target: item.id)
        else
          UI::Option.new(key: '1', label: I18n.t('menu.option.use'), action: :use_item, target: item.id)
        end
      end

      def drop_action(item)
        UI::Option.new(key: '2', label: I18n.t('menu.option.drop'), action: :drop_item, target: item.id)
      end
    end
  end
end
