# Vanilla Roguelike

[![Test Suite](https://github.com/Davidslv/vanilla-roguelike/actions/workflows/test.yml/badge.svg)](https://github.com/Davidslv/vanilla-roguelike/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Vanilla is a terminal roguelike written in plain Ruby, inspired by the 1980 [Rogue](https://en.wikipedia.org/wiki/Rogue_(video_game)). It has procedurally generated mazes, turn-based movement and combat, monsters, loot, field of view, and an Entity-Component-System architecture. Every run is seeded, so you can replay it exactly, and every game event is logged so you can inspect it.

![Vanilla Roguelike Demo](https://github.com/user-attachments/assets/4dc9e47d-a8e9-49b1-b852-802e15b9436d)

## The book

Vanilla is the companion code to **[Building Your Own Roguelike: A Practical Guide](https://www.amazon.com/Building-Your-Own-Roguelike-Hands-ebook/dp/B0G1RBWF6V)**. The book builds this game from scratch and explains the ECS pattern, the event system, and the maze algorithms step by step.

Also available as [paperback](https://www.amazon.com/dp/B0G1SGN181) and a [PDF](https://davidslv.gumroad.com/l/building-your-own-roguelike).

> [!TIP]
> You can read the whole book for free in the [web edition](https://davidslv.uk/books/vanilla-roguelike/).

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

## Playing

Find the stairs to go down a level. Each level is a new maze, with more monsters as you go down.

| On screen | Means |
|---|---|
| `@` | You |
| `M` | A monster. Walk into it to choose: attack or run away. Gold it drops goes straight into your purse |
| `%` | Stairs to the next level |
| `+---+` and `\|` | Walls |
| blank | Somewhere you haven't seen yet |

| Key | Action |
|---|---|
| `h` `j` `k` `l` or arrow keys | Move west, south, north, east |
| `.` or `z` | Rest: pass one turn |
| `i` (or `m`) | Inventory, full screen. Letters `a` to `u` pick an item (`q` is skipped, so it always quits), then numbers pick an action |
| Left and right, `/` | In the inventory: switch section (All, Weapons, Armour, Potions, Scrolls), or search by name. Esc clears the search |
| `p` or `Ctrl+P` | Message history: the last 100 messages with their turns. Up/down and PgUp/PgDn scroll, `/` searches |
| `?` | Help: every key |
| `r` | With speech on: say the last thing again. Any key stops speech |
| `t` | A status summary: HP, gold, depth, hunger, monsters in view and where, and whether you've found the stairs |
| `o` | Settings: theme, messages, menu wrap, mouse, pause on danger, bump to attack. Saved in `~/.config/vanilla/settings.yml`; changed ones are marked `*` |
| Mouse click | On terminals with mouse reporting (kitty, iTerm2, WezTerm and others): click a menu option or inventory line to choose it. The keyboard still does everything |
| `1`, `2`, ... | Pick an option in the fight, loot or item menu (the key is shown next to it) |
| Up and down, then Enter | Move to an option and pick it. `j` and `k` also work in numbered menus |
| `Esc` | Back, or close a menu. The fight menu can't be closed: choose Attack or Run away |
| `f` | Toggle field of view |
| `q` or `Ctrl+C` | Quit |

The first time you play, the game asks how you want to play: Standard, Low vision (high-contrast theme), Reading (fewer messages, pause on danger) or Colour-blind. Change any of it later with `o`. Pause on danger stops for a key when a monster comes into view or your HP falls to a quarter, so a held key can't walk you into trouble.

**Screen reader mode** (`--screen-reader`, `VANILLA_SCREEN_READER=1`, the Vision preset, or Presentation in `o`) draws no map and never redraws. It prints only new lines, each labelled (`turn 3:`, `combat:`, `item:`, `status:`, `menu:`), reads menus as numbered lists with a prompt, and leaves the cursor at the start of the newest line. The terminal's scrollback keeps the whole run. Use `t` for where things are.

> [!IMPORTANT]
> You get hungry as you play. Every action that takes time uses up food, and the HUD warns you with `Hungry`, then `Weak`, then `Starving`. Starving costs health each turn and can kill you. Monsters sometimes drop apples: pick them up, then eat one with `m`, `i`, the apple's number, then `1`.

Options:

```bash
./bin/play.rb --seed=12345       # Play the same maze and monsters again
./bin/play.rb --difficulty=3     # Start at level 3 (1-5)
./bin/play.rb --dev-mode         # See the whole map (field of view off)
./bin/play.rb --theme=high-contrast  # Or standard, colour-blind, mono
./bin/play.rb --no-color         # No colour; so does setting NO_COLOR
./bin/play.rb --screen-reader    # Screen reader mode; so does VANILLA_SCREEN_READER=1
./bin/play.rb --speak            # Speak new lines (say, spd-say or espeak-ng); --speech-rate=220 for faster
./bin/play.rb --help             # All options
```

> [!TIP]
> The seed is shown at the top of the screen. Put it in bug reports: it lets anyone replay your exact game.

When you die, the game writes a morgue file to `morgue/<time>-seed<seed>.txt`: seed, depth, turns, gold, cause of death, inventory and the last 20 messages.

The death screen also shows the high-score table. Score is gold plus 50 per floor reached. The top 10 are saved to `~/.vanilla/scores.json`.

## Development

```bash
bundle exec rspec       # 650+ examples, including replay tapes and a fuzzer
bundle exec rubocop     # Lint
```

> [!IMPORTANT]
> Both must pass before a pull request is merged; CI runs them on every push. If you change how the game behaves on purpose, the replay tapes will fail. Re-record them in the same pull request: see [docs/how-to.md](docs/how-to.md#re-record-replay-tapes).

## Documentation

| Doc | For |
|---|---|
| [docs/getting-started.md](docs/getting-started.md) | Install, run, first change |
| [docs/architecture.md](docs/architecture.md) | How the ECS, events and game loop fit together, why, and where the design strains |
| [docs/how-to.md](docs/how-to.md) | Recipes: add a component, system or command; debug with logs; re-record tapes |
| [docs/events.md](docs/events.md) | Every event type the game emits |
| [docs/coding-practices.md](docs/coding-practices.md) | Method ordering and Ruby conventions |
| [docs/proposals/](docs/proposals/) | Design proposals for larger features |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to propose and submit changes |
| [AGENTS.md](AGENTS.md) | Instructions for AI coding agents |

## Contributing

Bug fixes and small improvements are welcome as pull requests. Larger features start as an issue or a proposal. See [CONTRIBUTING.md](CONTRIBUTING.md), [SUPPORT.md](SUPPORT.md) and [GOVERNANCE.md](GOVERNANCE.md).

## License

The code is available under the [MIT License](LICENSE).

> [!NOTE]
> The MIT License covers the code only. The book is a separate work and is not included.
