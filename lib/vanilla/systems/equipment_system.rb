# frozen_string_literal: true

module Vanilla
  module Systems
    # Puts equipment on and takes it off. Slot rules live in Vanilla::Equipment.
    class EquipmentSystem < System
      def initialize(world)
        super(world)
        @logger = Vanilla::Logger.instance
      end

      # Equipment changes through toggle_equip, not on a tick.
      def update(_dt); end

      # Equip the item, or unequip it if it is already equipped.
      # @param entity [Entity] the wearer
      # @param item [Entity] an equippable item in the wearer's inventory
      # @return [Boolean] true if the item was equipped or unequipped
      def toggle_equip(entity, item)
        inventory = entity.get_component(:inventory)
        equippable = item.get_component(:equippable)
        return false unless inventory&.items&.include?(item) && equippable

        equippable.equipped ? unequip(entity, item) : equip(entity, item)
        true
      end

      private

      def equip(entity, item)
        equippable = item.get_component(:equippable)
        free_slots(entity, Vanilla::Equipment.slots_freed_by(equippable.slot))
        equippable.equipped = true
        emit_event(:item_equipped, { entity_id: entity.id, item_id: item.id })
        @logger.info("Item equipped: #{item.get_component(:item).name}")
      end

      def unequip(entity, item)
        item.get_component(:equippable).equipped = false
        emit_event(:item_unequipped, { entity_id: entity.id, item_id: item.id })
        @logger.info("Item unequipped: #{item.get_component(:item).name}")
      end

      def free_slots(entity, slots)
        Vanilla::Equipment.equipped_items(entity).each do |worn|
          unequip(entity, worn) if slots.include?(worn.get_component(:equippable).slot)
        end
      end
    end
  end
end
