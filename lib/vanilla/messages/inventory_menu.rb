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
      # Left and Right step through these (#240). Each names the item types it
      # shows; All shows everything, food and keys included.
      SECTIONS = [
        [:all, nil],
        [:weapons, [:weapon]],
        [:armour, [:armor]],
        [:potions, [:potion]],
        [:scrolls, [:scroll]]
      ].freeze
      SECTION_KEYS = ['left/right section', '/ search'].freeze
      SEARCH_CURSOR = '_'

      # @param inventory [Components::InventoryComponent]
      # @param section [Integer] index into SECTIONS
      # @param query [String] search text; items whose name contains it
      # @param typing [Boolean] whether the player is typing the search
      # @return [UI::Menu] the inventory as a full screen, items keyed by
      #   letter. An item keeps its letter in every section and search.
      def inventory_menu(inventory, section: 0, query: '', typing: false)
        items = inventory.items
        options = items.first(LETTERS.size).each_with_index.filter_map do |item, index|
          next unless shown?(item, section, query)

          UI::Option.new(key: LETTERS[index], label: list_label(item), action: :select_item, target: item.id)
        end
        UI::Menu.new(title: I18n.t('menu.title.inventory', count: items.size, max: inventory.max_size),
                     options: options, view: :screen, id: :inventory,
                     detail: detail_lines(items, options, section, query, typing),
                     extra_keys: SECTION_KEYS, hint: typing ? I18n.t('menu.search.typing_hint') : nil,
                     cancel: UI::Option.new(key: 'esc', label: I18n.t('menu.option.back'), action: :close))
      end

      def shown?(item, section, query)
        types = SECTIONS[section].last
        in_section = types.nil? || types.include?(item.get_component(:item)&.item_type)
        in_section && name(item).downcase.include?(query.downcase)
      end

      # "< [All] | Weapons | Armour | Potions | Scrolls >", then the search and
      # a line when nothing is listed
      def detail_lines(items, options, section, query, typing)
        lines = [section_bar(section)]
        lines << "#{I18n.t('menu.search.label')} #{query}#{SEARCH_CURSOR if typing}" if typing || !query.empty?
        lines << empty_line(items, query) if options.empty?
        lines
      end

      def section_bar(current)
        names = SECTIONS.each_with_index.map do |(key, _types), index|
          label = I18n.t("menu.section.#{key}")
          index == current ? "[#{label}]" : label
        end
        "< #{names.join(' | ')} >"
      end

      def empty_line(items, query)
        return I18n.t('inventory.empty') if items.empty?

        I18n.t(query.empty? ? 'menu.search.none_here' : 'menu.search.no_match')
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
