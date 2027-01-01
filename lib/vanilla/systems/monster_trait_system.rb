# frozen_string_literal: true

module Vanilla
  module Systems
    # Monster traits that act when a monster's hit lands (#189).
    #
    # - :poison (Rattlesnake): the target takes POISON_DAMAGE a turn for
    #   POISON_TURNS turns. Another bite starts the count again.
    # - :steal_gold (Cutpurse): takes STEAL_SHARE of the target's gold and
    #   breaks off the fight. MonsterAISystem then walks it away.
    # - :corrode (Acid Slime): the target's equipped armor loses
    #   CORRODE_AMOUNT defense, down to 0.
    #
    # Combat events are handled after the whole fight, and a fight runs until
    # one side dies. So CombatSystem calls #monster_hit straight after each
    # hit, the same way it asks LootSystem for loot.
    class MonsterTraitSystem < System
      POISON_TURNS = 4
      POISON_DAMAGE = 1
      STEAL_SHARE = 0.5
      CORRODE_AMOUNT = 1

      def initialize(world)
        super(world)
        @world.subscribe(:turn_ended, self)
      end

      # Traits act on hits and turns, not frames.
      def update(_delta_time); end

      def handle_event(event_type, _data)
        return unless event_type == :turn_ended

        entities_with(:poison, :health).each { |entity| poison_tick(entity) }
      end

      # Apply the attacker's trait to a target that survived the hit.
      # @param attacker [Entity] the monster whose hit landed
      # @param target [Entity] the entity it hit
      # @return [Boolean] true when the attacker breaks off the fight
      def monster_hit(attacker, target)
        case attacker.get_component(:trait)&.name
        when :poison then poison(attacker, target)
        when :steal_gold then return steal_gold(attacker, target)
        when :corrode then corrode(attacker, target)
        end
        false
      end

      private

      def poison(attacker, target)
        existing = target.get_component(:poison)
        if existing
          existing.turns_left = POISON_TURNS
        else
          target.add_component(Vanilla::Components::PoisonComponent.new(turns_left: POISON_TURNS))
          emit_event(:poisoned, { entity_id: target.id, source_name: attacker.name })
        end
      end

      def poison_tick(entity)
        health = entity.get_component(:health)
        poison = entity.get_component(:poison)
        health.current_health = [health.current_health - POISON_DAMAGE, 0].max
        poison.turns_left -= 1
        emit_event(:poison_damage, { entity_id: entity.id, damage: POISON_DAMAGE, current_health: health.current_health })
        return @world.player_died(cause: :poison) if health.current_health.zero? && entity.has_tag?(:player)
        return if poison.turns_left.positive?

        entity.remove_component(:poison)
        emit_event(:poison_ended, { entity_id: entity.id })
      end

      def steal_gold(thief, target)
        purse = target.get_component(:currency)
        return false unless purse&.value&.positive?

        amount = (purse.value * STEAL_SHARE).ceil
        purse.value -= amount
        fleeing(thief).stolen_gold += amount
        emit_event(:gold_stolen, { entity_id: target.id, thief_id: thief.id, thief_name: thief.name,
                                   amount: amount, gold_left: purse.value })
        true
      end

      def fleeing(thief)
        thief.get_component(:fleeing) || thief.add_component(Vanilla::Components::FleeingComponent.new).get_component(:fleeing)
      end

      def corrode(attacker, target)
        armor = Vanilla::Equipment.equipped_items(target).find { |item| defense_of(item).positive? }
        return unless armor

        modifiers = armor.get_component(:equippable).stat_modifiers
        modifiers[:defense] -= CORRODE_AMOUNT
        emit_event(:armor_corroded, { entity_id: target.id, source_name: attacker.name,
                                      item_name: armor.get_component(:item).name, defense: modifiers[:defense] })
      end

      def defense_of(item)
        item.get_component(:equippable).stat_modifiers.fetch(:defense, 0)
      end
    end
  end
end
