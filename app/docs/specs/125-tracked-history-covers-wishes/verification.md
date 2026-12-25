# Verification: Feature 125, tracked price history covers wished printings

Verified on 2026-12-24, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests (1-minute load averages from 3 to 470).

## Commands

| Command | At | Result |
|---|---|---|
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`), before any change | `8ed52f65` | exit 0: 5,913 examples, 0 failures, 1 pending |
| `bin/rspec spec/models/prices/tracked_printings_spec.rb spec/models/prices/refresh_wishes_spec.rb`, tests written and no code | before `eba1d9d2` | 23 examples, 11 failures, each for the missing `wished` part. AC-1.7 and AC-2.2 passed already: they hold behaviour that must not change |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `7d9e9466` | exit 1: 5,927 examples, **1 failure**, 1 pending. The failure is `spec/models/collection_import_wishes_spec.rb:118` (spec 116), `Regexp::TimeoutError`, known to be red on `main` on slow machines and being fixed on its own branch (coordinator, 2026-12-24). It passed in the baseline run, the branch touches nothing it reads, and its file alone passes (19 examples, 0 failures). Not patched |
| `bin/rspec spec/models/prices spec/price_source_core_spec.rb spec/price_history_reads_spec.rb spec/image_publishing_spec.rb`, after the review's fixes | the specs and code of `5421ea51` | 318 examples, 0 failures, 1 pending (the process status file is Linux only) |
| `bin/ci checks` | `5421ea51` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |
| `SCANNER_TIMING=1 bin/rspec spec/models/prices/tracked_printings_timing_spec.rb` | the specs and code of `5421ea51` | 1 example, 0 failures; lines below |

Not run here: the system specs and the full `bin/ci` (the pre-push hook runs it), and `bin/upgrade-smoke` (CI's image job). No view, migration, route or job changed.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| AC-1.1 | `refresh_wishes_spec.rb`, "writes history for an unowned printing a wish names, and for no other"; `tracked_printings_spec.rb`, "includes the printing a wish names" |
| AC-1.2 | `tracked_printings_spec.rb`, "covers every searchable printing of a card wished in any printing, and no other" |
| AC-1.3 | the same file, "doesn't narrow an any-printing wish by its finish" |
| AC-1.4 | the same file, "keeps a retired printing that a wish names" |
| AC-1.5 | the same file, "adds the twin of a wished printing" and "adds a retired twin of a printing an any-printing wish covers" |
| AC-1.6 | the same file, "leaves out the wishes for another type's cards" |
| AC-1.7 | `refresh_wishes_spec.rb`, "counts and writes once a printing that is owned and wished for both ways" (three accounts) |
| AC-1.8 | the same file, "starts a wished printing's history at the next refresh" |
| AC-2.1 | the same file, "stops writing when the wish is removed, and deletes nothing" |
| AC-2.2 | the same file, "reads no wish at off" and "at full" |
| AC-3.1 | `tracked_printings_spec.rb`, "reads only the printing and the card of wishes, in two statements, with no account"; the existing "only the refresh refers to the tracked set" |
| AC-4.1 | `tracked_printings_timing_spec.rb`; lines below |
| AC-4.2 | By reading, below |

The two examples that added a stand-in part under the key `wished` (spec 119 AC-3.9) now add it under `extra`.

### AC-4.2, by reading

- `prices.md`: the scope, glossary (owned, wished, tracked), the two parts, both cross-account reads and what history tells, the retired printing under an any-printing wish, the accepted limit and figures, the finding statement's cost and plan, spec 125 among the sources and in the distillation log. `docs/architecture/README.md` names spec 125 for Prices and for Tenancy and accounts.
- `tenancy-and-accounts.md`: the read of wishes among the cross-account reads and in the jobs that touch tenant data; sources and distillation log.
- `README.md` ("Price history") and `compose.yaml`'s header: `tracked` records owned and wished cards, and history tells who owns or wishes for a card.
- `docs/releasing.md`: a note for spec 125, and spec 119's note says "owns or wishes for". `CLAUDE.md` and `../docs/roadmap.md`: the same coverage.
- `docs/specs/README.md`: spec 125's row, and on spec 119's row the supersession of its decision 6 and FR-3 in part.
- `app/models/prices/refresh.rb`'s class comment says "owned or wished for"; its code is unchanged.

## Timing (AC-4.1)

A measurement, not a gate. 224 sets with collector numbers 1 to 500 filled, one card's 3,991 printings in six languages among them, 115,099 entries in all, one wish for any printing of that card. Load average about 40:

```
tracked set, a wish for any printing: 3991 printings of 115099 in 0.264 s
  finding the card's printings: 13.2 ms, plan ["SEARCH catalog_entries USING INDEX index_catalog_entries_on_kind_and_retired_at (kind=? AND retired_at=?)", "LIST SUBQUERY 1", "SEARCH wishes USING INDEX index_wishes_on_catalog_entry_id (catalog_entry_id=?)", "CREATE BLOOM FILTER"]
  the same statement with no wish: 12.6 ms
  printing records loaded: 35558, at most 12705 in one lookup
```

An earlier run of the same example at a load above 150 took 0.683 s, 69.9 ms of it finding the printings, with the same record counts. The spec's cost table was measured before the build, by a throwaway example that named the card's index.

No Linux run and no memory figure: the records loaded stand for memory, as in spec 119's M5.

## Coverage

The project declares no coverage command. The new code has no conditional branch: each of its two statements is exercised by the examples above.

## Implementation review

**SPEC-ALIGNED** (one read-only review on Opus, high effort, of `8ed52f65..7d9e9466`; it ran nothing). No critical finding. It confirmed the code, the tenancy treatment and that each criterion up to AC-3.1 has a test that would fail if the behaviour broke, and searched the repository for other text the change makes false, finding none.

| Finding | What was done (`5421ea51`) |
|---|---|
| I1, Important: this file was not written, so AC-4.1 and AC-4.2 had no record | Written |
| M1: the cost baseline was taken at a load above 150 and compared with a different read | Re-run at a load about 40; the pre-build figure is named as such |
| M2: "taken by Got it" where the spec says "taken whole" | Fixed in `prices.md` |
| M3: the Tenancy row of the area map lacked spec 125; "the timing example" was ambiguous | Fixed |
| M4: AC-1.1 and AC-1.8 were tested with one price series | Both now declare two and expect a row for each |
| M5: a broken line in `docs/releasing.md` | Rewrapped |

The fixes were not reviewed again. It declined to judge whether the suite passes, the measured figures (re-run above) and the claim that the finding statement reads the catalog with no wish for any printing (measured above), and noted that the privacy exposure, history at `tracked` showing that somebody on the instance wants a card, was accepted at Gate A and is the maintainer's.

## Distillation

2026-12-24: the rules are in `prices.md` and `tenancy-and-accounts.md`, written with the feature (AC-4.2), with their source and distillation log rows; the index row reads Frozen and the spec has its frozen line. No ADR was proposed and no plan was written.
