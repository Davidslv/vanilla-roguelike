# Proposal 013: Rogue Essentials

> [!NOTE]
> Drafted 2026-08-15 as issue #135. Committed on 2026-12-30 with two updates: hunger (Proposal 004) and headless certification (Proposal 012) have both shipped since. Delivery is tracked in Epic #175.

## Overview

Bring three pillars of the original Rogue (1980) into Vanilla, deliberately excluding everything NetHack layered on top:

1. **The character** — experience points, level-ups, and slow natural regeneration. One class, no character creation, exactly as Rogue had it.
2. **Weapons and armor** — a small tiered set that the player can find, equip, and actually feel in combat.
3. **Monster variety** — six monsters, each with a letter glyph and one signature trait, replacing today's four stat-scaled clones.

Explicitly out of scope: the identification game, potion/scroll/wand/ring variety, and anything NetHack-specific (classes, gods, pets, shops, branches).

## Motivation

Today the player is a fixed stat block (100 HP, attack 10, defense 2 — `entity_factory.rb:18-19`) that never grows, and every monster is the same `M` with bigger numbers (`monster_system.rb:104-122`). A run has no arc: nothing accumulates, nothing is found, and every fight plays out identically. Rogue's answer — on a 1980 budget — was progression, equipment, and monsters whose one signature ability attacked a *resource* (gold, armor, strength) rather than just HP.

## Current state (verified against the code)

The striking finding: most of the machinery is already built and dormant. This proposal is largely about **connecting existing components**, not adding architecture.

| Piece | State | Where |
|---|---|---|
| `EquippableComponent` (slots, `stat_modifiers`) | Built, **never spawned in game** | `components/equippable_component.rb` |
| `EquipmentSystem` (equip/unequip, slot exclusivity, events) | Built, **combat ignores it** | `systems/equipment_system.rb` |
| `EffectComponent` (timed effects, `get_stat_modifier`) | Built, only `:heal`/`:buff` consumed | `components/effect_component.rb` |
| `DurabilityComponent` | Built, unused | `components/durability_component.rb` |
| `CurrencyComponent` (player gold) | Built, only fed by loot | `components/currency_component.rb` |
| `LootSystem` | Drops gold (90%) and apples (30%) only | `systems/loot_system.rb:15-30` |
| Monster spawning | 4 types (goblin/orc/troll/ogre), weighted, same glyph, no behavioural difference | `systems/monster_system.rb:97-134` |
| Combat math | `attack_power - defense` (min 1), accuracy roll | `systems/combat_system.rb:22-24,110` |
| Experience / leveling | **Does not exist** | — |
| Rendering | Tile-based: spawn stamps `cell.tile = TileType::MONSTER` | `monster_system.rb:125`, `systems/render_system.rb` |

## Design summary

### Part 1 — The character

- New `ExperienceComponent` (level, current_xp) — pure data, registered, serializable.
- `CombatSystem#check_death` emits `:experience_gained` with the victim's XP value; a new `ProgressionSystem` subscribes and applies it.
- Rogue's doubling thresholds: level *n* requires `10 * 2^(n-1)` cumulative XP.
- Level-up: +10 max HP (and heal by the same amount), +1 attack per level, +1 defense every second level.
- Regeneration: 1 HP every 8 turns, suppressed if the player took damage in the interval, and suppressed while Starving. Hunger (Proposal 004) has shipped, so resting costs food.
- No Strength stat: `attack_power` already plays that role.

### Part 2 — Weapons & armor

**The one missing wire:** `EquipmentSystem` already toggles `equipped` with slot exclusivity, and `EquippableComponent` already carries `stat_modifiers` — but `CombatSystem` reads only base stats.

**Decision: effective stats computed at attack time, not written on equip.** `effective_attack/defense(entity)` = base + sum of equipped `stat_modifiers`. Stateless, survives serialization for free, cannot desync. (Rejected: mutating `CombatComponent` on equip/unequip — two sources of truth.)

| Item | Slot | Modifier | Found from level |
|---|---|---|---|
| Dagger | `:right_hand` | +2 attack | 1 |
| Mace | `:right_hand` | +3 attack | 1 |
| Long Sword | `:right_hand` | +5 attack | 3 |
| Two-Handed Sword | `:both_hands` | +7 attack | 5 |
| Leather Armor | `:body` | +2 defense | 1 |
| Chain Mail | `:body` | +4 defense | 3 |

Spawn path: extend `LootSystem` with a ~10% equipment drop, weighted toward weaker tiers and gated by depth. Pickup, inventory display, and the equip toggle already exist.

### Part 3 — Six monsters

Data-driven `MONSTER_TABLE` (glyph, color, stats, XP value, spawn weight by depth, one trait). Each of the six deliberately activates a seam that already exists:

| Glyph | Name | Signature trait | Seam it activates |
|---|---|---|---|
| `B` | Bat | Erratic: 50% chance to step randomly instead of pursuing | `MonsterAISystem` branch |
| `Z` | Zombie | Slow: acts every other turn; high HP | `MonsterAISystem` cadence |
| `R` | Rattlesnake | Poison on hit: 1 damage/turn for 4 turns | `EffectComponent` (dormant) |
| `C` | Cutpurse | Steals gold on hit, then flees (up the Dijkstra gradient) | `CurrencyComponent` |
| `S` | Acid Slime | Corrodes on hit: equipped armor loses 1 defense | `DurabilityComponent` |
| `T` | Troll | Regenerates 1 HP per turn | `HealthComponent` |

Traits are Rogue-*inspired*, but the names are Vanilla's own — no 1:1 borrowing from Rogue's bestiary.

- New `TraitComponent` — pure data (passes the `ECS/ComponentBehavior` cop). Movement traits consumed by `MonsterAISystem`; on-hit traits applied by a new `MonsterTraitSystem` subscribing to combat events.
- **Rendering decision:** per-monster letters need an entity overlay pass (renderer draws grid, then entities with `position` + `render` on top — `RenderComponent` already carries per-entity `character:`/`color:`). Rejected: stamping glyphs into `cell.tile`, which spreads the tile hack into every collision comparison. This is the riskiest piece; spike it first.
- Goblin, orc, ogre retired (stat-clones with no teaching value); the troll name survives with a real trait.

## Interaction with Proposal 012

- The **fuzzer** exercises trait code paths (poison during menu mode, a Cutpurse fleeing, corrode with nothing equipped) far better than hand play.
- The **certifier bot** proves dungeons stay completable — a fleeing Cutpurse or an every-other-turn Zombie must never deadlock a corridor the stairs are behind.
- The **determinism tripwire** guards the new randomness. Inherited rule: all new rolls use `Kernel#rand` after the global `srand`, or the seeded `@rng` pattern `MonsterSystem` already uses. No `Random.new`.

Proposal 012 has shipped (PRs #136 to #140), so each phase below ships with bot coverage from day one.

## Phasing

Each phase is independently shippable:

1. **Equipment reaches combat** — effective-stat helpers, `EQUIPMENT` table, loot drops. Smallest diff, immediately felt in play.
2. **Character progression** — `ExperienceComponent`, `ProgressionSystem`, XP events, regen.
3. **Monster table and traits** — `TraitComponent`, `MonsterTraitSystem`, AI branches, entity overlay rendering.

## Behaviour preservation

- A player who never picks anything up fights exactly as today: effective stats collapse to base stats when nothing is equipped.
- Apples, gold drops, and the Fight/Run menu are untouched.
- Monster count per level and spawn placement rules are unchanged; only the type table behind them is replaced.

## Known limitations

- Corrosion is permanent (no repair mechanic).
- `attack_power` doubles as Strength; revisit if attribute-based mechanics ever arrive.

## Future work

- Enchantment levels and cursed equipment (`remove_effects_by_source` is already shaped for unequip-removes-buff).
- Locked doors + keys (`KeyComponent` is built and waiting), a natural pairing with the certifier. Filed as #198.

