# Vanilla Roguelike

[![Test Suite](https://github.com/Davidslv/vanilla-roguelike/actions/workflows/test.yml/badge.svg)](https://github.com/Davidslv/vanilla-roguelike/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/Davidslv/vanilla-roguelike)](https://github.com/Davidslv/vanilla-roguelike/releases)

Vanilla is a roguelike you play in the terminal, written in plain Ruby and inspired by the 1980 [Rogue](https://en.wikipedia.org/wiki/Rogue_(video_game)). You go down through a series of mazes, fight the monsters you meet, pick up what they drop, and try not to starve. Every game has a seed, so any game can be replayed exactly.

![A game of Vanilla: walking to a goblin, fighting it, picking up its loot and opening the inventory](docs/media/gameplay.gif)

Version 1.0 (1 January 2027) rebuilt the whole interface: menus you can move through with the keyboard or the mouse, a full-screen inventory, a message history, colour themes, a screen reader mode and speech. See [what's new](#whats-new-in-10).

## The book

Vanilla is the companion code to **[Building Your Own Roguelike: A Practical Guide](https://www.amazon.com/Building-Your-Own-Roguelike-Hands-ebook/dp/B0G1RBWF6V)**. The book builds the game from scratch and explains the Entity-Component-System pattern, the event system and the maze algorithms step by step.

Also available as a [paperback](https://www.amazon.com/dp/B0G1SGN181) and a [PDF](https://davidslv.gumroad.com/l/building-your-own-roguelike).

> [!TIP]
> You can read the whole book for free in the [web edition](https://davidslv.uk/books/vanilla-roguelike/).

> [!NOTE]
> The book was written before version 1.0. The game's core (the ECS, events, mazes and combat) is what the book describes; the screens, menus and settings described below came later.

## Quickstart

You need the Ruby version in [`.ruby-version`](.ruby-version) and Bundler.

```bash
git clone https://github.com/Davidslv/vanilla-roguelike.git
cd vanilla-roguelike
bundle install
./bin/play.rb
```

> [!TIP]
> On macOS, `./install.sh` sets everything up for you: Homebrew, rbenv, the right Ruby, and the gems.

Full steps, including Linux: [docs/getting-started.md](docs/getting-started.md).

## How to play

### The first launch

The first time you play, the game asks how you want to play. Each answer switches on a few settings for you, and you can change any of them later with `o`.

![The first-launch screen: Standard, Vision, Low vision, Reading, Colour-blind](docs/media/presets.png)

| Choice | For | What it turns on |
|---|---|---|
| Standard | Most players | The map, colours, 5 messages |
| Vision | Blind players | Screen reader mode and speech: no map |
| Low vision | Players who need stronger contrast | The high-contrast theme |
| Reading | Players who want less to read | 3 messages, and the game stops when danger appears |
| Colour-blind | Colour-blind players | Colours chosen to be told apart, with symbols kept |

### The screen

![The map: the status lines at the top, the maze, the messages and the hint line](docs/media/exploring.png)

From top to bottom:

- **Status lines:** the depth and the turn; your HP, gold, level and experience, and hunger; the seed. HP says `(low)` at half or below and `(critical)` at a quarter.
- **The map:** the part of the maze you've seen. You only see what's in your line of sight; places you've been stay drawn.
- **Messages:** the last 5, oldest at the top. This turn's lines start with `>`. `!` marks danger and `+` good news, so the meaning is there without colour.
- **The hint line:** the keys that work right now.

| On the map | Means |
|---|---|
| `@` | You |
| `M` | A monster |
| `%` | Stairs down to the next level |
| `+---+` and `\|` | Walls |
| blank | Somewhere you haven't seen yet |

Find the stairs to go down. Each level is a new maze, with more monsters as you go down.

### Fights

Walk into a monster and the game asks what to do. You must choose: attack, or try to run away. Running away doesn't always work, and a monster that catches you gets a free hit.

![The fight menu: Fight the orc? Attack or Run away](docs/media/fight.png)

Press the option's number, or move with the arrow keys (or `j` and `k`) and press Enter. If you find the menu tiring, turn on **Bump to attack** in `o` and walking into a monster attacks it.

### Loot

Gold a monster drops goes straight into your purse. If it drops items, the game names them and asks whether to pick them up. Esc leaves them.

![The loot menu: The goblin dropped an apple and a mace](docs/media/loot.png)

### The inventory

`i` opens the inventory in place of the map. You have 20 slots.

![The inventory screen, with sections and two items](docs/media/inventory.png)

- Each item has a letter, `a` to `u`. `q` is skipped, so `q` always quits.
- The arrow keys move the focus and Enter opens the item. Left and right switch section: All, Weapons, Armour, Potions, Scrolls.
- `/` searches by name as you type. Enter keeps the search; Esc clears it.
- Equipped items say `(wielded)` or `(worn)`, and stacks say how many, as in `x3`.

Opening an item shows what it is and what you can do with it. Esc goes back to the inventory.

![The actions for a mace: Equip or Drop](docs/media/item-actions.png)

### Hunger

Every action that takes time uses food. The status line warns you: `Hungry`, then `Weak`, then `Starving`. Starving costs health every turn and can kill you. Monsters sometimes drop apples: pick them up, then eat one with `i`, its letter, then `1`.

### Messages, help and the summary

`p` shows the last 100 messages, each with the turn it happened. The arrow keys and PgUp/PgDn scroll, and `/` searches.

![The message history](docs/media/history.png)

`?` lists every key, and `t` gives a one-line summary of where you stand:

```
HP 99 of 100. Gold 10. Depth 1. Not hungry. 1 monster in view: orc, 2 east. Stairs not found yet.
```

![Help: every key, grouped by where it works](docs/media/help.png)

### Death

When you die, the game shows your depth and seed, writes a morgue file to `morgue/<time>-seed<seed>.txt` (seed, depth, turns, gold, cause of death, inventory and the last 20 messages), and shows the high scores. Score is gold plus 50 for each floor reached. The top 10 are kept in `~/.vanilla/scores.json`.

## Keys

| Where | Key | Does |
|---|---|---|
| Map | `h` `j` `k` `l`, or the arrow keys | Move west, south, north, east. Walk into a monster to fight it |
| Map | `.` or `z` | Rest: pass one turn |
| Map | `i` (or `m`) | Inventory |
| Map | `p` or `Ctrl+P` | Message history |
| Map | `t` | Status summary |
| Map | `o` | Settings |
| Map | `?` | Help |
| Map | `f` | Toggle field of view |
| Any menu | `1`, `2`, ... or `a`, `b`, ... | Choose that option |
| Any menu | Up and down, then Enter | Move the focus, then choose. `j` and `k` also move it in numbered menus |
| Any menu | Esc | Back. The fight menu can't be left: choose Attack or Run away |
| Any menu | Mouse click | Choose that option, in terminals that report the mouse |
| Speech on | `r` | Say the last thing again. Any key stops speech |
| Anywhere | `q` or `Ctrl+C` | Quit |

## Settings

`o` shows every setting. Choose one to step it to its next value. Each change is saved at once, to `~/.config/vanilla/settings.yml`, and settings you've changed are marked `*`.

![The settings screen](docs/media/settings.png)

| Setting | Values |
|---|---|
| Presentation | `visual` (the map) or `screen-reader` |
| Speech | on or off |
| Speech rate | words per minute: 175, 220, 260, 140 |
| Theme | standard, high-contrast, colour-blind, mono |
| Messages | normal (5 lines) or brief (3) |
| Menu wrap | whether the focus wraps from the last option to the first |
| Mouse | whether clicks choose options |
| Pause on danger | stop for a key when a monster comes into view or your HP falls to a quarter |
| Bump to attack | walk into a monster to attack it, with no menu |

To see the first-launch screen again, delete the settings file.

## Accessibility

Vanilla is built so it can be played without colour, without a mouse, and without seeing the screen. The design follows the Xbox Accessibility Guidelines, the W3C's cognitive accessibility guidance, and AbleGamers' player experience patterns; [Proposal 014](docs/proposals/014_messages_menus_accessibility_proposal.md) explains each choice.

**Themes.** Colour only ever adds to what the words and symbols already say: a spec checks that every screen, in every theme, reads the same with the colour taken out. Another checks the contrast of every colour.

![The four themes: standard, high-contrast, colour-blind and mono](docs/media/themes.png)

- `standard` uses your terminal's 16 colours (top left).
- `high-contrast` draws on black, with every colour at a contrast of 7:1 or better (top right).
- `colour-blind` uses the Okabe-Ito colours, which colour-blind players can tell apart (bottom left).
- `mono` has no colour at all (bottom right). Setting `NO_COLOR`, or `--no-color`, picks it too.

High-contrast and colour-blind use exact colours when the terminal says it supports them (`COLORTERM=truecolor`), and the nearest of the 16 colours otherwise.

**Screen reader mode** (`--screen-reader`, `VANILLA_SCREEN_READER=1`, the Vision choice, or Presentation in `o`) draws no map and never redraws. It prints only new lines, each with a label, so a screen reader can read the game as it happens and the terminal's scrollback keeps the whole of it:

```
combat: You bump into an orc.
menu: Fight the orc? 2 options.
1 Attack, 1 of 2
2 Run away, 2 of 2
Choose 1 or 2. You must choose.
combat: ! The orc hits you for 1 damage!
combat: + You slay the orc!
item: + You pick up 10 gold. You have 10 gold.
status: HP 99 of 100 (was 100), gold 10 (was 0).
```

Menus are read as numbered lists, the inventory one item at a time, and the status only when it changes. `t` tells you where things are.

**Speech** (`--speak`, or Speech in `o`) reads the same lines aloud through `say` on macOS, or `spd-say` or `espeak-ng` on Linux. Danger is read first, any key stops it, and `r` repeats it. The terminal bell rings once when a menu opens and twice when a full screen opens.

**More:** pause on danger, so a held key can't walk you into trouble; bump to attack, for fewer menus; brief messages; and mouse clicks in kitty, iTerm2, WezTerm and other terminals that report them. In kitty, the game uses the kitty keyboard protocol, so Esc is never confused with an arrow key.

## Options

```bash
./bin/play.rb --seed=12345           # Play the same maze and monsters again
./bin/play.rb --difficulty=3         # Start at level 3 (1-5)
./bin/play.rb --theme=high-contrast  # Or standard, colour-blind, mono
./bin/play.rb --no-color             # No colour; so does setting NO_COLOR
./bin/play.rb --screen-reader        # Screen reader mode; so does VANILLA_SCREEN_READER=1
./bin/play.rb --speak                # Speak new lines; --speech-rate=220 for faster
./bin/play.rb --dev-mode             # See the whole map (field of view off)
./bin/play.rb --help                 # All options
```

These apply to one game and aren't saved. To keep a choice, use `o`.

> [!TIP]
> The seed is on the third line of the screen, and printed again when you quit. Put it in bug reports: it lets anyone replay your exact game.

## What's new in 1.0

Released on 1 January 2027. The full list is in the [release notes](https://github.com/Davidslv/vanilla-roguelike/releases/tag/v1.0.0).

- **A clearer screen:** gold, depth and an HP warning on the status line; messages oldest first, with this turn marked and repeats collapsed; a hint line; no more flicker.
- **Menus:** one menu at a time, with a focus you move with the keyboard or the mouse, Enter to choose and Esc to go back. Gold goes straight into your purse.
- **Full screens:** the inventory with letters, sections and search; item actions; the message history; help.
- **Your settings:** a settings screen, a first-launch choice, pause on danger and bump to attack.
- **Accessibility:** four tested colour themes, `NO_COLOR`, screen reader mode, speech and a status summary.
- **Fixes:** plainer messages that name the monster, potions that stack properly, and a map edge that's always drawn.

## How it's built

Vanilla is an Entity-Component-System game with an event system: components hold data, systems hold the logic, and every change is an event the log and the replay tapes record. The terminal is drawn with plain ANSI escape codes from Ruby; there's no curses library. [docs/architecture.md](docs/architecture.md) explains how it fits together.

```bash
bundle exec rspec       # 1,200+ examples, including replay tapes, screen snapshots and a fuzzer
bundle exec rubocop     # Lint
```

> [!IMPORTANT]
> Both must pass before a pull request is merged; CI runs them on every push. If you change how the game behaves on purpose, the replay tapes and screen snapshots will fail. Re-record them in the same pull request: see [docs/how-to.md](docs/how-to.md#re-record-replay-tapes).

## Documentation

| Doc | For |
|---|---|
| [docs/getting-started.md](docs/getting-started.md) | Install, run, first change |
| [docs/architecture.md](docs/architecture.md) | How the ECS, events and game loop fit together, why, and where the design strains |
| [docs/how-to.md](docs/how-to.md) | Recipes: add a component, system or command; debug with logs; re-record tapes; record a session |
| [docs/events.md](docs/events.md) | Every event type the game emits |
| [docs/coding-practices.md](docs/coding-practices.md) | Method ordering and Ruby conventions |
| [docs/proposals/](docs/proposals/) | Design proposals for larger features |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to propose and submit changes |
| [AGENTS.md](AGENTS.md) | Instructions for AI coding agents |

## Contributing

Every change starts with an issue. Once it's discussed and labelled `accepted`, a pull request can close it, with before and after recordings of the change. See [CONTRIBUTING.md](CONTRIBUTING.md), [SUPPORT.md](SUPPORT.md) and [GOVERNANCE.md](GOVERNANCE.md).

## License

The code is available under the [MIT License](LICENSE).

> [!NOTE]
> The MIT License covers the code only. The book is a separate work and is not included.
