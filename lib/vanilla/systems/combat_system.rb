# frozen_string_literal: true

require_relative 'system'

module Vanilla
  module Systems
    class CombatSystem < System
      def initialize(world)
        super(world)
        @logger = Vanilla::Logger.instance
        @active_combat = nil # { player: Entity, monster: Entity, turn: :player }
      end

      def update(_delta_time)
        # Combat is processed via commands, not in update loop
      end

      # Calculate damage from effective attack and defense, which include
      # the modifiers of equipped items (Vanilla::Equipment)
      # @param attacker [Entity] The attacking entity
      # @param defender [Entity] The defending entity
      # @return [Integer] The damage amount (minimum 1)
      def calculate_damage(attacker, defender)
        damage = Vanilla::Equipment.effective_attack(attacker) - Vanilla::Equipment.effective_defense(defender)
        [damage, 1].max
      end

      # Apply damage to a target entity
      # @param target [Entity] The entity taking damage
      # @param damage [Integer] The amount of damage
      # @param source [Entity, nil] The entity causing the damage (optional)
      def apply_damage(target, damage, source = nil)
        health = target.get_component(:health)
        return unless health

        old_health = health.current_health
        health.current_health = [old_health - damage, 0].max

        event_data = {
          target_id: target.id,
          damage: damage
        }
        if source
          event_data[:source_id] = source.id
          # The attacker may die in the same fight and leave the world before
          # the message is written, so its name travels in the event (#249).
          event_data[:source_name] = source.name
        end

        emit_event(:combat_damage, event_data)
        @logger.debug("[CombatSystem] Applied #{damage} damage to #{target.id}, health now #{health.current_health}")
      end

      # Check if an entity is dead and handle death
      # @param entity [Entity] The entity to check
      # @param killer [Entity, nil] The entity that killed this one (optional)
      # @return [Boolean] True if entity is dead, false otherwise
      def check_death(entity, killer = nil)
        health = entity.get_component(:health)
        return false unless health

        return false unless health.current_health <= 0

        # Get entity info before removing it
        entity_name = entity.name
        was_player = entity.has_tag?(:player)

        event_data = {
          entity_id: entity.id,
          entity_name: entity_name,
          was_player: was_player
        }
        event_data[:killer_id] = killer.id if killer

        emit_xp_for_kill(entity, killer)
        emit_event(:combat_death, event_data)
        # After the death, so the log reads "You slay the orc!" before the drop (#254)
        drop_loot(entity, killer) unless was_player
        if was_player
          # The player stays in the world; the game ends instead (#159).
          @world.player_died(cause: :combat, killer: killer)
        else
          remove_from_map(entity)
        end
        @logger.info("[CombatSystem] Entity #{entity.id} has died")

        true
      end

      # Take a dead monster off the world and the level, and redraw the grid.
      # The player never stands on a monster's cell (#229), so no later move
      # would overwrite its tile.
      def remove_from_map(entity)
        @world.remove_entity(entity.id)
        level = @world.current_level
        return unless level

        level.remove_entity(entity)
        level.update_grid_with_entities
      end

      # Loot from a monster the player killed. Emitted only when there is some.
      def drop_loot(entity, killer)
        return unless killer&.has_tag?(:player)

        loot_system = @world.systems.find { |s, _| s.is_a?(Vanilla::Systems::LootSystem) }&.first
        return unless loot_system

        loot = loot_system.generate_loot(depth: @world.current_level&.difficulty || 1)
        # A cutpurse gives back what it stole (#189)
        loot[:gold] += entity.get_component(:fleeing)&.stolen_gold.to_i
        return if loot[:gold].zero? && loot[:items].empty?

        position = entity.get_component(:position)
        emit_event(:loot_dropped, {
                     loot: loot,
                     position: position ? { row: position.row, column: position.column } : nil,
                     monster_id: entity.id,
                     monster_name: entity.name, # the monster is gone by the time the message is written (#236)
                     killer_id: killer.id
                   })
      end

      # A monster trait acts on a hit that did not kill (#189). A cutpurse
      # that steals breaks off the fight.
      def apply_trait(attacker, target)
        trait_system = @world.systems.find { |s, _| s.is_a?(Vanilla::Systems::MonsterTraitSystem) }&.first
        return unless trait_system&.monster_hit(attacker, target)

        @active_combat[:broken_off] = true if @active_combat
      end

      # A kill worth XP tells ProgressionSystem who earned it (#182). The
      # victim is removed from the world straight after, so the value travels
      # in the event.
      # @param victim [Entity] the entity that died
      # @param killer [Entity, nil] the entity that killed it
      def emit_xp_for_kill(victim, killer)
        xp = victim.get_component(:experience)&.xp_value.to_i
        return unless killer && xp.positive?

        emit_event(:experience_gained, { killer_id: killer.id, victim_id: victim.id, xp: xp })
      end

      # Process a full attack from attacker to target
      # @param attacker [Entity] The attacking entity
      # @param target [Entity] The target entity
      # @return [Boolean] True if attack hit, false if missed
      def process_attack(attacker, target)
        attacker_combat = attacker.get_component(:combat)
        target_combat = target.get_component(:combat)
        return false unless attacker_combat && target_combat

        # Emit attack event
        emit_event(:combat_attack, {
                     attacker_id: attacker.id,
                     target_id: target.id
                   })

        # Check if attack hits based on accuracy
        hit = rand < attacker_combat.accuracy

        if hit
          damage = calculate_damage(attacker, target)
          apply_damage(target, damage, attacker)
          check_death(target, attacker) || apply_trait(attacker, target)
          @logger.info("[CombatSystem] #{attacker.id} hit #{target.id} for #{damage} damage")
        else
          # Emit miss event
          emit_event(:combat_miss, {
                       attacker_id: attacker.id,
                       target_id: target.id
                     })
          @logger.info("[CombatSystem] #{attacker.id} missed #{target.id}")
        end

        hit
      end

      # Process turn-based combat between player and monster
      # Player attacks first, then monster counter-attacks
      # Continues until one dies
      # @param player [Entity] The player entity
      # @param monster [Entity] The monster entity
      def process_turn_based_combat(player, monster)
        return if @active_combat # Already in combat

        @active_combat = { player: player, monster: monster, turn: :player }
        @logger.info("[CombatSystem] Starting turn-based combat: player #{player.id} vs monster #{monster.id}")

        # Combat loop - continue until one dies
        while @active_combat && combat_active?
          if @active_combat[:turn] == :player
            player_turn
          else
            monster_turn
          end

          # Switch turns (only if combat is still active)
          break unless combat_active?
          @active_combat[:turn] = @active_combat[:turn] == :player ? :monster : :player
        end

        # Clear combat state
        @active_combat = nil
        @logger.info("[CombatSystem] Turn-based combat ended")
      end

      # Player's turn in combat
      def player_turn
        return unless @active_combat

        player = @active_combat[:player]
        monster = @active_combat[:monster]
        @logger.debug("[CombatSystem] Player turn: #{player.id} attacks #{monster.id}")
        process_attack(player, monster)
      end

      # Monster's turn in combat
      def monster_turn
        return unless @active_combat

        player = @active_combat[:player]
        monster = @active_combat[:monster]
        @logger.debug("[CombatSystem] Monster turn: #{monster.id} attacks #{player.id}")
        process_attack(monster, player)
      end

      # Check if combat is still active (both entities alive)
      # @return [Boolean] True if both entities are alive, false otherwise
      def combat_active?
        return false unless @active_combat
        return false if @active_combat[:broken_off]

        player = @active_combat[:player]
        monster = @active_combat[:monster]

        player_health = player.get_component(:health)
        monster_health = monster.get_component(:health)

        return false unless player_health && monster_health

        player_health.current_health > 0 && monster_health.current_health > 0
      end
    end
  end
end

