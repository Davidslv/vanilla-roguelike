# frozen_string_literal: true

module Vanilla
  # The six monsters (Proposal 013, #187). MonsterSystem spawns from this
  # table; the trait systems (#188, #189, #190) act on each monster's trait.
  #
  # A monster's health and damage are the depth's baseline plus its extras:
  # health 10 + 2 per depth, damage 1 + 1 every two depths.
  module Monsters
    # @!attribute first_depth the shallowest floor it appears on
    # @!attribute weight how often it spawns, against the others allowed there
    Kind = Data.define(:name, :glyph, :extra_health, :extra_damage, :base_xp, :trait, :first_depth, :weight)

    TABLE = [
      Kind.new(name: 'Bat', glyph: 'B', extra_health: 0, extra_damage: 0, base_xp: 2,
               trait: :erratic, first_depth: 1, weight: 4),
      Kind.new(name: 'Rattlesnake', glyph: 'R', extra_health: 0, extra_damage: 1, base_xp: 3,
               trait: :poison, first_depth: 1, weight: 3),
      Kind.new(name: 'Zombie', glyph: 'Z', extra_health: 12, extra_damage: 1, base_xp: 4,
               trait: :slow, first_depth: 2, weight: 3),
      Kind.new(name: 'Cutpurse', glyph: 'C', extra_health: 3, extra_damage: 1, base_xp: 4,
               trait: :steal_gold, first_depth: 3, weight: 2),
      Kind.new(name: 'Acid Slime', glyph: 'S', extra_health: 8, extra_damage: 2, base_xp: 6,
               trait: :corrode, first_depth: 5, weight: 2),
      Kind.new(name: 'Troll', glyph: 'T', extra_health: 15, extra_damage: 3, base_xp: 8,
               trait: :regenerate, first_depth: 7, weight: 1)
    ].freeze

    module_function

    # @return [Array<Kind>] the monsters that can appear on this floor
    def at_depth(depth)
      TABLE.select { |kind| kind.first_depth <= depth }
    end

    # @return [Kind, nil]
    def find(name)
      TABLE.find { |kind| kind.name == name }
    end
  end
end
