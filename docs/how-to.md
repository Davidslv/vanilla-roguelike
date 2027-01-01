# How-To

Task recipes for working on Vanilla. For the why behind the structure, read [architecture.md](architecture.md) first.

## Add a component

Components are data. Logic goes in systems. The custom cop `ECS/ComponentBehavior` (in `rubocop/cop/ecs/`) flags components that grow behaviour.

1. Create `lib/vanilla/components/<name>_component.rb`. Use [`position_component.rb`](../lib/vanilla/components/position_component.rb) as the model:
   - subclass `Component` and call `super()` in `initialize`
   - return a symbol from `type`
   - implement `to_hash` and `self.from_hash`
   - call `Component.register(YourComponent)` after the class

   `register` reads `type` without calling `initialize`, so `type` must return a literal symbol, not an instance variable. It raises if another class already uses the same type.
2. Add a `require_relative` line in [`lib/vanilla/components.rb`](../lib/vanilla/components.rb).
3. Add a spec in `spec/lib/vanilla/components/` that checks the `to_hash` / `from_hash` round trip.
4. Attach it to entities in [`lib/vanilla/entity_factory.rb`](../lib/vanilla/entity_factory.rb).

## Add a system

1. Create `lib/vanilla/systems/<name>_system.rb`, subclassing `Vanilla::Systems::System`.
2. Implement `update(_delta_time)`. Find entities with `entities_with(:component_a, :component_b)`.
3. Publish state changes with `emit_event(:event_name, { ... })`. Keep the system stateless: read and write components, not instance variables.
4. Add a `require_relative` line in [`lib/vanilla/systems.rb`](../lib/vanilla/systems.rb).
5. Register it in `Game#setup_world` in [`lib/vanilla/game.rb`](../lib/vanilla/game.rb) with a priority. The current order is in [architecture.md](architecture.md#systems). Systems with equal priority run in the order they are added.
6. Also register it in [`spec/support/headless_game.rb`](../spec/support/headless_game.rb), which mirrors `setup_world` for integration specs.
7. Add the system to the priority table in [AGENTS.md](../AGENTS.md#system-order). A spec checks that table against `game.rb`.

## Add a command

1. Create `lib/vanilla/commands/<name>_command.rb`, subclassing `Vanilla::Commands::Command`, with `execute(world)`.
2. Map a key to it in `InputHandler#process_command` ([`lib/vanilla/input_handler.rb`](../lib/vanilla/input_handler.rb)).
3. If the action takes time, call `world.end_turn` once it has actually happened (see `MoveCommand`: only when the move succeeds). Free actions never call it.
4. Update the key table in the [README](../README.md#playing).
5. Spec it in `spec/lib/vanilla/commands/`. Execute the command against a world and assert on components, events, and whether `end_turn` was called.

## Add an event type

1. Add an entry to `EVENTS` in [`lib/vanilla/events/types.rb`](../lib/vanilla/events/types.rb) with a name, description and data shape. A constant (`YOUR_EVENT`) is defined for it automatically.
2. Regenerate the event reference:

   ```bash
   bundle exec ruby scripts/generate_events_md.rb
   ```

   This rewrites [events.md](events.md). Commit it with the change.

## Re-record replay tapes

Tapes in `spec/fixtures/tapes/` pin the exact event stream of a recorded run. If you change behaviour on purpose, `replay_tapes_spec.rb` fails. Re-record in the same pull request:

```bash
bundle exec ruby scripts/record_tape.rb --all          # every tape
bundle exec ruby scripts/record_tape.rb <name>         # one tape
```

Review the `events.jsonl` diff. It should show only the change you meant. If recording aborts with `Tape::CoverageError`, the run no longer reaches the scenario the tape exists for; the key script needs re-deriving. Details: [spec/fixtures/tapes/README.md](../spec/fixtures/tapes/README.md).

## Reproduce a bug

Every run prints its seed. Rerun with it:

```bash
./bin/play.rb --seed=12345 --difficulty=1
```

`--dev-mode` disables field of view so you can see the whole map.

## Record a session for a pull request

Plays the real game in a pseudo-terminal with scripted keys, and writes a GIF, the asciicast and the game's log to `tmp/evidence/`. Use the same seed and keys for both runs:

```bash
bundle exec ruby scripts/record_session.rb --seed=12345 --keys='jjll1' --label=before --ref=origin/main
bundle exec ruby scripts/record_session.rb --seed=12345 --keys='jjll1' --label=after
```

Keys are one character per press, plus `\e` (Esc), `\r` (Enter) and `<up>` `<down>` `<left>` `<right>` `<pgup>` `<pgdn>`. `--ref` runs the game from a temporary git worktree of that ref. Other options: `--delay`, `--size=COLSxROWS`, `--out`, `--no-gif`, `--game-args="--theme=mono"`, `--env=COLORTERM=truecolor`. GIFs need [agg](https://github.com/asciinema/agg). What to put in the PR: CONTRIBUTING.md, [Show the change](../CONTRIBUTING.md#show-the-change).

## Read the logs

Each run writes a log to `logs/development/` under the directory you started the game from (normally the repo root). Set the level with `VANILLA_LOG_LEVEL` (`debug`, `info`, `warn`, `error`, `fatal`; default `info`):

```bash
VANILLA_LOG_LEVEL=debug ./bin/play.rb
```

In a second terminal, follow the newest log:

```bash
./scripts/log_monitor.rb
```

## Inspect the event log

Each run also writes its events to `event_logs/<session>.jsonl`. To turn a session into an HTML timeline in `event_visualizations/`:

```bash
ruby scripts/visualize_events.rb
```

It lists the sessions and asks which one to render.

## Generate class diagrams

Run from the repo root (the script reads `lib/` relative to where you start it):

```bash
bundle exec ruby scripts/analyze_codebase_mermaid.rb
mv core.mmd components.mmd systems.mmd full.mmd docs/diagrams/
```

## Find unused code

```bash
bundle exec ruby scripts/code_analyzer.rb lib            # unused classes and methods
bundle exec ruby scripts/code_analyzer.rb lib --full     # full report
```

The analysis is static and partial: some files fail to parse and are skipped with an error line, and methods called dynamically (such as every command's `execute`) show as unused. Treat results as leads, not proof.
