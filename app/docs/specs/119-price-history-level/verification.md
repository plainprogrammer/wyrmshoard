# Verification: Feature 119, price history levels

Verified on 2026-12-24 at `99ea15b2` (the code is `38644b72`), in the worktree, on the maintainer's macOS development machine.

## Commands

| Command | Result |
|---|---|
| `bin/ci checks` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`) | exit 0: 2,954 and 2,583 examples in two workers, 0 failures, 1 pending (the process status file is Linux only) |
| `bin/rails runner` in development, once per setting | see "Boot" below |

Run at the push and after it: the full `bin/ci` with the system specs passed in the pre-push hook at `098c801f`, and `bin/upgrade-smoke` from v0.4.0 passed in CI's image job on pull request #556 (6,526 examples, 0 failures, 1 pending); no view changed. (This line was corrected after the merge; it first said neither had run.)

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| AC-1.1, AC-1.2 | `spec/models/prices/history_level_spec.rb`, `.configured_in` |
| AC-1.3 | the same file, `.current` |
| AC-1.4 | the same file, "the initializer"; a real boot below |
| AC-1.5 | `spec/image_publishing_spec.rb` (Compose's key and header). By reading: `README.md`, "Price history", says how to set it under Compose and, for Kamal, to add it under `env: clear:`; the spec lists the two lines under Owed to the Maintainer. The pull request's list is still to be written |
| AC-1.6 | `spec/price_history_reads_spec.rb` |
| AC-2.1, AC-2.2 | `refresh_levels_spec.rb`, "writes current prices and no history at off" (changed, new, unchanged and removed) |
| AC-3.1 | the same, "writes history only for owned printings at tracked, in every series" |
| AC-3.2 | `refresh_catch_up_spec.rb`, "gives a newly owned printing its first row, dated the file" |
| AC-3.3 | `tracked_printings_spec.rb`, "includes each owned printing once"; the AC-3.1 example, with a second account's copy |
| AC-3.4 | `tracked_printings_spec.rb`, "adds the twin"; `refresh_levels_spec.rb`, "writes the history of an owned printing's twin" |
| AC-3.5 | `refresh_levels_spec.rb`, the blank-row example and "counts the changes and removals" |
| AC-3.6 | `tracked_printings_spec.rb`, the proxy and deck-zone examples |
| AC-3.7 | `refresh_levels_spec.rb`, "writes no row for a printing whose last copy was removed" |
| AC-3.8 | `refresh_catch_up_spec.rb`, "gives a printing owned again its row only if the price moved" |
| AC-3.9 | `refresh_levels_spec.rb`, "writes history for a second part's printings and their twins" |
| AC-3.10 | `tracked_printings_spec.rb`, "reads only catalog_entry_id of lots" and "only the refresh refers to the tracked set" |
| AC-3.11 | `refresh_catch_up_spec.rb`, "writes nothing for a card added while the file is read" |
| AC-3.12 | `history_catch_up_spec.rb`, "writes a row only where the latest row disagrees" (keys 8 and 9) |
| AC-4.1 | the refresh specs of 089 and 111, tagged `full`; five of their examples are tagged `off` (the removal walk's touches, the run row's write count, three memory samples), and the write count went from 20 to 21 for the history figures' write; "reads no lot at full" |
| AC-4.2 | `refresh_catch_up_spec.rb`, "writes nothing extra at full where history agrees" |
| AC-5.1 | `refresh_levels_spec.rb`, "keeps earlier rows when the level is lowered" |
| AC-5.2 | `refresh_catch_up_spec.rb`, the three raised-level examples |
| AC-5.3 | the same, "writes nothing while the day's file is already applied" |
| AC-5.4 | the same, "leaves a language not read, a printing the primary lacks and an undeclared series alone" |
| AC-5.5 | the same, "has caught up a run that breaches the removal ceiling" |
| AC-5.6 | the same, the no-quote and cut-short examples |
| AC-5.7 | the same, "leaves one blank row for a newly covered price the file removes" |
| AC-5.8 | `history_catch_up_spec.rb`, "gives a second source's price its own row" |
| AC-6.1 to AC-6.3 | `refresh_levels_spec.rb`, "what the run records"; `price_refresh_run_spec.rb` |
| AC-6.4 | `prices_schema_spec.rb` (up and down), `backup_guards_spec.rb` and `ruby script/upgrade/guard.rb` in the runs above. By reading: `script/upgrade/seeds/next.rb` fills the three columns. `bin/upgrade-smoke` is CI's, not yet run |
| AC-6.5 | `refresh_catch_up_spec.rb`, "catches up in short transactions and touches the run at each slice" |
| AC-6.6 | `spec/price_source_core_spec.rb` |
| AC-6.7 | `refresh_timing_spec.rb`; lines below |
| AC-6.8 | By reading: `prices.md`, `tenancy-and-accounts.md`, `release-and-deploy.md`, `README.md`, `docs/releasing.md`, `docs/specs/README.md`, `CLAUDE.md`, `../docs/roadmap.md`; `prices.md` states that a gap between rows is not evidence the price held |

## Boot

Spec decision 4 leaves the order of a real boot to reading: `config/initializers/hosted.rb` sorts before `price_history.rb` and both use `after_initialize`. Real development boots agree:

| Environment | Result |
|---|---|
| the variable empty | `tracked`; the log says `tracked (default)` |
| ` Full ` | `full`; `full (set)` |
| `some` | the boot fails: not a price history level, use one of off, tracked, full |
| hosted, `tracked` | the boot fails: not allowed on a hosted instance |
| hosted, unset | `full`; `full (default)` |

## Timing (AC-6.7)

A measurement, not a gate. 110,000 English and 1,000 Japanese cards, 276,000 quotes, 10,000 owned printings at tracked (1,000 of them Japanese, so 11,000 tracked), one set. The machine's 1-minute load was between 6 and 13, so the levels' times rank nothing. Memory figures are nil on macOS.

The committed example, first run:

```
before: 15:14  up 26 days, 13:39, 25 users, load averages: 6.36 11.68 14.80
price refresh, first run at full: {"quotes_seen" => 276000, "unchanged" => 0, "repriced" => 0, "added" => 276000, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.002280999906361103, "processing_seconds" => 25.358226000331342, "file_bytes" => 2047530, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 11985112, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 276000, "history_level" => "full", "history_rows" => 276000, "tracked_printings" => nil}
price refresh, typical day at full: {"quotes_seen" => 276000, "unchanged" => 257666, "repriced" => 18334, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.0027809999883174896, "processing_seconds" => 13.997491999994963, "file_bytes" => 2106095, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19359912, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 294334, "history_level" => "full", "history_rows" => 18334, "tracked_printings" => nil}
price refresh, typical day at tracked: {"quotes_seen" => 276000, "unchanged" => 257666, "repriced" => 18334, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.004420999903231859, "processing_seconds" => 15.829057999886572, "file_bytes" => 2104006, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19359912, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 296001, "history_level" => "tracked", "history_rows" => 1667, "tracked_printings" => 11000}
price refresh, typical day at off: {"quotes_seen" => 276000, "unchanged" => 257667, "repriced" => 18333, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.002525999676436186, "processing_seconds" => 9.864378000143915, "file_bytes" => 2109407, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19372272, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 296001, "history_level" => "off", "history_rows" => 0, "tracked_printings" => nil}
1 example, 0 failures
exit: 0
after: 15:15  up 26 days, 13:40, 25 users, load averages: 12.90 12.41 14.76
```

The same, repeated:

```
before: 15:15  up 26 days, 13:41, 25 users, load averages: 11.94 12.22 14.66
price refresh, first run at full: {"quotes_seen" => 276000, "unchanged" => 0, "repriced" => 0, "added" => 276000, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.004668000154197216, "processing_seconds" => 18.95578100020066, "file_bytes" => 2047530, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 11985112, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 276000, "history_level" => "full", "history_rows" => 276000, "tracked_printings" => nil}
price refresh, typical day at full: {"quotes_seen" => 276000, "unchanged" => 257666, "repriced" => 18334, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.002435999922454357, "processing_seconds" => 9.334373999852687, "file_bytes" => 2106095, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19359912, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 294334, "history_level" => "full", "history_rows" => 18334, "tracked_printings" => nil}
price refresh, typical day at tracked: {"quotes_seen" => 276000, "unchanged" => 257666, "repriced" => 18334, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.002080999780446291, "processing_seconds" => 7.12995700025931, "file_bytes" => 2104006, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19359912, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 296001, "history_level" => "tracked", "history_rows" => 1667, "tracked_printings" => 11000}
price refresh, typical day at off: {"quotes_seen" => 276000, "unchanged" => 257667, "repriced" => 18333, "added" => 0, "removed" => 0, "removals_withheld" => 0, "unknown_printings" => 0, "malformed" => 0, "download_seconds" => 0.0018759998492896557, "processing_seconds" => 6.2818440003320575, "file_bytes" => 2109407, "lines_read" => 111000, "printings_matched" => 111000, "removal_candidates" => 276000, "start_memory_bytes" => nil, "peak_memory_bytes" => nil, "database_bytes" => 19296256, "page_size" => 4096, "wal_bytes" => 19372272, "free_pages" => 0, "current_price_rows" => 276000, "price_change_rows" => 296001, "history_level" => "off", "history_rows" => 0, "tracked_printings" => nil}
1 example, 0 failures
exit: 0
after: 15:16  up 26 days, 13:42, 25 users, load averages: 13.22 12.16 14.45
```

## Implementation review

SPEC-ALIGNED: 0 Critical, 1 Important (fixed), 7 Minor.

A read-only review on Opus at high effort, of `59894c69..2e4a4726`, by reading only: it ran no tests. It found no path
that loses, duplicates, rewrites or misdates a history row, and every Review Focus entry holds.

**Minor.** The coordinator chose on 2026-12-24 to fix M1 to M4 (tests only) and to accept M5.

**Important, fixed.** I1: the README told a Kamal operator to add the value unquoted, and YAML reads `off` as `false`,
which the app refuses at boot. The README, the spec's owed lines (1.0.2) and `release-and-deploy.md` now quote it.
`YAML.load("A: off")` gives `false`, and `"off"` quoted.

| Minor | What | State |
|---|---|---|
| M1 | No refresh-level example catches up more than one series | Fixed: an example catches up two series. It fails when only the first is passed |
| M2 | At `tracked`, catching up would hide a missing change row; the cut-short examples run at `full` only | Fixed: the cut-short example runs at `tracked` too. It fails there when a change writes no row |
| M3 | The "only the refresh" guard reads `app/**/*.rb`, not templates | Fixed: the guard reads `.erb` too. It fails for a view naming the set |
| M4 | No example for a busy primary while the tracked set is read, a retry at another level, or a slice that raises partway | Fixed: three examples (a slice failing partway and the rerun, a retry at another level, a busy primary). Each fails for the matching break |
| M5 | The twin lookup's sets-by-numbers product isn't bounded by the slice, and the timing example has one set | Accepted limit, written into `prices.md` |
| M6 | The comment of `PriceChange` didn't say how a row is dated or that rows exist only for covered printings | Fixed |
| M7 | This record named three retagged examples; there are five, and a write count changed | Fixed above |

## Distillation

2026-12-24. [`prices.md`](../../architecture/prices.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md)
and [`release-and-deploy.md`](../../architecture/release-and-deploy.md) were written in the implementation (task T9) and
after its review, and each has spec 119's row in its distillation log. The areas' index names spec 119; the specs index
marks the spec frozen, its plan's retirement owed after the merge, and its supersessions of specs 089 and 111 in both
directions. No ADR is proposed, and `CLAUDE.md`'s prices sentence already points to the area doc. No other plan was owed
a retirement. The spec was frozen while its decisions 1 and 2 and decision 5's timing awaited the maintainer, who
ruled on 2026-12-24 as built.
