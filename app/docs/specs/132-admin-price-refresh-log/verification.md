# Verification: An Admin Reads the Price Refresh Log (spec 132)

Run on 2026-12-25 on the development Mac, from `app/`, on the branch `132-admin-price-refresh-log` with `main` at
eb36d0e5 (spec 127) merged.

## Commands

| Command | At | Result |
|---|---|---|
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (baseline, before any code) | 0e817f96 | exit 0; 6,530 examples, 0 failures |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | 2c6f2baf | exit 0; 6,568 examples (3,210 and 3,358), 0 failures, 1 pending (`Prices::ProcessMemory`, which needs Linux) |
| `bin/ci checks` | 2c6f2baf | exit 0; Brakeman 0 warnings, the comment ratchet and the licence check among its steps |
| `bin/rspec spec/system/admin_price_refreshes_spec.rb` | 6023ec5b | 3 examples, 0 failures |
| `bin/rspec spec/system/small_controls_touch_floor_spec.rb` | 6023ec5b | 24 examples, 0 failures |
| `bin/rspec spec/system/narrow_admin_pages_spec.rb` | 6023ec5b | 3 examples, 0 failures |
| `bin/rspec spec/system/admin_price_refreshes_spec.rb spec/design_system_files_spec.rb spec/design_system_tokens_spec.rb` | a54295e8 | 45 examples, 0 failures |

The whole system suite wasn't run here: `bin/ci fast` leaves `spec/system/` out. The push hook's full `bin/ci` and
GitHub's run are recorded in the pull request.

## In a browser

The narrow-frame example can fail: with the page's CSS block removed, both it (360px and 375px) and the 44px example
failed; the file was then restored byte for byte. Screenshots at 1280px and in a 390px frame, light and dark, with a
finished, a failed (details open), a skipped and a running run and a line of missed days, were read by eye: the layout
is right in all four. On a wide screen a long technical detail breaks inside a word, which is the design system's
`Details` rule.

## Implementation review

SPEC-ALIGNED. Opus, high effort, read-only, of 04a244eb against eb36d0e5 (2026-12-25): every acceptance criterion
(AC-1.1 to AC-4.3) and both requirements hold in the code, each pinned by a test that would fail without it; AC-1.9's
guard had gaps (M2). No Critical finding, one Important, seven Minor. The reviewer ran nothing.

| Finding | Fate |
|---|---|
| **I1** (Important): the link "Failed jobs" was one line high on a coarse pointer, under the design system's 44px | Fixed in a54295e8, test first: the example failed on the missing rule with both targets under 44px, then 45 examples, 0 failures |
| **M1**: after a clock is moved back by days, a missed-days line can name days that have runs, between rows too | Code unchanged: the criteria are worded as built. Stated in `prices.md` |
| **M2**: the AC-1.9 guard misses `\|\|=` and counts a two-key literal as one, and its comment says "any of the ways" | Fixed: the guard wants one write of the registry, by one literal key, with samples it must fail |
| **M3**: the failed job may also never have been under Failed (a retry waits under Scheduled; an interrupted run may have none) | `prices.md` says so; the view's comment is left as it is |
| **M4**: the 30 disclosures share the accessible name "Run details" | Fixed: each adds its run's start to the second, visually hidden |
| **M5**: two unclear sentences in `prices.md` | Reworded |
| **M6**: the area index's Prices row omits spec 132 | Added |
| **M7**: "queues no job" (FR-1) has no assertion of its own | Fixed: an assertion, seen to fail with a temporary enqueue in the controller |

The coordinator approved fixing M2, M4 and M7 after the review, test first, with no second review round: the new
examples for M2 and M4 failed, then `bin/rspec` of the request spec, the core guard, the page's system spec and the two
design-system specs ran 71 examples, 0 failures.

Changed branches the reviewer found without a test, by hand (the project declares no coverage command): a source row
with no run on the page itself; the page with no registered source (tested on the model); one of `free_pages` and
`page_size` without the other (a run records both or neither); `FailureReason` raising for a type with no catalog source
(no shipped build reaches it).

## Distillation

2026-12-25, before the merge. `prices.md` has what an admin reads of the runs (its section "What an admin reads", the
daily-failure section, the reason nothing is discarded, the constant, Sources and a distillation log row), with M1, M3
and M5 of the review written into it; `tenancy-and-accounts.md` names the new admin link; the area index's Prices row
names spec 132 (M6). `CLAUDE.md` points to `prices.md`. The specs index reads Frozen, retirement owed, and supersedes
nothing. No ADR.
