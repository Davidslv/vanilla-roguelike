# Proposal 014: Readable messages, menus and inventory

> [!NOTE]
> Drafted 2026-12-31 after a play session: the gold total was nowhere on screen, and the Fight/Run menu was hard to tell apart from the messages.

## Overview

Make the screen under the map easy to read and easy to drive from the keyboard, for every player, including players who are colour-blind, use a screen magnifier or a screen reader.

Four parts:

1. **A status line that answers "how am I doing?"**: HP, gold, depth, level, hunger.
2. **A message log that reads top to bottom**: oldest first, newest last, this turn's messages marked, repeats collapsed, a full history screen.
3. **Menus as their own thing**: one menu open at a time, in its own box, with a title, a key prompt, and the same keys everywhere.
4. **An inventory you can reach and read in one key**: letters a–t for all 20 slots, stacks shown, item details on the action screen.

## Motivation

The game is the companion code to a book about building a roguelike. The screen is the first thing a reader sees. Right now a player can't see their gold, and a menu looks like two more messages.

Accessibility matters here because a terminal game has a small set of tools: text, a few colours and the keyboard. Each one has to carry meaning on its own.

## Current state (verified against the code)

Screens below come from the headless harness on seed `192443229114273934045147824572330136675`, keys `jkjkjkllllljkljkjk`, with the message panel rendered directly.

**Bump into a monster**

```
+-------------------------------------------------------+
| Messages (Turn 14):                                   |
| - You bump into a Orc!                                |
| - You moved                                           |
| Options:                                              |
| [1] Attack Orc                                        |
| [2] Run Away                                          |
+-------------------------------------------------------+
```

**After the kill**

```
| - You slay the Orc!                                   |
| - Loot dropped! Pick up?                              |
| Options:                                              |
| [1] Pick up loot                                      |
| [2] Leave loot                                        |
```

**Inventory with 8 stacks (`m`, then `i`)**

```
| [Inventory]                                           |
| - A monster appears!                                  |
| - A monster appears!                                  |
| Options:                                              |
| [1] Short Sword                                       |
| [2] Leather Armor                                     |
| [3] Healing Potion (x4)                               |
| ...                                                   |
| [8] Dagger                                            |
| [i] Inventory (8 items)                               |
| [m] Close Menu                                        |
```

What the code does today:

| Area | Behaviour | Where |
|---|---|---|
| Status | HP, XP level, depth (labelled `Level:`) and hunger. No gold. Rows, columns and maze algorithm take a whole line. | `Renderers::TerminalRenderer#draw_grid` |
| Message order | Newest first (`MessageLog#add_message` uses `unshift`). The latest event sits furthest from the menu. | `messages/message_log.rb` |
| Message room | The panel shows 2–4 lines. History keeps 20 messages. `MessagePanel#scroll_up` and `#scroll_down` exist, but no key calls them, so older messages can't be read. | `messages/message_panel.rb`, `message_manager.rb` |
| Repeats | Identical messages each take a line ("A monster appears!" twice). | `message_panel.rb` |
| Colour | None. `IMPORTANCE_COLORS`, `CATEGORY_COLORS`, `render_message_object` and `format_message_object` are never called. All output is plain `puts`. | `message_panel.rb` |
| Menus | A menu is the `options` array of whatever messages are in the log (`MessageLog#options` is `flat_map(&:options)`). Open menu state is spread over that array, `MessageManager#selection_mode`, `@last_collision_data` and `@last_loot_data`. A stale message can keep options alive (#208). | `message_log.rb`, `systems/message_system.rb` |
| Menu keys | `1`/`2` mean Attack/Run, Pick up/Leave, item 1/item 2, and Equip/Drop, depending on which message is in the log. Close is `m`. The locale string `menu_quit_prompt` says `q` exits menu mode, but `q` quits the game. Esc does nothing in most menus. Arrow keys and Enter don't select. | `input_system.rb`, `message_system.rb#handle_input`, `config/locales/en.yml` |
| Menu look | The options sit in the message box under an `Options:` line, styled like messages. No question, no prompt. `[m] Close Menu` is hidden in combat and loot menus, with nothing saying why. | `message_panel.rb#render` |
| Loot | "Loot dropped! Pick up?" doesn't say what dropped. The pickup message names the gold but not the new total. | `message_system.rb#handle_loot_dropped`, `en.yml` |
| Inventory access | `m` then `i`, then a number, then an action number. The list repeats `[i] Inventory (8 items)` inside the inventory. | `message_system.rb` |
| Inventory keys | Numbers `1`–`9`. Slots 10–20 can't be chosen (`max_size: 20`). | `messages/inventory_menu.rb` |
| Stacking | `InventoryComponent#find_stackable_item` matches on `item_type` only, so a Strength Potion joins a Healing Potion stack and is lost. `add` checks `full?` before trying to stack, so a full bag refuses an apple it could stack. | `components/inventory_component.rb` |
| Grammar | "a Orc", "You moved" with no full stop, two death lines for one kill ("You slay the Orc!" and "The monster is no more."). | `en.yml`, `message_system.rb` |
| Redraw | `system("clear")` and a full reprint each frame. A screen reader re-reads the whole screen or nothing useful. | `TerminalRenderer#clear` |

## Design summary

### Part 1: status line

```
HP 99/100  Gold 10  Depth 1  Lv 1 (XP 3/10)  Not hungry          Turn 15
```

- Gold comes from the player's `CurrencyComponent`.
- "Depth" replaces "Level:" so it can't be confused with the character level.
- Each value has a word label, so it reads the same without colour.
- HP turns yellow at 50% and red at 25%, and gains a text cue at the same thresholds: `HP 20/100 (low)`.
- Rows, columns and algorithm move behind `--dev-mode`. The seed moves to the top line, next to the title.

### Part 2: message log

```
Messages
  You picked up 10 gold (10 total).
  You slay the orc!
> You bump into an orc.
> The orc hits you for 1.
```

- **Oldest at the top, newest at the bottom**, next to the menu and the prompt. Brogue puts the newest line nearest the map instead. Here the menu and prompt sit under the log, so newest-last keeps the latest event next to the question being asked.
- **This turn's messages start with `>`**. Older ones start with two spaces. Crawl (`show_newturn_mark`) and Cogmind mark a new turn with `_`. `>` is easier to spot and isn't a map glyph here (stairs are `%`). Brogue dims older lines; we may dim too, but the marker carries the meaning.
- **Repeats collapse**: "A monster appears! (x2)", the format Brogue uses. Crawl does the same by default (`msg_condense_repeats`).
- **Importance has a text cue as well as a colour**: `!` danger, `+` good news. Colour is red and green, and never the only signal.
- **Message history screen on `Ctrl-P`** (the NetHack and Angband key), with `p` as an easy alias: the full log, newest at the bottom, scrolled with `j`/`k` or the arrow keys, closed with Esc. History grows from 20 to 100 messages.
- **One message per event.** A kill says "You slay the orc!" once.
- **Text fixes**: "an orc" (article chosen by the locale), full stops, lower-case monster names in sentences.

### Part 3: menus

A menu becomes a value of its own, separate from messages:

```ruby
Menu = Struct.new(:title, :prompt, :options, :cancel) # cancel: callback or nil
```

`MessageSystem` holds at most one open menu (`@open_menu`). The log only holds messages. Opening a menu replaces the old one, so no stale options can survive (#208).

Rendering puts the menu in its own box under the log:

```
+-- Fight or run? ------------------------------+
|  1  Attack the orc                            |
|  2  Run away                                  |
|                                               |
|  Press 1-2. You can't close this menu.        |
+-----------------------------------------------+
```

Rules for every menu:

| Key | Does |
|---|---|
| `1`–`9` or `a`–`t` | The option with that key |
| `j`/`k`, Up/Down | Move the highlight |
| Enter | Choose the highlighted option |
| Esc | Cancel, if the menu allows it. Otherwise the prompt line says why not |
| `q` | Quit the game, as now (#146) |

- The highlighted option is marked with `>` as well as reverse video, so it shows without colour.
- The title asks the question. The prompt names the keys.
- Menus that must be answered (combat, loot) say so on the prompt line, in place of a missing `[m] Close Menu`.
- Loot menus say what dropped: "The orc dropped 10 gold and a dagger. Pick up?"

### Part 4: inventory

- **`i` opens the inventory from the map.** `m` stays as the general menu.
- **Letters `a`–`t`** cover all 20 slots, as NetHack and Angband do. Numbers stay free for actions, so `1`/`2` never mean two things on one screen.
- The title shows the count: `Inventory (8/20)`.
- Each line shows the stack and the equipped state in words: `c  Healing Potion x3`, `a  Short Sword (wielded)`.
- Choosing an item opens its action menu, with one line of detail: `Short Sword: damage +2. Not equipped.`
- Stacking matches on the item's name, so different potions stay separate. `add` tries to stack before checking `full?`.

### Part 5: screen readers (later, behind a flag)

Console screen readers read either the whole screen or whatever is under the cursor, so where the cursor ends up decides what gets spoken. We have no source on how a full `clear` and reprint each turn behaves; it is likely poor. Crawl's options guide has a "Recommended Options for Blind Players" section: no view delays, messages in a fixed place, condensing off. A `--screen-reader` flag could skip `clear`, skip the map, and print only new messages, the status line and the open menu, as plain text, with repeat collapsing off. This needs testing with a real screen reader user before it ships. This proposal leaves it as future work but keeps it possible: every part above produces plain text first, with colour added on top.

## Colour rules

- Colour never carries meaning alone (WCAG 1.4.1, and the Game Accessibility Guidelines' basic item on fixed colour). Every coloured thing has a text cue. WCAG is written for the web; we use it as a guide here.
- `NO_COLOR` set and not empty turns colour off (no-color.org). So does `--no-color`.
- Bright foreground colours on the terminal's own background, no background fills except the menu highlight.
- Red and green are never the only difference between two states.

## Phasing

Each phase ships on its own, test-first, with the tapes re-recorded where text changes.

| Phase | Work | Size |
|---|---|---|
| 1 | Status line with gold and "Depth". Dev info behind `--dev-mode`. Loot menu names what dropped. Pickup message gives the gold total. | S |
| 2 | Text fixes: "an orc", one kill message, full stops. Stacking by name, stack before `full?`. | S |
| 3 | Message order oldest-first, `>` marker for this turn, repeat collapsing. | S |
| 4 | `Menu` value, one open menu, own box, title and prompt, Esc to cancel. Closes #208. | M |
| 5 | Arrow keys, `j`/`k` and Enter in menus. | S |
| 6 | Inventory on `i`, letters `a`–`t`, counts and details. | M |
| 7 | History screen on `Ctrl-P` / `p`, history of 100. | S |
| 8 | Colour with text cues, `NO_COLOR`, `--no-color`. | S |

Phases 1–3 need no new structure and fix what the play session hit. Phase 4 is the core change and unblocks 5 and 6.

## Behaviour preservation

- Turn rules don't change. Menus, history and the inventory stay free actions.
- Specs that read the panel text (headless harness, `MessagePanel` specs) change with each phase. Each PR says which.
- Tapes record events, not screen text, so only phases that add or change events need a re-record.

## Known limitations

- Terminal colours depend on the user's theme. The text cues are what we can promise.
- Letters `a`–`t` give 20 slots. A bigger bag would need a second page.
- Phase 4 touches the biggest file in the game (`message_system.rb`, 733 lines). It should move the menu code out into its own class while it's there.

## Future work

- `--screen-reader` mode (Part 5).
- Message filtering by category in the history screen.
- Remappable keys, read from a config file.

## References

Game conventions:

- Dungeon Crawl Stone Soup options guide (`show_newturn_mark`, `msg_condense_repeats`, `menu_arrow_control`, blind-player options): https://raw.githubusercontent.com/crawl/crawl/master/crawl-ref/docs/options_guide.txt
- NetHack Guidebook (`^P`, `msg_window`, menu keys): https://nethack.org/v367/Guidebook.html
- NetHack `MSGTYPE`: https://nethackwiki.com/wiki/MSGTYPE
- Brogue CE message code (`(x%d)` folding, dimming older lines): https://github.com/tmewett/BrogueCE/blob/master/src/brogue/IO.c
- Angband commands (`^P`, letter inventory): https://angband.readthedocs.io/en/latest/command.html
- r/roguelikedev FAQ Friday #30, message logs (Cogmind turn marker): https://www.reddit.com/r/roguelikedev/comments/4236j9/faq_friday_30_message_logs/
- RogueBasin, user interface features: https://www.roguebasin.com/index.php/User_interface_features

Accessibility:

- Game Accessibility Guidelines, full list: https://gameaccessibilityguidelines.com/full-list/
  - No essential information by colour alone: https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/
  - Simple clear text formatting: https://gameaccessibilityguidelines.com/use-simple-clear-text-formatting/
  - Progress through text at your own pace: https://gameaccessibilityguidelines.com/allow-players-to-progress-through-text-prompts-at-their-own-pace/
  - Replay narrative and instructions (message history): https://gameaccessibilityguidelines.com/allow-all-narrative-and-instructions-to-be-replayed/
  - Screen reader support including menus: https://gameaccessibilityguidelines.com/ensure-screenreader-support-including-menus-installers/
- WCAG 2.2, 1.4.1 Use of Color: https://www.w3.org/WAI/WCAG22/Understanding/use-of-color.html
- WCAG 2.2, 1.4.3 Contrast (Minimum): https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html
- NO_COLOR: https://no-color.org/
- A blind player on Crawl in a console with espeak: https://lists.gnome.org/archives/orca-list/2021-January/msg00138.html
- Console screen readers and cursor position: https://discourse.cataclysmdda.org/t/accessible-gaming/15317
