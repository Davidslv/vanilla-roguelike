# Screen snapshots

Each file is one whole frame, as the game draws it, from a seed and keys
played headlessly by `spec/integration/screens_spec.rb` (Proposal 014,
Testing).

A spec fails when a screen changes. If the change is intended, re-record and
read the diff before committing:

```bash
UPDATE_SCREENS=1 bundle exec rspec spec/integration/screens_spec.rb
git diff spec/fixtures/screens/
```

Never edit these files by hand.
