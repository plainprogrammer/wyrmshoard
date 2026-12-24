# Verification: spec 111 (each price refresh records what it cost and how large the database is)

Spec: [`spec.md`](spec.md) v1.0.1. Issue [#366](https://github.com/plainprogrammer/wyrmshoard/issues/366).

## Criteria

Example files are named short: `measurements` is `spec/models/prices/refresh_measurements_spec.rb`, `end to end` is
`spec/models/prices/refresh_end_to_end_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 | `measurements`, "records the durations and the downloaded file's size"; `end to end`, over the real sources |
| AC-1.2 | `measurements`, "counts each matched printing once across series and batches" |
| AC-1.3 | `spec/models/mtg/scryfall/price_quotes_spec.rb`, "#lines_read"; `end to end`, "counts the lines of a real file and sizes it". The second tests behaviour already built, so it passed on arrival; it failed (4 lines for 5) with the count broken on purpose |
| AC-1.4 | `measurements`, the line count of a source with and without one, and the three bad answers; `spec/models/prices/run_measurements_spec.rb`, a count of 0 |
| AC-1.5 | `measurements`, the four "removal candidates" examples |
| AC-1.6 | `measurements`, the runs skipped or failed before the download, and the older file |
| AC-1.7 | `measurements`, the download that raises and the file cut short; `run_measurements_spec.rb`, a timed block that raises |
| AC-1.8 | `measurements`, the download on the row before the first batch, the interrupted run and the removal walk's progress writes |
| AC-2.1 | `spec/models/prices/database_size_spec.rb`; `measurements`, "records the sizes after the run's writes"; `end to end`, the contract example |
| AC-2.2 | `measurements`, "records the sizes of a skipped run and a failed one" |
| AC-2.3 | `spec/models/price_refresh_run_spec.rb` and `measurements`, the `already running` and `interrupted` runs |
| AC-2.4 | `measurements`, "leaves the status, counts and original error as they were"; `run_measurements_spec.rb` |
| AC-2.5 | `measurements`, "reads the sizes outside any price transaction and off the primary" |
| AC-3.1 | `measurements`, the start and largest sample, with the largest at the start, at a batch and at a removal slice; `spec/models/prices/process_memory_spec.rb` |
| AC-3.2 | `measurements` and `process_memory_spec.rb`, no status file, no resident line, a report that raises |
| AC-4.1 | `spec/prices_schema_spec.rb`, "with spec 111's migration": a run row of spec 089's shape keeps nil measurements, and the migration reverses without losing a row |
| AC-4.2 | `spec/prices_schema_spec.rb` (migrations and structure file define the same tables, `WITHOUT ROWID` holds); `spec/backup_guards_spec.rb` in `bin/ci fast` and `ruby script/upgrade/guard.rb` in `bin/ci checks`. `bin/upgrade-smoke` is CI's image job (owed until the pull request's run) |
| AC-4.3 | Read: the lines this branch adds to `docs/architecture/prices.md` (scope, glossary, contract, invariants, "What a run measures", "Figures read from the rows", constants, accepted limits, Sources), spec 111's row in `docs/specs/README.md`, the prices sentence of `CLAUDE.md`, and the comments of the contract, `PriceRefreshRun` and `MAX_REMOVED_SHARE`. `grep` finds no `#366` in `app`, `lib`, `script` or `db`, and `CLAUDE.md` names it only as the source of what a run records |
| FR-1 | `measurements`, "adds no write of the run row"; AC-2.4 and AC-2.5 above; `spec/price_source_core_spec.rb` and `spec/prices_core_spec.rb` for the names |
| FR-2 | Read: `db/prices_migrate/20261224100001_add_price_refresh_run_measurements.rb` adds 14 columns and nothing else; AC-4.1 and AC-4.2 |

## The timing example (spec 089 AC-5.6)

`SCANNER_TIMING=1 bin/rspec spec/models/prices/refresh_timing_spec.rb`, 110,000 cards and 275,000 quotes, the download
stubbed, on the macOS development machine, 2026-12-24:

| Run | Under load (about 12 on 8 cores) | Again, load about 6 |
|---|---|---|
| First run, `processing_seconds` | 25.2 | 15.3 |
| Typical day, `processing_seconds` | 11.4 | 6.5 |

`file_bytes` was 2,029,445 and 2,087,737, `lines_read` 110,000. Memory is nil on macOS. The example runs inside the test's
transaction, so its size figures, `wal_bytes` above all, are not what an instance would show and aren't quoted here.

## A real memory figure

Every local run is on macOS, which has no `/proc/self/status`. To see that no example depends on that, the default path was
pointed at a file with `VmRSS: 204800 kB` for one run of every spec that names the refresh, the job or the run model, then
restored: 0 failures. CI's Linux runners read the real file.

## Deviations

- The record has 14 columns. Three are past the issue's text, accepted by the coordinator at Gate A:
  `removal_candidates`, `start_memory_bytes` and `page_size`.
- The source contract gained the optional `#lines_read`, which supersedes spec 085 decision 1's list (routing answer of the
  coordinator, 2026-12-24).
- The spec's second review round found one major and three minor points; they were fixed with the reviewer's suggestions and
  not reviewed again (the run's limit of two rounds).
- The timing example prints two lines, one per run, and reads the run `call` returns.
- One line outside the plan's files: the stale comment of `app/models/prices_record.rb`.
- While exploring before the spec, one shell command included an `ls` of `storage/`, which the permissions refused. Nothing
  under it was read, and the command was not retried in another form.

## Test runs

In this worktree:

- `bin/ci checks` at `9b23927a`: exit 0 (RuboCop 981 files with no offence, YARD, the comment ratchet, Brakeman, the audits,
  the licence and old-name checks, the upgrade guard).
- `bin/ci fast` at `2ffca8de`, after the review's fix: 5,253 examples (1,329, 1,212, 1,376 and 1,336 in four workers),
  0 failures, seed 53470.
- `bin/ci checks` and `bin/ci fast` again after the deferrals' fixes: exit 0, and 5,255 examples (1,329, 1,213, 1,377 and
  1,336), 0 failures, seed 46627.
- System specs: not run here. They run in the full `bin/ci` at the push and in CI.

## Implementation review

SPEC-ALIGNED: 0 Critical, 1 Important (fixed), 7 Minor.

A read-only review on Opus at high effort, of `8221b4c5..44a296b0`, by reading only: it ran no tests.

**Important, fixed.** I1: no example had the starting memory sample as the largest, although this record said one did, so a
`memory_at_start` that skipped the peak would have passed. A case was added (`2ffca8de`); it passed on arrival and failed
with the peak skipped.

**Minor.** The coordinator chose on 2026-12-24 to fix M3, M4 and M6 and to accept M5 and M7 as limits.

| Finding | What | State |
|---|---|---|
| M1 | This record said `grep` found no `#366` in `CLAUDE.md` | The statement is corrected above |
| M2 | The index row's Plan column says `none` although there is a plan | Fixed by the distillation step (below) |
| M3 | No example ties `wal_bytes` to the connection's real database file | Fixed after the review: an example ties the size to the database the connection opened. It failed with the wrong field |
| M4 | No example asserts a figure from the default memory path on Linux | Fixed after the review: an example reads the default path where Linux has it (skipped on macOS). Run against a stand-in file, it failed with a typo in the path |
| M5 | A defective source's `#lines_read` (a `NotImplementedError`, or an Integer past 8 bytes) can still leave a run `running`. Scryfall's can do neither | Accepted limit, written into `prices.md` |
| M6 | The formula for the share of candidates absent, trusted or not, read from one run, undercounts when an earlier run of the file removed some and then failed. The spec and `prices.md` share the wording | Fixed after the review: spec 1.0.1 and `prices.md` say how to read such a file |
| M7 | A `#lines_read` that raises on the closing read replaces a count already stored with nil. That is what AC-1.4 says, against decision 1's "once taken stays" | Accepted limit, written into `prices.md` |

The reviewer enumerated the changed branches by hand (the project has no coverage tool) and found three with no example: the
starting sample the largest (I1, now covered), a nil memory sample after a good one, and a database with no `main` entry,
which an open connection can't produce.

## Distillation

2026-12-24. [`prices.md`](../../architecture/prices.md) was written in the implementation (task T6) and now has spec 111's row
in its distillation log; the areas' index names spec 111; the specs index marks the spec frozen, its plan's retirement owed
after the merge, and its supersession of spec 085 decision 1's list in both directions. No other area doc is affected, no
ADR is proposed, and `CLAUDE.md`'s prices sentence already points to the area doc.
