# frozen_string_literal: true

module Vanilla
  module Messages
    # Builds the options for the inventory list and the item action menu.
    # Pure, so MessageSystem only decides when to show them.
    module InventoryMenu
      module_function

      # @param items [Array<Entity>] the inventory, in order
      # @return [Array<Hash>] one :select_item option per item, keyed 1, 2, 3...
      def item_options(items)
        items.each_with_index.map do |item, index|
          { key: (index + 1).to_s, content: list_label(item), callback: :select_item, item_id: item.id }
        end
      end

      # @param item [Entity]
      # @return [Array<Hash>] the actions for one item: equip or use, drop, back
      def action_options(item)
        name = name(item)
        [
          first_action(item, name),
          { key: '2', content: I18n.t("menu.option.drop", item: name), callback: :drop_item, item_id: item.id },
          { key: 'b', content: I18n.t("menu.option.back"), callback: :show_inventory }
        ]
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

      # @param item [Entity]
      # @return [String] the name with its stack size and equipped mark
      def list_label(item)
        label = name(item)
        item_comp = item.get_component(:item)
        label += " (x#{item_comp.stack_size})" if item_comp&.stackable? && item_comp.stack_size > 1
        label += " #{I18n.t('inventory.equipped_suffix')}" if equipped?(item)
        label
      end

      # @return [Hash] Equip/Unequip for equipment, Use for everything else
      def first_action(item, name)
        if item.has_component?(:equippable)
          verb = equipped?(item) ? "menu.option.unequip" : "menu.option.equip"
          { key: '1', content: I18n.t(verb, item: name), callback: :toggle_equip, item_id: item.id }
        else
          { key: '1', content: I18n.t("menu.option.use", item: name), callback: :use_item, item_id: item.id }
        end
      end
    end
  end
end
