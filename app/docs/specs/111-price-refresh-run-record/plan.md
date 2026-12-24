# Implementation Plan: Each Price Refresh Records What It Cost and How Large the Database Is

**Goal:** Every price refresh run stores its time, the size of what it read, its memory and the prices database's size on its own row.
**Spec:** docs/specs/111-price-refresh-run-record/spec.md (approved, Gate A, 2026-12-24)
**Decisions:** none (no ADR)
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/`.
- "Measuring never changes what a run writes, how it ends or what the job does next." A measurement that can't be taken is nil.
- "Measuring adds no write": measurements ride on writes of the run row the refresh already makes, and the sizes are read before the closing write.
- A new migration in `db/prices_migrate/`; released migrations are never edited; `current_prices` and `price_changes` are not rebuilt and get no index.
- Core files (`app/models/prices/**`, `PriceRefreshRun`, the migration, the structure file) name no collectible, source or marketplace, comments included (`spec/price_source_core_spec.rb`, `spec/prices_core_spec.rb`).
- No new environment variable, gem or job change (`app/jobs/prices/refresh_job.rb` is not edited).
- New and changed public code has a YARD summary saying why, not what (`.claude/rules/code-documentation.md`).
- Never read, list or search `storage/`, `*.sqlite3*`, `.env*`, `config/master.key`, `config/credentials/*`, `.kamal/secrets*`, `tmp/local_secret.txt` or `../deploy/`. Never use `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed` or the `sqlite3` CLI.
- Never run two test runs at once. Task runs: `bin/rspec <files>`. Suite check: `bin/ci fast` (0 failures, except that T0's example "records every measurement on a finished run" fails from T0 until T5; it passes from T5, and only T0 and T6 edit it). `bin/ci` and `bin/ci rspec` need a slot from the coordinator, which only the main session asks for.

## Review Focus

1. **A measurement that raises fails the run or hides its error.** Pinned in T5: "a size that can't be read leaves the status, counts and original error as they were".
2. **A new write of the run row breaks the progress rules** (and spec 089's UPDATE-counting examples). Pinned in T4: "adds no write of the run row".
3. **`removal_candidates` is lost when nothing is absent** (the walk returns early). Pinned in T4: "records the candidates when nothing is absent".
4. **The dumped structure differs from the migrated schema** (query-log comments in an `ADD COLUMN`). Pinned in T1: the existing "built by the migrations" example of `spec/prices_schema_spec.rb`.
5. **A killed run loses what was measured.** Pinned in T4: "keeps the measurements of the last progress write on an interrupted run".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1
**Files:**
- Create: `app/models/prices/process_memory.rb`, `app/models/prices/database_size.rb`, `app/models/prices/run_measurements.rb`
- Modify: `app/models/price_refresh_run.rb` (the constant only), `spec/models/prices/refresh_end_to_end_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `PriceRefreshRun::MEASUREMENTS`; `Prices::ProcessMemory.new(path: String)#resident_bytes -> Integer | nil`; `Prices::DatabaseSize.read -> Hash{Symbol => Integer | nil}`, `Prices::DatabaseSize.wal_bytes(file String | nil) -> Integer | nil`; `Prices::RunMeasurements.new(memory: #resident_bytes)` with `#values`, `#[]=(name, value)`, `#time(name) { }`, `#file_size(path)`, `#lines_read(reader)`, `#memory_at_start`, `#sample_memory`, `#database`.

**Test cases:**
- `records every measurement on a finished run` — Given the real sources over a stubbed file and a memory report, when the refresh runs, then none of the run's measurement attributes is nil.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/price_refresh_run.rb, under COUNTS
  # What a run measures (spec 111): nullable columns with these names, nil meaning "not measured", never 0.
  MEASUREMENTS = %i[download_seconds processing_seconds file_bytes lines_read printings_matched removal_candidates
                    start_memory_bytes peak_memory_bytes database_bytes page_size wal_bytes free_pages current_price_rows
                    price_change_rows].freeze
```

```ruby
# app/models/prices/process_memory.rb
# The resident memory of the process running a refresh, read from the status file Linux keeps (spec 111 decision 5). A
# system without the file has no figure; that is not an error.
#
# @see file:prices.md
class Prices::ProcessMemory
  # Where Linux reports a process's own memory.
  STATUS = "/proc/self/status"

  # @param path [String] the status file; the suite gives another
  def initialize(path: STATUS)
    @path = path
  end

  # The process's resident memory right now.
  #
  # @return [Integer, nil] bytes, or nil when there is no status file or it has no resident figure
  # @raise [SystemCallError] when the file is there and can't be read
  def resident_bytes
    raise NotImplementedError
  end
end
```

```ruby
# app/models/prices/database_size.rb
# How large the prices database is, for a run's record (spec 111 decision 8). Sizes are by pages as the connection sees
# them, because the main file lags behind committed pages until the write-ahead log is checkpointed.
#
# @see file:prices.md
module Prices::DatabaseSize
  # Reads the sizes. It counts the rows of the two large tables, which reads them whole; call it outside a transaction.
  #
  # @return [Hash{Symbol => Integer, nil}] page_size, database_bytes, wal_bytes, free_pages, current_price_rows and
  #   price_change_rows
  def self.read
    raise NotImplementedError
  end

  # @api private
  # @param file [String, nil] the database's file, nil or blank when it has none
  # @return [Integer, nil] the write-ahead log file's size, 0 when there is none, nil when the database has no file
  def self.wal_bytes(file)
    raise NotImplementedError
  end
end
```

```ruby
# app/models/prices/run_measurements.rb
# What one refresh run measures (spec 111): holds the values as they are taken, so a run that ends any way keeps them.
# Nothing here raises: a figure that can't be taken is nil, with one warning per run and figure, because measuring must
# never change how a run ends.
#
# @see file:prices.md
class Prices::RunMeasurements
  # @param memory [#resident_bytes] the process's memory report
  def initialize(memory: Prices::ProcessMemory.new)
    @memory = memory
    @values = {}
    @warned = Set.new
  end

  # What has been measured so far, for the next write of the run row.
  #
  # @return [Hash{Symbol => Numeric, nil}] by `PriceRefreshRun::MEASUREMENTS` name
  def values = @values.dup

  # Stores a figure the refresh counted itself.
  #
  # @param name [Symbol]
  # @param value [Numeric]
  def []=(name, value)
    @values[name] = value
  end

  # Times the block with the monotonic clock and stores the seconds, also when the block raises.
  #
  # @param name [Symbol]
  # @return [Object] the block's value
  def time(name)
    raise NotImplementedError
  end

  # Stores `file_bytes`: the size of the path when it is a regular file, else nil with no warning.
  #
  # @param path [Pathname, String]
  def file_size(path)
    raise NotImplementedError
  end

  # Stores `lines_read` from a source that reports it (`Prices::Sources`' optional `#lines_read`).
  #
  # @param reader [Object] the price source instance
  def lines_read(reader)
    raise NotImplementedError
  end

  # Samples memory as the figure applying starts from, and as the first candidate for the peak.
  def memory_at_start
    raise NotImplementedError
  end

  # Samples memory and keeps the largest.
  #
  # @return [Integer, nil] this sample
  def sample_memory
    raise NotImplementedError
  end

  # Stores the database's sizes, all or none.
  def database
    raise NotImplementedError
  end
end
```

```ruby
# spec/models/prices/refresh_end_to_end_spec.rb, a new example inside the describe block
  it "records every measurement on a finished run (spec 111 AC-1.1, AC-2.1)" do
    create(:catalog_entry, collectible_type: "mtg", external_key: "card-1")
    stub_scryfall(cards: cards("card-1" => { "usd" => "1.42" }), stamp:)
    memory = Struct.new(:resident_bytes).new(50 * 1024 * 1024)

    run = Prices::Refresh.new("scryfall", memory:).call

    expect(PriceRefreshRun::MEASUREMENTS.reject { |name| run.has_attribute?(name) && !run[name].nil? }).to be_empty
  end
```

Run `bin/rspec spec/models/prices/refresh_end_to_end_spec.rb` and confirm the new example FAILS (unknown keyword `memory`). Commit: `test(111): add the run measurement contract`.

## Wave 1: The parts

### Task T1: The columns and the run row

**Files:**
- Create: `db/prices_migrate/20261224100001_add_price_refresh_run_measurements.rb`
- Modify: `db/prices_structure.sql`, `app/models/price_refresh_run.rb`, `spec/prices_schema_spec.rb`, `spec/prices_core_spec.rb`, `spec/models/price_refresh_run_spec.rb`, `spec/models/prices_record_spec.rb`, `script/upgrade/seeds/next.rb`

**Interfaces:**
- Consumes: `PriceRefreshRun::MEASUREMENTS`.
- Produces: `PriceRefreshRun#skip!(reason, run_on: nil, values: {})`, `#finish!(values)`, `#fail!(error, values)`, `#progress!(values)`, each storing the keys of `values` that are in `COUNTS` or `MEASUREMENTS` (nil included) and ignoring others.

**Notes:**
- The migration is `change` with one `add_column` per name, the 14 names written out in the migration (never `PriceRefreshRun::MEASUREMENTS`: the schema spec migrates with Active Record alone, and migrations use no application model), nullable, no default: `:float` for the two durations, `:integer` for the rest.
- The dumped `CREATE TABLE` carries `/*application='WyrmsHoard'*/` after each new column. That is expected (the schema spec strips comments); don't tidy the file by hand.
- `spec/models/prices_record_spec.rb` ("has the columns and primary keys") lists every column of `price_refresh_runs`: add the 14, with a comment citing spec 111.
- `script/upgrade/seeds/next.rb`: give its `price_refresh_runs` row `lines_read` 3 and `database_bytes` 4096, so the next release's upgrade proof carries columns across.
- Dump the structure with `bin/rails db:prepare` then `bin/rails db:migrate:prices`; `git diff` must show only `db/prices_structure.sql` among schema files. If the primary's schema changed, restore it and report.
- `spec/prices_core_spec.rb` expects 6 files, not 5.
- The class header's "Measurements of cost are #366's" is replaced by a sentence saying what the run measures (spec 111) and that nil means not measured.

**Test cases:**
- `stores measurements beside the counts on finish, fail, skip and progress, and ignores other keys` — Given a running run, when each closing and `progress!` is given counts, measurements and an unknown key, then the row has the counts and measurements.
- `leaves a run recorded already running, and one closed as interrupted, with no measurement` — Given a busy run and a stalled one, when `start!` runs, then both new closings have every `MEASUREMENTS` attribute nil.
- `keeps a run row of spec 089's shape with nil measurements, and reverses without losing a row` — Given a database migrated through `20261113190002` with a run row, when migrated up and then down to that version, then up keeps the row with 14 nil columns, and down keeps the row, drops the columns and keeps the status check and the foreign key.
- The existing "built by the migrations" equality example stays green.
- `spec/models/prices_record_spec.rb` passes with the 14 names added.

**Implements:** FR-2, FR-1 | **Satisfies:** AC-2.3, AC-4.1, AC-4.2
**Depends on:** Wave 0
**Wave:** 1

### Task T2: The memory and database readers

**Files:**
- Modify: `app/models/prices/process_memory.rb`, `app/models/prices/database_size.rb`
- Create: `spec/models/prices/process_memory_spec.rb`, `spec/models/prices/database_size_spec.rb`

**Interfaces:**
- Consumes: the T0 stubs.
- Produces: the two readers, implemented.

**Notes:**
- `resident_bytes`: nil unless `File.file?(path)`; read with `File.binread` (the status file's process name may not be UTF-8); match `/^VmRSS:\s+(\d+)\s+kB/`; kilobytes times 1024.
- `read`: on `PricesRecord.lease_connection`, `select_value` of `PRAGMA page_size`, `PRAGMA page_count`, `PRAGMA freelist_count`; the file is the third field of the `main` row of `PRAGMA database_list` (so `PRICES_DATABASE_URL` is honoured); `CurrentPrice.count`, `PriceChange.count`.
- `wal_bytes`: nil when `file` is blank, else `File.size?("#{file}-wal") || 0`.

**Test cases:**
- `reads the resident figure in bytes` — Given a temp file with `VmRSS:     2048 kB` among other lines, then 2,097,152.
- `has no figure without a status file or a resident line` — Given a missing path, and a file without `VmRSS`, then nil both times.
- `reads past bytes that are not UTF-8` — Given a status file whose name line has a `\xFF` byte, then the figure.
- `answers the six sizes` — Given two current prices and three history rows, when read, then `current_price_rows` 2, `price_change_rows` 3, `page_size` and `free_pages` equal the pragmas, `database_bytes` equals page count times page size, `wal_bytes` is 0 or more.
- `takes the log file's size, 0 without one, nil without a database file` — Given temp files, then the `-wal` file's size, 0, nil.

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-3.2
**Depends on:** Wave 0
**Wave:** 1

### Task T3: A source reports its lines

**Files:**
- Modify: `app/models/prices/sources.rb` (the contract's comment), `app/models/mtg/scryfall/price_quotes.rb`, `spec/models/mtg/scryfall/price_quotes_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `MTG::Scryfall::PriceQuotes#lines_read -> Integer | nil`; the optional member `#lines_read` in the contract's comment.

**Notes:**
- The comment states the spec's `#lines_read` bullet (Interface Contracts) once, under the members list, marked optional. Copy the bullet only: the sentence about the Scryfall source would name a source in a core file and fail `spec/price_source_core_spec.rb`, which this task also runs.
- `INSTANCE_MEMBERS` and `verify!` don't change; the comment above `INSTANCE_MEMBERS` says these are the required members.
- `attr_reader :lines_read`; `each_quote` sets it to 0 after the `enum_for` return and before `reported_on`, and adds 1 for each line before `each_card_record`.

**Test cases:**
- `counts every line it reads: blank, unreadable, another language and no price` — Given a file of such lines, when read, then `lines_read` is the number of lines.
- `has no count before a call and starts again with each call` — Given a fresh instance, then nil; after two calls on one file, the file's line count.
- `counts a line before anything of it is yielded` — Given a two-card file, then `lines_read` is 1 inside the first yield.
- `keeps the count when the file is cut short` — Given a truncated gzip, when `Zlib::Error` is raised, then `lines_read` is above 0.

**Implements:** FR-1 | **Satisfies:** AC-1.3
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The refresh

### Task T4: Times, file, lines, matches, candidates and memory

**Files:**
- Modify: `app/models/prices/run_measurements.rb`, `app/models/prices/refresh.rb`
- Create: `spec/models/prices/run_measurements_spec.rb`, `spec/models/prices/refresh_measurements_spec.rb`

**Interfaces:**
- Consumes: T0 and T1 to T3.
- Produces: `Prices::Refresh.new(source_key, job_id: nil, memory: Prices::ProcessMemory.new)`; `RunMeasurements` implemented except `#database`.

**Notes (`RunMeasurements`):**
- A private `measure(figure) { }` returns the block's value, or nil after one warning per figure per run: `prices.refresh could not measure <figure>: <class>: <message>`.
- `lines_read`: does nothing unless the reader responds to it; a value that is neither nil nor an Integer of 0 or more raises inside `measure`, so it stores nil and warns.
- `file_size`: `File.file?(path) ? File.size(path) : nil`, inside `measure`.
- `time` stores in an `ensure`.

**Notes (`Refresh`, the edit points):**
- `initialize`: `@measurements = Prices::RunMeasurements.new(memory:)`.
- A private `recorded` = `@counts.merge(@measurements.values)`, passed to every `progress!`, `finish!` and `fail!`; `skip!` gets it as `values:`.
- `perform`: `path = @measurements.time(:download_seconds) { catalog.download(...) }`, then `@measurements.file_size(path)`; the existing `run_on` write becomes `@run.update!(run_on: @run_on, **@measurements.values)`.
- `apply` runs inside a private method that times `processing_seconds`, calls `memory_at_start` first and, in an `ensure`, takes a last lines and memory reading and sets `printings_matched`.
- `flush`: inside the `@pending.each` loop, after the unknown check, `@matched << id` (never from `ids.values`, which also holds the printings of unreadable records); before `progress!` sets `printings_matched`, reads the lines and samples memory.
- The private method around `apply` sets the reader instance variable and `@matched = Set.new` before calling `apply`, so the `ensure` never reads nil.
- `each_candidate_slice`: samples memory before its `progress!`.
- `remove_absent`: sets `removal_candidates` after the first walk and before `return if absent_clear.zero?`.
- The `MAX_REMOVED_SHARE` comment says the run records hold the share (`removed / removal_candidates`) and that #542 sets the constant from them; its value does not change.

**Test cases:**
The refresh cases are in `refresh_measurements_spec.rb`, over the widget sources, with a fake memory answering a series of figures and repeating its last one when the series runs out; `run_measurements_spec.rb` holds the collector's own (warn once; time stored when the block raises; `File.size` raising gives nil and one warning).
Fakes are built in the spec file: `use_widget_sources(...).define_method(:lines_read) { 7 }` for a source that counts; for a `download` that writes a file or raises, or a raising `current_version`, `stub_const("WidgetCatalog", Class.new(FakeCatalogSource) { ... })` after `use_widget_sources`, as `refresh_spec.rb`'s AC-4.7 example does. A written file goes under `Rails.configuration.x.catalog_download_dir.join("widgets")` (`mkpath` first), and an `around` removes the download directory as `refresh_end_to_end_spec.rb` does.

- `records the durations and the downloaded file's size` — Given a catalog fake whose `download` writes a file of 123 bytes, when applied, then `download_seconds` >= 0, `processing_seconds` > 0, `file_bytes` 123.
- `counts each matched printing once across series and batches` — Given `BATCH_SIZE` 1 and quotes of two known printings in two series, one unknown, one known repeated later, and a `Malformed` naming a third known printing that has no quote, then `printings_matched` 2 and `unknown_printings` 1.
- `takes the source's line count, and nothing from a source without one` — Given a `#lines_read` answering 7, then 7; given none, or nil, then nil and no warning.
- `records nil and warns once for a line count that raises or is not a count` — Given `#lines_read` raising, `"7"` and -1, with two batches, then nil, one warning, status `finished`, the same counts.
- `records the candidates only` — Given prices in another language, an undeclared series and an unknown printing beside ten candidates, one absent, then `removal_candidates` counts the candidates.
- `records the candidates when nothing is absent` — Given all quoted, then `removal_candidates` 10.
- `records the candidates on a ceiling breach` — Given more than a tenth absent, then the failed run has `removal_candidates`, `lines_read` nil and `processing_seconds` > 0.
- `has no candidates for a file with no quote` — then `removal_candidates` nil and `printings_matched` 0.
- `records nothing of the file or the apply for a run skipped or failed before the download` — Given no printing, already applied, and `current_version` raising, then the file and apply columns are nil.
- `records the download of an older file and no more` — then `download_seconds` and `file_bytes` set, the apply columns nil.
- `records the time of a download that raises` — then `download_seconds` set, `file_bytes` and `processing_seconds` nil.
- `records what was measured when the file is cut short` — Given `BATCH_SIZE` 1, a written file, a source whose `#lines_read` a record advances to 9 after the last flush, and a next record that raises `Zlib::Error`, then `lines_read` is 9 (the last reading, not the last flush's), and `file_bytes`, `download_seconds`, `processing_seconds`, `printings_matched` and the memory figures are set.
- `has the download on the row before the first batch` — Given a written file and a peek as the first record, before any flush, that reloads the running run, then `download_seconds` and `file_bytes` are on the row.
- `keeps the measurements of the last progress write on an interrupted run` — Given `BATCH_SIZE` 1, a source that counts lines (`define_method(:lines_read)`) and a peek record after the second quote (the first batch is flushed only when the second printing arrives) that reloads the running run, then `lines_read`, `printings_matched`, `start_memory_bytes` and `peak_memory_bytes` are already on the row.
- `carries the candidates on the removal walk's progress writes` — Given one absent candidate among eleven, so the second walk runs, when `sql.active_record` is subscribed, then some `UPDATE "price_refresh_runs"` sets `"removal_candidates"` and not `"status"`.
- `takes the start and the largest memory sample` — Given `BATCH_SIZE` 1, two known printings, each already priced and quoted again (nothing absent), so the calls are start, two flushes, two walk slices and the final one: when the largest figure (900, the rest 100) is the third answer (a flush), then start 100 and peak 900; and when it is the fifth (a slice), the same; the report is asked exactly 6 times.
- `has no memory figure, and no warning, on a system without one` — Given a `ProcessMemory` on a missing path, then both nil, nothing logged.
- `warns once for a memory report that raises` — then both nil, one warning, status `finished`.
- `adds no write of the run row` — Given `BATCH_SIZE` 2, ten printings priced and quoted again and an eleventh priced and not quoted (11 candidates, one absent), when the run's `UPDATE "price_refresh_runs"` statements are counted, then there are 20: 5 flushes, 6 slices in each of the two walks, the file record, the date and the close.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.4, AC-1.5, AC-1.6, AC-1.7, AC-1.8, AC-3.1, AC-3.2
**Depends on:** Wave 1
**Wave:** 2

## Wave 3: The sizes

### Task T5: The database's size on every closing

**Files:**
- Modify: `app/models/prices/run_measurements.rb`, `app/models/prices/refresh.rb`, `spec/models/prices/refresh_measurements_spec.rb`, `spec/models/prices/run_measurements_spec.rb`

**Interfaces:**
- Consumes: `Prices::DatabaseSize.read`, T4's `recorded`.
- Produces: `RunMeasurements#database` implemented.

**Notes:**
- `database`: `measure(:database_size) { Prices::DatabaseSize.read }`, merged into the values only when it answered.
- A private `closing_values` in `Refresh` calls `@measurements.database` and returns `recorded`; `finish!`, `fail!` and each `skip!` use it (one private `skip` helper for the three skips). `start!`'s closings are untouched.

**Test cases:**
- `records the sizes after the run's writes` — Given a file with changes and a removal, then the six are set and the row counts equal the tables' after the run.
- `records the sizes of a skipped run and a failed one` — Given no printing, already applied, an older file, and a ceiling breach, then the six are set on each.
- `leaves an already-running skip without them` — then nil.
- `a size that can't be read leaves the status, counts and original error as they were` — Given `Prices::DatabaseSize.read` raising, on a finished run, a skipped one and a ceiling breach, then the six are nil, one warning each, and the breach still raises `Prices::Refresh::GuardError`.
- `reads the sizes outside any price transaction and off the primary` — Given a subscriber that tracks savepoint spans (spec 089 AC-4.4's method, as in `refresh_spec.rb`'s "transactions (AC-4.4)" example), matching exactly `PRAGMA page_size`, `PRAGMA page_count`, `PRAGMA freelist_count`, `PRAGMA database_list` and the two `SELECT COUNT(*)` of `"current_prices"` and `"price_changes"` (Rails runs other PRAGMAs of its own inside a batch when the schema cache is cold), then all six are seen on the prices connection outside a span, and none inside one or on the primary's connection.

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5
**Depends on:** Wave 2
**Wave:** 3

## Wave 4: The real file, the timing and the documents

### Task T6: End to end, timing and documents

**Files:**
- Modify: `spec/models/prices/refresh_end_to_end_spec.rb`, `spec/models/prices/refresh_timing_spec.rb`, `docs/architecture/prices.md`, `CLAUDE.md`, `docs/specs/README.md`

**Interfaces:**
- Consumes: T5.
- Produces: nothing new.

**Notes:**
- Timing spec: replace the header comment's "(#366 replaces them with the run's own)"; drop the stopwatch; print each run's `COUNTS` and `MEASUREMENTS`; assert `processing_seconds` > 0; run it once by hand (`SCANNER_TIMING=1 bin/rspec spec/models/prices/refresh_timing_spec.rb`) and keep the printed line for `verification.md`.
- `prices.md`: Scope; glossary ("Price refresh run"; add "Measurement"); invariants (when each figure is taken; nil not 0; no extra write; sizes by pages); the figures and formulas of the spec's Data Model; the contract's optional `#lines_read`; the standing-ceiling bullet and the `MAX_REMOVED_SHARE` row (#542); accepted limits (the status guard with how a row would show it; the measured memory); "Decisions not in an ADR" (migration `20261224100001` is plain `ADD COLUMN` with no rebuild, so the structure file now has query-log comments inside a table definition, and the line that says statements end with them is amended); Sources. No sentence still says the measurements are to come.
- `CLAUDE.md`: the prices sentence names spec 111 and what a run records, and drops #366 from "still to come".
- `docs/specs/README.md`: spec 111's row only.

**Test cases:**
- `counts the lines of a real file and sizes it` — Given the real sources over a stubbed file with a blank line, a line that isn't JSON, a card in another language and a card with no price, then `lines_read` is the number of lines and `file_bytes` the downloaded file's size.
- The T0 contract example passes.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.3, AC-4.3
**Depends on:** Wave 3
**Wave:** 4

## Wave 5: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 5

- Run `bin/ci checks` and `bin/ci fast`; both pass. `ruby script/upgrade/guard.rb` and `spec/backup_guards_spec.rb` are inside them.
- The full `bin/ci` runs at the push, with a slot.
- Check every acceptance criterion against evidence in `verification.md`; `bin/upgrade-smoke` is CI's image job.
