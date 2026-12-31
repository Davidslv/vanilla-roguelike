# frozen_string_literal: true

# Loads the item and inventory components and the item helpers.
# Item use and drop live in UseItemCommand/ItemUseSystem and
# DropItemCommand/ItemDropSystem.
module Vanilla
  require_relative 'components/inventory_component'
  require_relative 'components/item_component'
  require_relative 'components/equippable_component'
  require_relative 'components/consumable_component'
  require_relative 'components/effect_component'
  require_relative 'components/durability_component'
  require_relative 'components/key_component'
  require_relative 'components/currency_component'

  require_relative 'entities/item'
  require_relative 'inventory/item_factory'
  require_relative 'inventory/item_registry'
end
