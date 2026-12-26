# Verification: spec 140

2026-12-26, branch `140-bulk-move-between-collections`. What ran before the push; the pre-push hook's `bin/ci` and
GitHub CI's run are recorded in the pull request.

## Test-first

Each task's examples were run before its code and seen to fail for the planned reason. Three were also seen to fail
against a naive mover: with `insert_all`, "raises rather than lose copies when a destination row conflicts" raised
nothing and the source lot was gone; with the limit checked after the load, "refuses more than the limit without reading
the lots" found the `SELECT "lots".*`; and with the lots read without `not_borrowed`, "leaves borrowed copies behind when
everything is selected" counted and moved 6 copies, not 4. The two statement-count examples failed before the gaining
lots of one total came to share an update. The implementation review's two findings each had an example that failed first:
the page said 2 copies while its digest covered 5, and three totals took 2 updates.

The exceptions, which pass before the change and pin behaviour: the racing-write example of
`spec/models/lot/racing_writes_spec.rb` (`Lot#revise!` and `#remove!` already read the lot again), and the guard
examples of the bulk bar where households don't show, which were checked by mutation.
The two system specs (the browser flow and the touch floor's row) were written after the build, were first run at the push
slot and passed at once: they pin behaviour the request specs had driven.

## Acceptance criteria

`model` is `spec/models/lot/bulk_crossing_spec.rb`, `page` is `spec/requests/bulk_crossings_spec.rb` (its examples carry
their criterion's number), `browser` is `spec/system/bulk_crossing_spec.rb`, `timing` is
`spec/requests/bulk_crossing_timing_spec.rb`.

| Criterion | Examples |
|---|---|
| AC-1.1 to 1.6 | page, under "the action in bulk mode" and "bulk mode where households do not show" |
| AC-2.1 to 2.7 | page, under "the page" |
| AC-3.1 | model "moves the selected lots into the destination place" |
| AC-3.2 | model "adds to the destination lot of the same identity, keeping its id and added time", "gives each destination lot its own total" |
| AC-3.3, 3.4 | model "makes one lot of selected lots that differed only in their place", "keeps lots apart that differ in finish, condition or price paid" |
| AC-3.5 | model "arrives as the one-lot move would" |
| AC-3.6 | model "moves exactly the matching lots under a name and a place filter, exceptions left" |
| AC-3.7 | model "refuses a selection that changed since it was counted"; page "refuses a changed selection, then moves it" |
| AC-3.8 | model "refuses a lot that can no longer be saved", the two "refuses past 9,999" examples; page "refuses a lot over the cap", "refuses a lot that can't be saved" |
| AC-3.9 | model "refuses more than the limit and allows exactly it", "refuses more than the limit without reading the lots"; page "answers a selection over the limit with the sentence and no button"; timing, at the real limit |
| AC-3.10 | model "takes lots out of deck zones and leaves the deck's proxies" |
| AC-3.11, 3.12 | page, under "a move" |
| AC-4.1 to 4.5 | page, under "what points at a moved lot" |
| AC-5.1 to 5.4, 5.6 to 5.8 | page, under "a move", "a refusal of the crossing" (the bulk bar's half of 5.1 in "is refused from a bulk bar drawn before the switch") and "the page" |
| AC-5.5 | model "ignores the other accounts' lot ids among the marks" |
| AC-5.9 | model "rolls both collections back when the source delete fails", "raises rather than lose copies when a destination row conflicts" |
| AC-5.10 | model "leaves borrowed copies behind when everything is selected"; page "moves everything but the borrowed copies", "answers nothing selected when only borrowed copies match" |
| AC-5.11 | model "refuses when copies of a counted lot were borrowed since"; page "refuses copies borrowed after the page opened, then leaves them" |
| AC-6.1 | page "moves from ticks to line with plain form posts"; browser |
| AC-6.2 | browser "fits bulk mode and the move page at 360, 640, 800 and 1280px in both collections"; `small_controls_touch_floor_spec.rb` row 7 |
| AC-6.3 | `spec/support/collection_pages.rb` (`crossing_pages`), `household_wording_spec.rb`, `household_result_lines_spec.rb`, `drawn_for_forms_spec.rb`, `household_privacy_spec.rb` |

At 640px the window's collection is narrower than the 640px at which the bar gives way to its menu (a container query),
so the action is in "More bulk actions" there and in the bar at 800 and 1280px. AC-6.2 allows either.

## Timing (NFR Performance, AC-3.9 at the real limit)

`spec/requests/bulk_crossing_timing_spec.rb` with `SCANNER_TIMING=1`, on an Apple M1, 2026-12-26: 5,000 ticked lots
from 300 places into one place, 1,250 of them merging, 500 number-entry lines and 500 sitting entries pointing at them,
committed. Other worktrees were testing on the machine, so the load average is given with each run.

| Run | Load average (1 minute) | Through the request | Write lock | Statements |
|---|---|---|---|---|
| `6667b98c`, one update for each gaining lot | 17 to 23 | 6,050 ms | 6,035 ms | 1,278 |
| the same, profiled | 23 to 25 | 6,213 ms | 6,136 ms | 1,278 |
| one update for each total, profiled | 18 to 20 | 2,595 ms | 2,583 ms | 30 |
| `4e615463` | 8 | 365 ms | 360 ms | 30 |
| `4e615463`, repeated | 8 to 10 | 1,093 ms | 1,083 ms | 30 |

| `cfe0a675`, the lots gaining copies ending with many different totals | 8 | 931 ms | 921 ms | 30 |
| `cfe0a675`, the same, repeated | 8 to 9 | 1,046 ms | 1,037 ms | 30 |

The first five runs merged every gaining lot to the same total, the best case of the grouped update (the review's finding
I2); one `CASE` update for each 1,000 gaining lots does not depend on the totals, and the last two runs seed the
destination lots with 1 to 50 copies.

The 2-second bar holds at a load of 10 and under, and does not at a load of 17 and over: the profile showed 1.7 s of
processor time in a 6.1 s move before the change and 0.9 s in a 2.6 s move after it, the rest being the wait for a core.
In spec 041's own timing spec, at a load of 23, its move of 5,396 lots took 1,170 ms.

## Runs

| Run | Result |
|---|---|
| `bin/ci checks` at `afc0500b`, with `origin/main` at `045a7f86` merged in | passed: RuboCop 1,234 files, no offences; YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks |
| The three spec files of the fix pass (the mover, the page, the racing writes), at `cfe0a675` | 98 examples, 0 failures |
| Implementers' targeted runs during the build | 65, 216 and 172 examples, 0 failures |
| `spec/requests/bulk_move_timing_spec.rb` (spec 041's move, for calibration), load 23 | 5,396 lots in 1,170 ms, passed |
| The two system spec files, before `8c9f2858` | 26 examples, 0 failures |
| The eight other system spec files that read the bulk bar | 58 examples, 0 failures |
| The mover, the page and the specs `origin/main` changed, at `cb209d12` (with #597 merged in) | 265 examples, 0 failures |

No separate `bin/ci fast` ran (the coordinator, 2026-12-26): the pre-push hook runs the whole suite, and its result is in
the pull request's body.

## Implementation review

SPEC-ALIGNED. A read-only review on Opus, high effort, of `45ab7b68` with the two system specs uncommitted: no critical
finding, 2 important, 5 minor. No coverage tool is configured, so the reviewer enumerated the changed branches by hand;
no criterion was left without a test. It found no path that loses, doubles or leaks a copy across accounts, or that moves
a borrowed one.

| Finding | What was done |
|---|---|
| I1: the page counted and digested in separate reads, so a card added between them would move uncounted | Fixed in `cfe0a675`, test first: one read gives the lots, the copies and the digest |
| I2: the timing measured only the case where every gaining lot ends with one total | Fixed in `cfe0a675`, test first: one update for each 1,000 gaining lots, and the timing spec seeds many totals |
| M1: no example posted a loan location as the destination | Added in `cfe0a675` (model and page): it passed at once, the guard is `find_placeable!` |
| M2: no gating example wrote more than one slice | Added in `cfe0a675`: it passed at once |
| M3: AC-5.1's bulk-bar half had no example of its own | Added in `cfe0a675`: it passed at once |
| M4: `BulkSelection#restart!`'s comment did not name the crossing among its callers | Fixed in `cfe0a675` |
| M5: the refusal's naming order is tested under the default sort only | Deferred |

Its Review Focus verdicts: 1 (copies lost or doubled), 3 (drift from the one-lot move) and 4 (a validation the writer
skips) pass; 2 (moving what the page didn't count) passed at the write with I1's gap, now closed; 5 (the lock held too
long) was partly shown, and is what I2's fix and figures answer.

Deferred: M5, and a send with no `move` field answers 400 before the stamp is judged, as spec 139's page does.

## Distillation

2026-12-26: into `docs/architecture/collection-and-lots.md` (scope, invariants, bulk mode, constants, measured bars,
decisions, sources) and `tenancy-and-accounts.md` (the crossing, the households lane, sources); the specs index rows of
006, 037, 041, 113, 123, 127 and 140; `CLAUDE.md`'s status sentence; the roadmap's #386 line. The design system's two
component documents changed in the build. No ADR: ADR 0038 covers the write. The plan's retirement is owed after the merge.

