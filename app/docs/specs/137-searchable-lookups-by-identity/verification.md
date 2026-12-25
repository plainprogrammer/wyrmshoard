# Verification: spec 137

2026-12-25, branch `137-searchable-lookups-by-identity`. What ran before the push; the pre-push hook's `bin/ci` and
GitHub CI's run are recorded in the pull request.

## Test-first

The plan examples were committed before the migration (`f30d8d0f`). Run there, on the schema without the new index, all
20 examples of `spec/models/catalog/card_lookup_plans_spec.rb` and `spec/requests/catalog/identity_lookup_plans_spec.rb`
failed, each on the plan assertion (for example `SEARCH catalog_entries USING INDEX
index_catalog_entries_on_kind_and_retired_at (kind=? AND retired_at=?)`), with no exception and no wrong statement count.
The migration spec could not load there: it requires the migration's file.

The test run was held by the coordinator while the migration was written, so this red run came after it, on the earlier
commit.

## Runs

| Run | At | Result |
|---|---|---|
| The two plan specs, without the migration | `f30d8d0f` | 20 examples, 20 failures (plan assertions) |
| The three new spec files | `05a62d6d`'s tree | 22 examples, 0 failures |
| `spec/models/{catalog,prices,mtg,scanner,wish,deck,lot}`, `wish_spec`, `spec/migrations`, `spec/requests/{catalog,scanner}`, `footer_core_spec`, `project_config_spec` | `53e624aa` | 2,068 examples, 0 failures, 1 pending (no process status file on macOS) |
| `bin/ci checks` | `53e624aa` | passed |
| `bin/ci checks`, after merging `origin/main` at `fe04360a` (specs 131 and 132) | `853d853e` | passed |

The full suite has not run locally on the final tree; the pre-push hook runs it.

## Acceptance criteria

| AC | Evidence |
|---|---|
| AC-1.1, AC-1.3 to AC-1.10 | `card_lookup_plans_spec.rb`, each in the fresh and the upgraded order |
| AC-1.2 | `identity_lookup_plans_spec.rb`, both orders |
| AC-1.11 | The existing examples pass unchanged (above; the full suite in the hook). On the measured catalog, the 33 call sites of the measurement script gave the same result digest with the new index and with the old one put back |
| AC-2.1, AC-2.2 | `replace_catalog_entries_identity_index_spec.rb`: every index's columns and uniqueness after up and after down, and the rows unchanged |
| AC-2.3 | CI's upgrade proof (`bin/upgrade-smoke`), in the image job: **pending at the push** |

## By-card reads without `searchable` (the spec's Decision)

Plans on the measured catalog, with today's index and the new one, each in both creation orders (the two orders gave the
same plan every time).

| Statement | Today | New index |
|---|---|---|
| `Wish::ShownPrintings` (1 and 20 cards), the window | card index | new index, `catalog_identity_id=?` |
| Card page's lots | lots by account, entries by primary key | the same |
| `Lot::FreeCopies` | entries by the card index, covering (`card=? AND rowid=?`) | entries by primary key |
| Use my copy's free lots | entries by primary key | the same |
| The card's proxies (`Deck::CardUses`) | entries by the card index, covering (`card=? AND rowid=?`) | entries by primary key |
| `Wish::OwnedCounts` | entries by primary key | the same |
| A printing named by its key (wish and scanner pages) | card index | new index |
| `Catalog::Identity`'s `restrict_with_exception` check | card index, covering | new index, covering |

The two that moved from the card index to the primary key read one row for each lot or proxy either way. The set-filtered
forms and each of Got it's statements read by the card with the new index, in both orders.

## The upgrade

- `bin/rails db:migrate` on the measured development database (108,497 printings, load about 20): `add_index` 0.24 s,
  `remove_index` 0.003 s.
- `db/schema.rb` changes only the version and the one index line.

## Documents (checked by reading)

`docs/architecture/catalog-core.md` (the index and why four columns; Sources and log), `docs/architecture/prices.md`
(the linear read's statement replaced; Sources and log), `docs/releasing.md` (upgrade note),
`app/models/prices/tracked_printings.rb` (comment), `docs/specs/README.md` (both directions with spec 125), and the
lesson of #551 notes the fix.

## Distilled

2026-12-25: into `catalog-core.md` (the index a lookup by card reads and why it has four columns) and `prices.md` (the
tracked set's wished read); Sources and distillation log rows in both; the specs index row frozen, with spec 125 in both
directions; the frozen line in the spec. No ADR: the decision is one area's index, and the area doc carries it.

## Not measured

- A catalog of every language: the build time, the size and the reads.
- The cost of the wider index on a refresh's writes.

## Implementation review

SPEC-ALIGNED

Read-only review on Opus, 2026-12-25, of `origin/main...53e624aa`, by reading only (tests were held). No blocker. One
should-fix, the area docs' Sources, and five nits (two wording points in the area docs, the upgrade note's wait limit,
the migration example checking names only, the #551 lesson gone stale): all applied in `05a62d6d`.
