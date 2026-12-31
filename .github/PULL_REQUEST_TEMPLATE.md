Closes #

<!-- Required: the open issue this PR closes, labelled `accepted` by the maintainer.
     No issue yet? Open one and discuss it first. See CONTRIBUTING.md, "Before you start". -->

## What and why

<!-- What this changes and why. -->

## Expected behaviour

<!-- What the player should see or what should happen now, in a sentence or two. For a bug: what happened before, and what happens now. -->

## Reproduce it

<!-- The seed and keys that show the change. Anyone should be able to replay them. -->

- Seed: `--seed=`
- Keys: ``
- Difficulty (if not 1):

## Before and after

<!--
Record both runs with the same seed and keys:

  bundle exec ruby scripts/record_session.rb --seed=N --keys='...' --label=before --ref=origin/main
  bundle exec ruby scripts/record_session.rb --seed=N --keys='...' --label=after

Then drag tmp/evidence/before.gif and after.gif into the table.
A screenshot or video is fine too. Docs-only or refactor PRs with no visible change: write "No visible change" and say why.
-->

| Before | After |
|---|---|
|  |  |

## Logs

<!-- The lines from tmp/evidence/before.log and after.log that show the change. Trim to what matters. -->

<details><summary>Before</summary>

```
```

</details>

<details><summary>After</summary>

```
```

</details>

## Tests

<!-- Specs added or changed, and what each one checks. A bug fix needs a spec that fails without the fix: say which. -->

## Checklist

- [ ] Closes an open issue labelled `accepted`
- [ ] `bundle exec rspec` passes
- [ ] `bundle exec rubocop` passes, with no new entries in `.rubocop_todo.yml`
- [ ] A bug fix includes a spec that fails without the fix
- [ ] Before and after recordings, seed and keys are in the description (or "No visible change" with a reason)
- [ ] Logs from before and after are in the description, if the change shows up in the log
- [ ] If game behaviour changed on purpose, replay tapes are re-recorded and the diff checked
- [ ] Docs updated where this change makes them wrong (README keys, `docs/`, `AGENTS.md`)
