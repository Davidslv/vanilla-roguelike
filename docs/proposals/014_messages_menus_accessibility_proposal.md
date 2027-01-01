# Readable, Navigable, Accessible Interface - Proposal 014

## Status

**Implemented** 2027-01-01 in Epic #246 (PRs #247 to #270). Accepted 2026-12-31 (#234). Still open: a screen reader user's playtest of screen reader mode and speech (#268). Drafted 2026-12-31 after a play session where the gold total was nowhere on screen and the Fight/Run menu was hard to tell apart from the messages. Rewritten the same day against current accessibility standards (Xbox Accessibility Guidelines 2023, W3C COGA 2021, AbleGamers APX) and what 2026 terminals can do.

**Created:** 2026-12-31
**Project:** vanilla-roguelike
**Author:** David Silva
**Feature request:** https://github.com/Davidslv/vanilla-roguelike/issues/234
**Epic:** https://github.com/Davidslv/vanilla-roguelike/issues/246
**Sub-issues:**
- https://github.com/Davidslv/vanilla-roguelike/issues/235: Status line
- https://github.com/Davidslv/vanilla-roguelike/issues/236: Message wording
- https://github.com/Davidslv/vanilla-roguelike/issues/231: Potions stack into one
- https://github.com/Davidslv/vanilla-roguelike/issues/237: Flicker-free redraw
- https://github.com/Davidslv/vanilla-roguelike/issues/238: Message log order, marker, collapse, hint line
- https://github.com/Davidslv/vanilla-roguelike/issues/239: UI model and menu stack (closes #208)
- https://github.com/Davidslv/vanilla-roguelike/issues/240: Inventory, history and help screens
- https://github.com/Davidslv/vanilla-roguelike/issues/241: Kitty keyboard protocol and mouse
- https://github.com/Davidslv/vanilla-roguelike/issues/242: Themes, NO_COLOR, contrast
- https://github.com/Davidslv/vanilla-roguelike/issues/243: Settings, presets, pause on danger
- https://github.com/Davidslv/vanilla-roguelike/issues/244: Screen reader mode, status summary
- https://github.com/Davidslv/vanilla-roguelike/issues/245: Speech and earcons
**Related:** #233 (PR evidence and `scripts/record_session.rb`), #208 (stale combat menu), #231 (potions stack into one), #194 (look at a cell)

## Summary

Rebuild everything the player reads or presses outside the map: status line, message log, menus, inventory, history and help. The aim is that any player can read the screen, learn the keys and finish a run, including colour-blind players, players with low vision or dyslexia, players who find dense screens tiring, and blind players using a screen reader or speech.

The core idea is **one interface model, several presentations**:

- Systems describe what the player needs to know as data: the status, new messages, and the open menu with its focus.
- A **visual renderer** draws that model as today's map screen, fixed.
- A **linear renderer** prints the same model as plain, labelled lines for screen readers.
- An optional **speech sink** reads it aloud through the operating system's voice.

Presets offered on first launch switch between them.

## Problem Statement

The screen on seed `192443229114273934045147824572330136675`, keys `jkjkjkllllljkljkjk`, when the player bumps an orc (frame from the #229 recording):

```
Vanilla Roguelike | Seed: 192443229114273934045147824572330136675
Rows: 8 | Columns: 14 | Algorithm: RecursiveBacktracker
HP: 100/100 (100%) | Lv 1  XP 0/10 | Level: 1


+---+---+---+---+---+---+---+---+---+---+---+---+---+---+
|                         @   M                         |
+   +   +---+---+   +   +   +---+   +   +   +   +   +   +
   ... 15 more map rows ...
+-------------------------------------------------------+
| Messages (Turn 14):                                   |
| - You bump into a Orc!                                |
| - You moved                                           |
| Options:                                              |
| [1] Attack Orc                                        |
| [2] Run Away                                          |
+-------------------------------------------------------+
```

The panels below were rendered from the headless harness by calling `MessageSystem#render`.

After the kill and the pickup there is no gold total anywhere, and one death gets two lines:

```
| - You picked up: 10 gold                              |
| - The monster is no more.                             |
| - You slay the Orc!                                   |
```

The inventory (`m`, then `i`) shows old messages taking space, the menu repeating itself, and the Strength Potion gone (#231):

```
| [Inventory]                                           |
| - A monster appears!                                  |
| - A monster appears!                                  |
| Options:                                              |
| [1] Short Sword                                       |
| [3] Healing Potion (x4)                               |
| ...                                                   |
| [i] Inventory (8 items)                               |
| [m] Close Menu                                        |
```

What the code does, and which guideline each problem breaks:

| Problem | Where | Breaks |
|---|---|---|
| No gold on screen. Depth is labelled `Level:` next to `Lv 1`. A whole line goes to rows, columns and algorithm. | `TerminalRenderer#draw_grid` | COGA 4.7.5 do not rely on memory; COGA 4.6.3 avoid too much content |
| "You moved" is logged on every step and pushes real events out of a 2–4 line panel. | `MessageSystem#handle_event` (`:entity_moved`) | COGA 4.6.3 avoid too much content |
| The newest message is at the top. 20 are kept, and no key shows older ones (`MessagePanel#scroll_up` is never called). | `message_log.rb`, `message_panel.rb` | GAG "replay narrative and instructions"; APX Total Recall |
| A menu is the `options` of whatever messages are in the log. `1` means Attack, Pick up, item 1 or Equip, depending on the log. Stale options survive (#208). | `MessageLog#options`, `message_system.rb` | XAG 112 consistent navigation; XAG 114 UI context |
| Menus look like messages: an `Options:` line, with no question and no key prompt. `[m] Close Menu` is hidden in combat and loot without saying why. Esc does nothing in most menus. The locale says `q` closes menus, but `q` quits. | `message_panel.rb#render`, `en.yml` | XAG 112 "back always works"; XAG 114; COGA 4.5.2 let users go back |
| The inventory needs 3 key presses to reach. Only 1–9 can be chosen, from 20 slots. | `inventory_menu.rb` | XAG 112 large lists need a second way to find things |
| No colour at all. The colour tables in `MessagePanel` are dead code. | `message_panel.rb` | XAG 103 additional cues (once colour exists) |
| "a Orc", "You moved" with no full stop, two lines per kill, "Loot dropped! Pick up?" without saying what dropped. | `en.yml`, `message_system.rb` | COGA 4.4.1 clear words; COGA 4.8.3 state the results of actions |
| `system("clear")` and a full reprint each turn. The screen flickers, and a screen reader re-reads or loses its place. | `TerminalRenderer#clear` | XAG 106 screen narration; XAG 117 visual distractions |
| No in-game list of keys. | | XAG 114 UI context |

## Why this codebase makes it possible

| Ingredient | Where | Why it matters |
|---|---|---|
| Every state change is an event | `events/types.rb`, `EventManager` | A linear renderer and a speech sink can listen to the same events the log already gets. No game system changes. |
| Message text is in i18n | `config/locales/en.yml` | Wording rules can be checked by a spec over one file. |
| Headless harness | `spec/support/headless_game.rb` | Every screen in this proposal can be rendered in a spec and compared to a checked-in snapshot. |
| Seeded, replayable runs | `--seed`, `scripts/record_session.rb` (#233) | Before and after GIFs for each phase come from the same seed and keys. |
| Rendering already sits in one place | `RenderSystem`, `TerminalRenderer`, `MessagePanel` | Splitting into a model and renderers touches three files, not the game. |
| The player's terminal | kitty, plus macOS `say` | Supports synchronized output, the kitty keyboard protocol, mouse reporting and truecolor. A system voice is built in. |

## Proposed Solution

### Principles

A screen is done when it follows these. Each comes from a current standard.

1. **One fact, one place.** Gold, depth and HP live on the status line and are never worked out from old messages (COGA 4.7.5).
2. **Never colour alone.** Every coloured thing also has a word or symbol: `(low)`, `(equipped)`, `!` (XAG 103, APX "Distinguish this from that", WCAG 1.4.1).
3. **Every screen says where you are, what it asks and which keys answer** (XAG 114, COGA 4.4.9).
4. **Back always works, and the same keys do the same thing everywhere** (XAG 112, COGA 4.5.2).
5. **State the result of every action** in a short sentence: "Equipped the short sword." (COGA 4.8.3, XAG 106).
6. **Log events, not motion.** Fewer, better messages (COGA 4.6.1 limit interruptions, 4.6.3 avoid too much content).
7. **Plain language.** Sentence case, the result first, about 15 words on average and never more than 25 (XAG 101, COGA 4.4).
8. **Plain text first.** Every presentation reads correctly with colour off. Colour, speech and the mouse are added on top.

### Part 1: the interface model

Systems stop printing. They update a small model that every presentation reads:

```ruby
module Vanilla
  module UI
    Status  = Data.define(:hp, :max_hp, :gold, :depth, :level, :xp, :xp_next, :hunger, :turn)
    Line    = Data.define(:text, :tag, :turn, :count)      # tag: :combat, :item, :danger, :good ...
    Option  = Data.define(:key, :label, :detail, :action)
    Menu    = Data.define(:title, :options, :focus, :keys, :cancel) # keys: :numbers or :letters
    Screen  = Data.define(:status, :lines, :menu, :view)  # view: :map, :inventory, :history, :help
  end
end
```

- **`MenuStack`** holds the open menus. Item actions sit above the inventory, and Back pops one level. Opening a new menu replaces its level, so stale options can't survive (fixes #208).
- **UI state only.** Like `MessageLog` today, this is never saved and never read by game systems. The AGENTS.md rule on state in systems is about game state.
- **New events:** `menu_opened`, `menu_focus_moved`, `menu_option_chosen` and `menu_closed`. The log and tapes then show what the player chose, and the speech sink knows when to talk.
- **Size:** `message_system.rb` drops from 733 lines to message handling only. Menu code moves to `lib/vanilla/ui/`.

### Part 2: the visual presentation

Same seed and map, 57 columns wide, which is under the 80 characters XAG 101 suggests.

**Exploring**

```
Vanilla   Depth 1   Turn 14
HP 100/100   Gold 0   Lv 1 (XP 0/10)   Not hungry
Seed 192443229114273934045147824572330136675

+---+---+---+---+---+---+---+---+---+---+---+---+---+---+
|                         @   M                         |
   ... map ...
+---+---+---+---+---+---+---+---+---+---+---+---+---+---+

  An orc appears!
> You see stairs down.

move hjkl/arrows   i items   p messages   t status   ? help
```

- **Status line:** one label word per value. HP adds `(low)` at 50% or below and `(critical)` at 25% or below. The seed has its own line, whole, so 39 digits never wrap; a shortened seed can't replay a game. Shipped in #247.
- **Messages:** the last 5, oldest at the top so the newest sits next to the prompt. This turn's lines start with `>`.
- **Hint line:** always the bottom line, and it lists only the keys that work on this screen (XAG 114).

**Bump into a monster**

```
  An orc appears!
> You bump into an orc.

+-- Fight the orc? -------------------------------------+
| > 1  Attack                                           |
|   2  Run away                                         |
+-------------------------------------------------------+
1-2 or up/down + enter   (you must choose)
```

- **Focus:** the focused option shows `>` and reverse video. Up and Down move the focus and wrap from last to first (XAG 112).
- **No Esc:** the hint line says so, instead of quietly hiding a close option.

**The kill, with loot**

```
> You hit the orc for 5. You slay the orc!
> You pick up 10 gold. You have 10 gold.

+-- The orc dropped a dagger ---------------------------+
| > 1  Pick it up                                       |
|   2  Leave it                                         |
+-------------------------------------------------------+
1-2 or up/down + enter   esc leave it
```

- Gold goes straight into the purse, so there is no menu for it.
- The loot menu opens only when items drop, and its title names them (COGA 4.8.3).

**Inventory (`i`), full screen with sections**

```
Vanilla   Depth 1   Turn 15
HP 99/100   Gold 10   Lv 1 (XP 3/10)   Not hungry
Seed 192443229114273934045147824572330136675

Inventory 8/20      < All | Weapons | Armour | Potions | Scrolls >

 > a  Short Sword            (wielded)
   b  Leather Armor          (worn)
   c  Healing Potion  x3
   d  Strength Potion
   e  Dagger
   f  Helmet
   g  Scroll of Identify
   h  Short Sword

a-t choose   up/down move   left/right section   / search   esc back
```

- **Full screen:** 20 items don't fit under a 17-row map. The status lines stay visible.
- **Letters `a`–`t`** cover all 20 slots. Arrows move the focus. `j` and `k` are item letters here, so only the arrows move it.
- **Sections:** Left and Right switch between them, as in Dawncaster's accessible mode.
- **Search:** `/` filters by name. XAG 112 asks for a second way to find things in large lists, and Caves of Qud added a search bar to its screens in 2024.
- **Equipped items:** `(wielded)` and `(worn)` in words.

**Item actions**

```
Short Sword   (wielded)
Damage +2. One-handed.

 > 1  Unequip
   2  Drop

1-2 or up/down + enter   esc back to inventory
```

- **Numbers for actions, letters for items.** A screen never mixes the two.
- **Confirmation:** after an action, the result shows in the log: "Unequipped the short sword."

**Message history (`p` or `Ctrl-P`)**

```
Messages   turns 1-15, newest at the bottom          / search

  Turn 3   An orc appears! (x2)
  Turn 11  You bump into an orc.
  Turn 12  The orc hits you for 1.
  Turn 14  You hit the orc for 5. You slay the orc!
  Turn 14  You pick up 10 gold. You have 10 gold.

up/down scroll   pgup/pgdn page   / search   esc back
```

- **100 messages kept**, each line with its turn number.
- **Search** works the same as in the inventory.

**Status summary (`t`)** prints the whole situation as one message (Dawncaster's turn summary, COGA 4.7.5):

> HP 99 of 100. Gold 10. Depth 1. Not hungry. 1 monster in view: orc, 2 east. Stairs not found yet.

The "in view" part reuses field of view and is the seed of look mode (#194).

**Help (`?`)** is a full-screen list of every key, built from the same key table `InputHandler` reads, so it can't drift.

**Mouse.** On terminals with SGR mouse reporting, clicking a menu option or inventory line chooses it. The keyboard still does everything (XAG 107: support more than one input method).

### Part 3: the linear presentation (screen reader mode)

Started with `--screen-reader`, `VANILLA_SCREEN_READER=1`, or the Vision preset. It follows Claude Code's screen reader mode (2026) and Cataclysm DDA's screen reader notes:

- **No map and no redraw.** Each turn prints only what changed, as plain lines, with no box drawing and no full-screen `clear`.
- **Every line has a label:** `turn 14:`, `combat:`, `item:`, `menu:`, `status:`.
- **Status prints only when a value changes:** `status: HP 99 of 100 (was 100).`
- **Menus print as a numbered list with a prompt naming the range**, read in XAG 106 order: name, role, value, position.

  ```
  menu: Fight the orc? 2 options.
  1 Attack, 1 of 2
  2 Run away, 2 of 2
  Choose 1 or 2. You must choose.
  ```
- **Lists show only the focused item and its details**, so moving the focus speaks one line (Cataclysm DDA).
- **The cursor rests at the start of the newest line**, so screen readers speak from there (Cataclysm DDA).
- **No alternate screen**, so the terminal's own scrollback keeps the whole run readable (Claude Code).
- **Movement still works.** `t` gives the summary, and look mode (#194) describes cells. Nobody has to read the map.

### Part 4: speech (self-voicing)

Terminal screen readers vary, and a blind player may want speech without configuring one. An optional `SpeechSystem` (priority 5.5, after `MessageSystem`) turns the same lines into speech:

- **Voice:** macOS `say`, `espeak-ng`, or `spd-say` (Speech Dispatcher). The first one found is used. `--speak` turns it on.
- **Interrupts:** any key press stops speech at once (XAG 106: let players interrupt).
- **`r` repeats the last line.** Rate is set with `--speech-rate` (XAG 106: repeat, and adjust rate).
- **Priority:** danger lines (`HP low`, `You are starving`) are spoken before others, and repeated status is spoken at most every 10 seconds (XAG 106).
- **Earcons:** a short sound for "menu opened" and a different one for "screen changed", as Dawncaster does. These use the terminal bell first, and sound files only if the player turns them on.

### Part 5: presets and settings

On first launch, one screen offers presets. The Last of Us Part II and God of War Ragnarök do this, and XAG 112 recommends offering accessibility settings before play starts:

```
How do you want to play?  You can change this later with o.

 > 1  Standard      map, colour, hint line
   2  Vision        screen reader mode, speech on
   3  Low vision    high-contrast theme, larger spacing, no dimming
   4  Reading       fewer messages, plain words, pause on danger
   5  Colour-blind  colour-blind-safe theme, symbols on everything
```

- **Settings** live in `~/.config/vanilla/settings.yml`: theme, presentation, speech, message verbosity, menu wrap, mouse, and pause on danger.
- **`o` opens settings** in game. Every setting can be changed there, and changed settings are marked with `*` (God of War Ragnarök marks them in blue).
- **Pause on danger:** when HP drops below 25% or a new monster appears, the game waits for a key before taking more input. This keeps a held key from walking into trouble (COGA 4.9.1 control when content changes; APX Slow It Down).

### Part 6: colour and themes

| Theme | For | Notes |
|---|---|---|
| `standard` | Most players | 16 ANSI colours, follows the terminal palette |
| `high-contrast` | Low vision | Truecolor. White, yellow and cyan on black, at least 7:1 |
| `colour-blind` | Colour-blind players | Okabe-Ito palette, with symbols as well as colour |
| `mono` | `NO_COLOR`, `--no-color`, dumb terminals | No colour. Bold and reverse only |

- **Contrast is tested.** A spec computes the WCAG 2 contrast ratio of every truecolor pair against black and white backgrounds, and fails under 4.5:1 (WCAG 1.4.3; XAG 102). APCA isn't settled in the WCAG 3 drafts as of 2026, so WCAG 2 is the ratio we can enforce.
- **Truecolor** is used only when `COLORTERM` is `truecolor` or `24bit`. Otherwise 16 colours.
- **Dimming:** older messages may be dimmed, but the `>` marker carries the meaning. The Low vision preset turns dimming off.

### Part 7: terminal technology

| Feature | Use | Fallback |
|---|---|---|
| Synchronized output (DEC mode 2026) | Wrap each frame so it appears at once, with no flicker | Detected with DECRQM. Terminals without it ignore the codes |
| Alternate screen | Visual mode leaves the shell's scrollback untouched | Off in screen reader mode |
| Kitty keyboard protocol (flag 1) | A lone Esc arrives as Esc, so the 50 ms timeout in `KeyboardHandler` goes away | Detected with `CSI ? u`. Otherwise today's escape parsing |
| SGR mouse (mode 1006) | Click options and items | Off unless the terminal answers |
| Terminal bell | "You must choose" in screen reader mode, and earcons | Silent if the terminal mutes it |
| Diffed redraw | Rewrite only changed rows, not `clear` and reprint | Full redraw |

All of these are escape sequences written from Ruby, so no new gems are needed.

### Part 8: words

Rules for `en.yml`, each checked by a spec where it can be:

| Rule | Example | Check |
|---|---|---|
| The result first, in sentence case, ending with `.` or `!` | "You slay the orc!" | spec |
| Average 15 words or fewer, never over 25 | | spec over `en.yml` |
| Articles from the locale: "an orc", "a goblin" | | spec |
| Numbers that matter are stated | "The orc hits you for 3." | review |
| One message per event | no "The monster is no more." | spec on the event-to-message map |
| Repeats in a row collapse | "An orc appears! (x2)" | spec |
| Movement isn't logged (it stays in the dev log) | | spec |
| Danger starts `!`, good news `+`, also in speech priority | "! You are starving." | spec |

### Key map

| Where | Keys | Does |
|---|---|---|
| Map | `h` `j` `k` `l`, arrows | Move, or bump |
| Map | `.` `z` | Rest |
| Map | `i` (`m` also works) | Inventory |
| Map | `p`, `Ctrl-P` | Message history |
| Map | `t` | Status summary |
| Map | `o` | Settings |
| Map | `?` | Help |
| Map, speech on | `r` | Repeat the last line |
| Any | `q`, `Ctrl-C` | Quit |
| Numbered menu | `1`–`9`, and `j`/`k` or arrows to move focus | Choose |
| Lettered list | `a`–`t`, arrows to move focus, Left/Right for sections, `/` to search | Choose |
| Any menu | Enter | Choose the focused option |
| Any menu | Esc | Back. The hint line says when you must choose instead |

One Ruby constant holds this table. `InputHandler`, the hint line, help, and speech all read it.

### Testing

- **Screen snapshots.** `game.screen` renders the model to plain text in the headless harness. Each mockup in this proposal becomes a spec compared against a file in `spec/fixtures/screens/`. Changing a screen means re-recording it on purpose, the same discipline as the tapes.
- **Linear snapshots.** Each run of keys also has a checked-in transcript of the linear presentation.
- **Monochrome rule.** A spec renders every state with colour on, strips the ANSI codes, and checks the result equals the `mono` render.
- **Contrast.** The WCAG 2 ratio spec over every theme.
- **One key, one meaning.** A spec walks every reachable menu and asserts no two options share a key.
- **Back works.** In every menu, Esc goes back or the hint line says "you must choose".
- **Hint line matches the key table.** Every key the hint line names works on that screen.
- **Words.** The `en.yml` rules above.
- **Evidence.** Each phase's PR has before and after GIFs and logs from `scripts/record_session.rb` (#233).
- **People.** Before Parts 3 and 4 ship, one or more screen reader users play a run and their notes go in the PR. VoiceOver on macOS is the first target. Orca on Linux is the second.

### Phasing

| Phase | Work | Size |
|---|---|---|
| 1 | Status lines (gold, "Depth", labels, `(low)`), dev info behind `--dev-mode`. Words: no movement messages, articles, one kill line, results stated. Fix #231. | S |
| 2 | Synchronized output and diffed redraw, ending the flicker. Message order, `>` marker, collapse, hint line. | S |
| 3 | `UI` model, `MenuStack`, menu events. Combat and loot menus move over, with focus, wrap and Esc. Gold goes straight into the purse. Closes #208. | M |
| 4 | Inventory, item actions, history and help as full screens, with letters, sections and search. | M |
| 5 | Kitty keyboard protocol and SGR mouse, both detected. | S |
| 6 | Themes, `NO_COLOR`, contrast spec. | S |
| 7 | Settings file, `o` screen, first-run presets, pause on danger. | M |
| 8 | Linear presentation (`--screen-reader`), `t` summary. Test with screen reader users. | M |
| 9 | Speech sink and earcons. Test with screen reader users. | S |

Phases 1–2 fix what the play session hit and need no new structure. Phase 3 is the core change. Phases 8–9 ship only after testing with screen reader users.

## Decisions

#### D1: One model, several presentations

**Decision:** Systems write a UI model. Visual, linear and speech presentations each read it.

**Alternatives considered:** Fixing the current panel in place and bolting a screen reader mode on later.

**Why this one:** A bolt-on screen reader mode would re-derive what to say from screen text and drift from the visual one. Claude Code's screen reader mode and Charm's huh accessible mode both swap the presentation and keep the model. It also makes every screen testable as data.

**Date:** 2026-12-31

#### D2: Keep the Fight/Run menu

**Decision:** Bumping a hostile monster still opens Fight or Run, now clearer and with focus and keys.

**Alternatives considered:** Bump to attack with no menu, the classic convention.

**Why this one:** Run Away (#206) and the bump fix (#229) are both new, and fleeing is a real choice with a roll. Bump to attack becomes a setting in Phase 7, so players who find the menu tiring can turn it off.

**Date:** 2026-12-31

#### D3: Escape sequences, no TUI framework

**Decision:** Write the terminal features from Ruby directly.

**Alternatives considered:** `ratatui_ruby` (2025), the tty-toolkit gems.

**Why this one:** The game is the companion code to a book, and every byte it sends should be explainable in a page. None of the frameworks we looked at offers a screen reader mode, so a framework would add a dependency without solving the hard part.

**Date:** 2026-12-31

#### D4: Gold is picked up automatically

**Decision:** Gold goes into the purse on a kill, with a message giving the new total. Items still ask.

**Alternatives considered:** Keep asking.

**Why this one:** Nobody refuses gold. The question costs a key press and an interruption on every kill (COGA 4.6.1).

**Date:** 2026-12-31

#### D5: Newest message at the bottom

**Decision:** Messages run oldest to newest, top to bottom, with `>` on this turn's lines.

**Alternatives considered:** Newest at the top, as now.

**Why this one:** The newest line then sits next to the menu and the hint line, where the eye already is. It also matches the linear presentation, where new lines appear at the bottom.

**Date:** 2026-12-31

## Open Questions

Each has a working answer so the work isn't blocked.

- **Who tests Parts 3 and 4?** Working answer: ask in the AudioGames.net forum and the r/blind community, and credit testers in the PR.
- **How big a dependency is speech on Linux?** Working answer: `spd-say` if present, otherwise `espeak-ng`, otherwise speech stays off with a message saying why.
- **Should presets ship before the linear mode exists?** Working answer: ship Standard, Low vision and Colour-blind in Phase 7, and add Vision with Phase 8.

## References

Standards:

- Xbox Accessibility Guidelines v3.2 (2023): https://learn.microsoft.com/en-us/gaming/accessibility/guidelines
  - 101 Text display: https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101
  - 106 Screen narration: https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/106
  - 112 UI navigation: https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/112
- W3C, Making Content Usable for People with Cognitive and Learning Disabilities (COGA, 2021): https://www.w3.org/TR/coga-usable/
- AbleGamers, Accessible Player Experiences patterns: https://accessible.games/accessible-player-experiences/access-patterns/
- Game Accessibility Guidelines: https://gameaccessibilityguidelines.com/full-list/
- WCAG 2.2, 1.4.1 Use of Color: https://www.w3.org/WAI/WCAG22/Understanding/use-of-color.html
- WCAG 2.2, 1.4.3 Contrast (Minimum): https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html
- WCAG 3 contrast status, April 2026 (Adrian Roselli): https://adrianroselli.com/2026/04/wcag3-contrast-as-of-april-2026.html
- NO_COLOR: https://no-color.org/

Games and tools:

- The Last of Us Part II accessibility (2020): https://www.playstation.com/en-us/games/the-last-of-us-part-ii/accessibility/
- God of War Ragnarök accessibility (2022): https://blog.playstation.com/2022/05/19/god-of-war-ragnarok-accessibility-features-revealed/
- Forza Motorsport Blind Driving Assists (2023): https://news.xbox.com/en-us/2023/04/27/forza-motorsport-accessibility-features-blind-driving/
- Caves of Qud, Spring Molting UI update (2024): https://freeholdgames.itch.io/cavesofqud/devlog/744713/the-spring-molting-update-is-now-live
- Dawncaster review, AccessWorld (2026): https://afb.org/aw/spring2026/dawncaster-review
- Cataclysm DDA, user interface and accessibility: https://docs.cataclysmdda.org/USER_INTERFACE_AND_ACCESSIBILITY.html
- Claude Code accessibility and screen reader mode (2026): https://code.claude.com/docs/en/accessibility
- Charm huh accessible mode: https://pkg.go.dev/github.com/charmbracelet/huh
- "The text mode lie" (2026, opinion): https://xogium.me/the-text-mode-lie-why-modern-tuis-are-a-nightmare-for-accessibility

Terminal:

- Synchronized output, DEC mode 2026: https://github.com/contour-terminal/vt-extensions/blob/master/synchronized-output.md
- Kitty keyboard protocol: https://sw.kovidgoyal.net/kitty/keyboard-protocol/
- Xterm control sequences (SGR mouse 1006): https://invisible-island.net/xterm/ctlseqs/ctlseqs.html
- Terminal colour standards (`COLORTERM`): https://github.com/kurahaupo/termstandard-colors

Colour:

- Okabe-Ito and other colour-blind-safe palettes: https://davidmathlogic.com/colorblind
