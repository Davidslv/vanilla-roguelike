# Contributing to Vanilla Roguelike

Thanks for helping. Vanilla is maintained by one person in spare time, so this page is mostly about making your pull request easy to review and merge.

## Before you start

**Every pull request starts with an issue.** The change is agreed in the issue before anyone writes code, so nobody spends a weekend on a PR that doesn't fit the game or the book.

1. **Open an issue, or find an open one.** Use the [bug report](https://github.com/Davidslv/vanilla-roguelike/issues/new?template=bug_report.yml) or [feature request](https://github.com/Davidslv/vanilla-roguelike/issues/new?template=feature_request.yml) form.
2. **Discuss it there.** When it's ready to build, the maintainer adds the **`accepted`** label.
3. **Then open the PR**, with `Closes #N` in the description.

A check called **Linked issue** runs on every PR. It fails unless the description closes an open issue labelled `accepted`. Edit the description and it runs again. The maintainer's own PRs and Dependabot's skip it.

- **Big features:** these also get a written proposal in [`docs/proposals/`](docs/proposals/) (numbered, e.g. `013_<name>_proposal.md`) before code, once the issue is accepted. See [012](docs/proposals/archive/012_end_to_end_playability_testing_proposal.md) for the shape.
- **Questions:** see [SUPPORT.md](SUPPORT.md).

## Set up

Follow [docs/getting-started.md](docs/getting-started.md). In short:

```bash
bundle install
bundle exec rspec
bundle exec rubocop
```

Both commands must pass on `main` before you start. If they don't, open an issue.

## Make the change

- Read [docs/architecture.md](docs/architecture.md), especially "Where This Design Strains".
- Follow the ECS split: components hold data, systems hold logic. Recipes are in [docs/how-to.md](docs/how-to.md).
- Follow [docs/coding-practices.md](docs/coding-practices.md) for method order.
- Write the spec first where you can. A bug fix should come with a spec that fails without the fix.
- Specs mirror `lib/` under `spec/lib/`. Whole-game behaviour goes in `spec/integration/`, driven through `spec/support/headless_game.rb`.
- If you changed game behaviour on purpose, re-record the replay tapes in the same PR and check the diff ([how-to](docs/how-to.md#re-record-replay-tapes)).
- Update the docs your change makes wrong: README key table, `docs/`, `AGENTS.md`.

## Show the change

The maintainer reviews in spare time. A PR that shows its change, and lets anyone replay it, gets reviewed faster. Every PR description has:

| What | Why |
|---|---|
| **Expected behaviour** | What should happen now. For a bug: what happened before, and what happens now. |
| **Seed and keys** | Every run is seeded, so the seed plus the keys you pressed replay your game exactly. |
| **Before and after** | A GIF, screenshot or video of each, played with the same seed and keys. |
| **Logs** | The lines from each run's log that show the change, trimmed to what matters. |
| **Tests** | The specs you added or changed, and what each one checks. For a bug fix, which spec fails without the fix. |

`scripts/record_session.rb` records all of it in one command per run. It plays the real game in a pseudo-terminal with your keys, then writes a GIF, the asciicast and the game's log to `tmp/evidence/`:

```bash
# before: the game as it is on main, from a temporary git worktree
bundle exec ruby scripts/record_session.rb --seed=12345 --keys='jjll1' --label=before --ref=origin/main

# after: the game on your branch
bundle exec ruby scripts/record_session.rb --seed=12345 --keys='jjll1' --label=after
```

- **Keys:** one character per key press. `\e` is Esc, `\r` is Enter, and `<up>` `<down>` `<left>` `<right>` are the arrow keys.
- **GIFs:** these need [agg](https://github.com/asciinema/agg) (`brew install agg`, or `cargo install --git https://github.com/asciinema/agg`). Without it you still get the cast and the log.
- **Output:** the script prints markdown with the command, seed and keys to paste into the description. Drag the GIFs into the before/after table. Put the log lines in the `<details>` blocks.
- **No visible change** (docs, refactors, CI): write "No visible change" in the table and say why.

## The gates

CI runs on every push and pull request. Both must be green:

| Gate | Command |
|---|---|
| Tests (Ubuntu and macOS) | `bundle exec rspec` |
| Lint | `bundle exec rubocop` |

Don't add entries to `.rubocop_todo.yml` to get past the lint gate. Fix the offence, or explain in the PR why the cop is wrong here.

## Commits and pull requests

- Branch from `main`. Name the branch after the work, e.g. `fix/141-keyboard-handler-cleanup`.
- Commit subjects are short imperative sentences: `Fix NoMethodError on quit`, `Add replay regression tapes`.
- The PR description follows the template. See [Show the change](#show-the-change).
- PRs are squash-merged, so the PR title becomes the commit on `main`.

## Review

The maintainer reviews every PR. There is no review SLA. If a PR has had no reply for two weeks, a comment to bump it is welcome.

## License

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE).
