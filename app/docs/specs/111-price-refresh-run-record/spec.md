# Feature 111: Each Price Refresh Records What It Cost and How Large the Database Is

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-24, after two read-only review rounds on Fable)
**Version:** 1.0.1
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `111-price-refresh-run-record`
**Plan:** retired in `4f62ed21f3bd9e379d9e3536df5b9d5b7a00e42d`; read it with `git show 4f62ed21f3bd9e379d9e3536df5b9d5b7a00e42d^:./docs/specs/111-price-refresh-run-record/plan.md`
**Issue:** [#366](https://github.com/plainprogrammer/wyrmshoard/issues/366)
**Builds on:** [`prices.md`](../../architecture/prices.md), [spec 089](../089-daily-price-refresh/spec.md) (the run record and what it counts, decision 2), [spec 085](../085-price-source-contract/spec.md) (the price source contract)
**Supersedes:** spec 085 decision 1's list of what a price source provides, by adding the optional `#lines_read` (decision 4)
**Frozen:** the current rules are in [`prices.md`](../../architecture/prices.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

The daily price refresh records what it did to rows (spec 089), but not what that cost or how large the prices database became. The share of prices that change each day, and how fast history grows, are estimates (about 0.3 to 0.6 GB a year for full history) until real runs record them. They are what the history levels (#368) and the operator's cost documentation (#370) need, and what should set `MAX_REMOVED_SHARE`.

## Goals

- Every run of the price refresh leaves, on its own row, the time it spent, the size of what it read and the size of the prices database afterwards.
- The share of prices that change with each file, and the share that disappears, can be worked out from the rows alone.
- Measuring never changes what a run writes, how it ends or what the job does next.

## Non-Goals

- The page that reads the records (#367), the history levels (#368) and the cost documentation (#370).
- The catalog refresh (ruled 2026-11-13, roadmap).
- Changing `MAX_REMOVED_SHARE`. It needs records from real use; this spec records the figure it lacks (decision 3), and [#542](https://github.com/plainprogrammer/wyrmshoard/issues/542) sets it from them.
- A status guard on `PriceRefreshRun#progress!` and `#finish!` (spec 089's first accepted limit; decision 6).
- Any change to what the refresh writes, its guards, its errors' table, its job or its schedule.
- A new environment variable.

## Users and Context

**Primary users:** the maintainer, measuring growth on the beta instance. Until #367 the rows are read with `bin/rails runner`.
**Secondary users:** an operator, and the later issues that read the records (#367, #368, #370). A collector sees nothing.
**Usage context:** the daily `Prices::RefreshJob`. No request calls any of this.
**Vocabulary:** *run*, *quote*, *series*, *candidate* and *withheld* are as in [`prices.md`](../../architecture/prices.md). A *measurement* is a column this spec adds. A run is *closed by its own process* when that process writes its final status (`finished`, `failed`, or `skipped` for any reason but `already running`).

## Decisions

1. **Measurements are nullable columns on `price_refresh_runs`, and nil means "not measured".** No default: a run from before this change, or one that never reached the point of measuring, must not read as 0. **A measurement once taken stays on the row however the run ends; one not reached is nil.** This one rule covers every skip and failure.
2. **Nothing that can be added up gets a column.** Rows written to history are `repriced + added + removed` (spec 089 decision 2). Rows written to current prices are `repriced + added`, and `removed` rows are deleted from it. Prices seen, unchanged, changed, newly priced, removed and unknown ids skipped are the existing `quotes_seen`, `unchanged`, `repriced`, `added`, `removed` and `unknown_printings`.
3. **The removal walk's count of candidates is recorded** (`removal_candidates`). The issue doesn't list it, but without it the share of prices that disappear, which is what should set `MAX_REMOVED_SHARE`, can only be estimated: the table also holds rows that are not candidates.
4. **A source reports its own line count, optionally** (coordinator, 2026-12-24). A line is a fact of a file's format, which only the source knows. `Prices::Sources` gains the optional instance method `#lines_read`. A source that can't count lines doesn't define it, and the run records nil.
5. **Memory is sampled, and recorded twice: at the start of applying the file and at its largest.** It is read from the process's own status where the system offers one (Linux, so the published image) and is nil elsewhere. The figure is the whole process's resident memory: jobs share one long-running process, which seldom gives memory back, so the peak alone depends on what ran before. The difference of the two is the run's own growth. The system's high-water mark was not chosen: it covers the life of the process.
6. **Spec 089's other accepted limits stand.** No status guard is added to `#progress!` or `#finish!`: the issue's comment says to close it if the run records ever show it. They show it as a run `finished` with the error `interrupted`, or a `failed` `interrupted` run whose `updated_at` is later than its `finished_at` by more than a few seconds (a late progress write comes from a process stalled for minutes; the two times of any closing differ by microseconds). The memory the run holds is now measured (decision 5).
7. **Every run closed by its own process records the database's size**, skipped and failed runs too: the issue asks it of every refresh. A run recorded `already running` doesn't (another run is writing), and a run closed as `interrupted` can't.
8. **The database's size is its pages, not its file.** In write-ahead logging the main file lags behind committed pages until a checkpoint, so day-to-day file sizes would mostly show checkpoint timing. `database_bytes` is the page count times the page size as the connection sees them, which is the size the file has once checkpointed, and agrees with `free_pages`. The log's file size is recorded beside it.

## User Stories

### Story 1: A run records what it cost

**As** the maintainer **I want** each run to record its time and the size of what it read **So that** I know what a day's refresh costs

**Acceptance criteria:**

- [ ] **AC-1.1** Given a file that is applied When the run finishes Then it has `download_seconds` of 0 or more, `processing_seconds` above 0, and `file_bytes` equal to the downloaded file's size on disk, beside the counts of spec 089.
- [ ] **AC-1.2** Given a file with quotes in several series for two printings the catalog has, a quote for one it lacks, and one of the known printings repeated in a later batch When the run finishes Then `printings_matched` is 2 and `unknown_printings` is 1.
- [ ] **AC-1.3** Given the Scryfall source and a file whose lines include a blank one, one that isn't JSON, a card in a language not read and a card with no price When the run finishes Then `lines_read` is the number of all lines in the file.
- [ ] **AC-1.4** Given a price source without `#lines_read`, or one whose `#lines_read` answers nil When a file is applied Then `lines_read` is nil, nothing is logged about it, and everything else is as for any other source; and Given one whose `#lines_read` raises or answers anything but an Integer of 0 or more Then `lines_read` is nil, one warning is logged, and the run ends as it would have.
- [ ] **AC-1.5** Given current prices that include one in a language not read, one of a series not declared and one of a printing the primary lacks When the removal walk ends Then `removal_candidates` counts the candidates only, whether or not any is absent; Given a ceiling breach Then the failed run has `removal_candidates`; and Given a file with no quote (`no valid quotes`), where no walk runs, Then it is nil.
- [ ] **AC-1.6** Given a run skipped before the download (no printing of the type, already applied), or one that fails before it (the catalog source can't name the current version) Then every column of this spec that describes the file or the apply is nil; and Given a run skipped after it (an older file) Then `download_seconds` and `file_bytes` are recorded and the rest of those are nil.
- [ ] **AC-1.7** Given a download that raises When the run fails Then `download_seconds` is recorded and `file_bytes` and `processing_seconds` are nil; and Given a file cut short When the run fails Then `download_seconds`, `file_bytes`, `processing_seconds`, `lines_read` and `printings_matched` hold what was measured up to the failure.
- [ ] **AC-1.8** Given a run that is applying a file When the download ends Then `download_seconds` and `file_bytes` are on the row; and When it records its progress at a batch or a removal slice Then `lines_read`, `printings_matched`, the two memory figures and, once the walk has counted them, `removal_candidates` are on it too, so a run later closed as `interrupted` keeps them.

### Story 2: A run records how large the prices database is

**As** the maintainer **I want** the database's size after each run **So that** I can see how fast it grows

**Acceptance criteria:**

- [ ] **AC-2.1** Given a run that applied a file with changes and removals When it finishes Then `page_size` is the prices database's page size, `database_bytes` its page count times that, `free_pages` its count of free pages, `wal_bytes` the size of its write-ahead log's file (0 when there is none), and `current_price_rows` and `price_change_rows` the rows of the two tables after the run's writes.
- [ ] **AC-2.2** Given a run that is skipped for a reason other than `already running`, or that fails after it was opened When it closes Then those six are recorded.
- [ ] **AC-2.3** Given a run recorded as skipped `already running`, or one closed as `interrupted` by a later run Then those six are nil.
- [ ] **AC-2.4** Given reading the sizes raises When the run closes Then its status, error and counts are what they would have been, the six are nil, one warning is logged, and for a failed run the original error is the one raised to the job.
- [ ] **AC-2.5** Given a run that is closing When it reads the sizes Then none of those reading statements runs inside a savepoint of the prices connection (spec 089 AC-4.4's method) and none runs on the primary's.

### Story 3: A run records its memory

**As** the maintainer **I want** the memory a run needed **So that** I know what a small host must have

**Acceptance criteria:**

- [ ] **AC-3.1** Given a status report that answers a series of figures When a file is applied Then `start_memory_bytes` is the figure sampled before the first quote is read and `peak_memory_bytes` the largest sampled, both in bytes, with a sample at least at each batch and each removal slice.
- [ ] **AC-3.2** Given a system with no status report, or a report with no such figure When a file is applied Then both are nil, nothing is logged, and the run is otherwise unaffected.

### Story 4: The records survive an upgrade

**As** an operator **I want** the new columns added in place **So that** an upgrade loses nothing

**Acceptance criteria:**

- [ ] **AC-4.1** Given a prices database with run rows of spec 089's shape When it is migrated Then every row is kept with nil measurements; and the migration reverses without losing a row.
- [ ] **AC-4.2** Given the migration When the prices database is built from the migrations and from `db/prices_structure.sql` Then both have the same columns, and `current_prices` and `price_changes` are still `WITHOUT ROWID`; `spec/backup_guards_spec.rb` and `ruby script/upgrade/guard.rb` pass, and `bin/upgrade-smoke` passes in CI's image job.
- [ ] **AC-4.3** Given `prices.md` (its scope, glossary, invariants, named constants and accepted limits), the comments of the contract, `PriceRefreshRun`, `MAX_REMOVED_SHARE` and the refresh's timing example, `docs/specs/README.md` and `CLAUDE.md` When read Then none still says the measurements are to come, and they say what is measured, how each figure is defined and the formulas of Design and Contracts, with their sources (verified by reading, recorded in `verification.md`).

## Functional Requirements

### FR-1: Measuring

**Must:**
- Record the measurements of Design and Contracts on the run's row, by the rules of the stories.
- Measure the two durations with a clock that doesn't jump with the system's time.
- Carry the measurements on writes of the run row the refresh already makes: measuring adds no write. The sizes are read before the closing write and stored by it, so nothing writes a row after it closes.

**Must not:**
- Change the status, error, counts or price rows a run would otherwise produce, or what the job retries.
- Hold a price transaction open while measuring, read the primary for a measurement, or join the two files.
- Name a collectible, source or marketplace in a core file, comments included.

### FR-2: The schema change

**Must:** add the columns with a new migration in `db/prices_migrate/` (never an edit of a released one) and update `db/prices_structure.sql`.

**Must not:** rebuild `current_prices` or `price_changes`, or add an index.

## Design and Contracts

### Data Model

All on `price_refresh_runs`, nullable, with no default.

| Column | Type | Meaning |
|---|---|---|
| `download_seconds` | float | Time in the catalog source's `#download` call, and nothing else. Near 0 when the file was already on disk, which is the only sign of that |
| `processing_seconds` | float | Time applying the file: reading it, judging, writing and the removal walk |
| `file_bytes` | integer | The size on disk (compressed, as stored) of the file the run used, downloaded or already there. nil, with no warning, when the path is missing or not a regular file |
| `lines_read` | integer | The source's `#lines_read` |
| `printings_matched` | integer | Distinct printings of the catalog for which the file yielded at least one quote. A known printing with no readable price is not in it |
| `removal_candidates` | integer | Candidate current prices counted by the removal walk (spec 089 decision 4). The walk runs after the run's own additions, so they are in it |
| `start_memory_bytes` | integer | The process's resident memory when applying began (decision 5) |
| `peak_memory_bytes` | integer | The largest sampled while applying. It includes the process's other jobs and the database pages it has mapped, so it is an upper bound on the run's own |
| `database_bytes` | integer | The prices database's page count times its page size |
| `page_size` | integer | Bytes a page |
| `wal_bytes` | integer | The size of the write-ahead log's file. The file is reused, so this is its high-water mark since it was last truncated, not what the run wrote |
| `free_pages` | integer | The database's free pages |
| `current_price_rows` | integer | Rows of `current_prices` |
| `price_change_rows` | integer | Rows of `price_changes` |

**Time not in a column.** `finished_at - started_at` is the run's whole time by the system's clock. It is more than the two durations: the request for the current version, reading the file's date, the checks before applying and reading the sizes (whose table counts grow with history) are in neither.

**Figures read from the rows** (decision 2):

- history rows written: `repriced + added + removed`
- current price rows written: `repriced + added`; rows deleted: `removed`. History is net: a second file of one day replaces that day's row
- **share of prices that changed with a file.** A run *read the whole file* when it is `finished`, or `failed` with `removal_candidates` (a ceiling breach, or a failure during the removals). The file's runs are those of one `source_version` and `languages`, `failed` and `finished`; the share is the sum of their `repriced`, divided by (`quotes_seen` of the latest of them that read the whole file, less the sum of their `added`). Summing matters: a run that failed partway leaves changes that its retry counts as `unchanged`. A failed run whose file was never read whole (a cut-short file, or a kill followed by another version or language set) is added to the file of the next run of the source, by `id`, that read the whole file, and that share covers both. A run killed partway can be one batch short. The share is against the previous file that was read, so after a missed day it covers more than a day (`run_on` says how many), and prices of a language read again after being dropped cover the whole time they were not read
- **the two shares of disappearing prices** are read from one run, the latest of a file's runs that read the whole file:
  - share the ceiling compares: `removed / removal_candidates` of a `finished` run; a breach's `error` gives its own two numbers. For the file's share, when an earlier run removed some before failing, sum `removed` over the file's runs and divide by the `removal_candidates` of the earliest of them that read the whole file
  - share of candidates absent from the file, trusted or not: `(removed + removals_withheld) / removal_candidates`. A price withheld is counted again by each later run that finds it absent. For the file's share, when an earlier run removed some before failing, sum `removed` over the file's runs, add the latest whole-read run's `removals_withheld`, and divide by the `removal_candidates` of the earliest of them that read the whole file
- neither share is defined when `removal_candidates` is nil or 0

### Interface Contracts

**`Prices::Sources`, one optional instance method** (the comment in `app/models/prices/sources.rb` is its definition; `verify!` doesn't require it):

- `#lines_read`: the number of lines of the file that the current or last `#each_quote` call of this instance has read, counting every line: blank, filtered out and unreadable ones too. A line is counted when it is read, before anything of it is yielded. It starts again from 0 with each call, so an instance serves one file at a time. nil before any call. It may be asked while `#each_quote` is running and after it raised. A source whose file is not read line by line, or that can't count, does not define it or answers nil: the run then records nil, which means "not counted", never 0.

The Scryfall source defines it. Its quotes and their order don't change.

**The memory figure:** the `VmRSS` line of `/proc/self/status`, in kB, times 1024. The suite can give the refresh another report.

**Warnings:** one per run and measurement that failed unexpectedly, starting `prices.refresh could not measure`. A system with no status report and a source with no `#lines_read` are not failures.

## Non-Functional Requirements

### Performance

- Beside what spec 089's run does, a run counts lines, holds the ids of the printings matched (a few MB for 110,000), reads one small system file per batch and removal slice and, once at its close, counts the rows of the two large tables.
- Counting a table's rows reads the whole table, and `price_changes` grows with history: at a few hundred MB it takes seconds. That is accepted for a job that runs once a day in the background. It reads, so it doesn't hold writers back.
- The timing example of spec 089 AC-5.6 reports the run's own recorded measurements.

### Security

Instance-level figures about a global database. No account data, nothing from a request, nothing in the export. No new request surface.

### Reliability

The job stays safe to run twice. A measurement that can't be taken is nil; it is never an error of the run (AC-1.4, AC-2.4, AC-3.2).

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The downloaded file is gone when its size is read | `file_bytes` is nil, with no warning; the run goes on. An error raised while reading the size is nil and one warning |
| The database is busy or the disk fails while the sizes are read | The six are nil, a warning is logged, the run closes as it would have (AC-2.4) |
| The process is killed mid-run | The row keeps what was last written (AC-1.8); `processing_seconds` and the sizes stay nil |
| The system has no process status file | Both memory figures are nil |

## Open Questions

None.

## Out of Scope (Future Considerations)

- #367's page and its wording of these figures, #368's history levels, #370's documentation.
- Measuring the catalog refresh.
- A tuned `MAX_REMOVED_SHARE`, once the beta instance has records ([#542](https://github.com/plainprogrammer/wyrmshoard/issues/542); the figure to watch is the share the ceiling compares).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | Initial approved spec |
| 1.0.1 | 2026-12-24 | PATCH (implementation review M6, the coordinator's direction): the share of candidates absent, trusted or not, says how to read a file whose earlier run removed some before failing |
