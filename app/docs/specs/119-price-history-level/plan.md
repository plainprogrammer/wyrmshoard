# Implementation Plan: An Operator Chooses How Much Price History the Instance Keeps

**Goal:** The daily price refresh writes history only for the printings the instance's level covers (off, tracked, full), catches up printings whose history lags their current price, and records the level and its rows on each run.
**Spec:** docs/specs/119-price-history-level/spec.md
**Decisions:** none (no ADR)
**Created:** 2026-12-24

## Global Constraints

- Ruby 4.0.10, Rails 8.1.4, SQLite; every command runs from `app/`. No new gem, no new JavaScript.
- Levels are exactly `off`, `tracked`, `full`; the variable is `WYRMS_HOARD_PRICE_HISTORY`; a hosted instance records `full`.
- Current prices are written identically at every level. No history row of an earlier date is ever deleted or rewritten, and no row is dated other than the run's date.
- Never read the primary inside a transaction on the prices database; never join or attach the two files; no network call inside a transaction.
- Core files (`app/models/prices/**`, the initializer) name no collectible, source or marketplace, comments included.
- Released migrations are never edited. `current_prices` and `price_changes` are not rebuilt and get no index.
- The only thing read of a lot is `catalog_entry_id`.
- Every new or changed public class, module or method has a YARD summary, `spec/support/` included (`.claude/rules/code-documentation.md`); `{…}` stays out of comments.
- Tests first: see each test case fail before writing its code. One commit per task, in the form of `docs/git-convention.md`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.
- Test runs: targeted `bin/rspec <files>` only, expected `0 failures`. Never `bin/ci`, `bin/ci rspec`, or all of `spec/system/`. Never two test runs at once.
- **Never run** (they stall on a permission prompt): `bin/rails console`/`c`, `bin/rails dbconsole`, `bin/rails db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or a method, `kamal deploy|rollback|setup`, edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**`, `.claude/settings*.json`. Use `bin/rails runner` (development or test) instead of a console; prove a migration reverses inside a spec.
- **Never read:** `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, the repository's `deploy/`. Every `git grep` ends with `':!.kamal/secrets'`.
- One git operation per shell call. Never `--no-verify`, never push.

## The maintainer's rulings

Ruled on 2026-12-24, each as built. They were open while the plan was carried out, and each sat in one place.

- **Q1, where the level is set** (built: the environment variable): T1's parser and initializer, and T7's pass-through. Everything else asks `Prices::HistoryLevel.current`.
- **Q2, the self-hosted default** (built: `tracked`): the constant `Prices::HistoryLevel::DEFAULT` with its one test (T1), and the wording of T7 and T9.
- **Q3, when a tracked card's history starts** (built: the next run that catches up): T6 alone. A ruling for "at the moment of adding" adds a task on the lots' write paths; catching up stays for raised levels.

## Review Focus

1. **A catch-up row missed or written twice across level and ownership changes.** History can't be fetched again. Pinned in T6: test case "writes a row only where the latest row disagrees with the current price".
2. **The cross-account read takes more than the printing.** Pinned in T3: test case "reads only catalog_entry_id of lots, with no account".
3. **A hosted instance records less than full.** Pinned in T1: test case "answers full when hosted, whatever is configured".
4. **A covered price removed without its blank row.** The removal would be lost for good. Pinned in T5: test case "keeps a covered removal and its blank row in one transaction".
5. **The daily catch-up's cost grows with the length of history.** Pinned in T6: test case "finds each latest row through the primary key".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-3
**Files:**
- Create: `app/models/prices/history_level.rb`, `app/models/prices/tracked_printings.rb`, `spec/support/price_history.rb`, `spec/models/prices/history_level_spec.rb`, `spec/models/prices/tracked_printings_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `Prices::HistoryLevel.configured_in(env, hosted:) # String | nil`, `Prices::HistoryLevel.current # String`, `Prices::HistoryLevel::Invalid`, `ENV_NAME`, `LEVELS`, `DEFAULT`; `Prices::TrackedPrintings::PARTS # Hash{Symbol => #call(String) -> Array<Integer>}`, `Prices::TrackedPrintings.ids(collectible_type) # Set<Integer>`; example metadata `price_history: :off | :tracked | :full` and `change_price_history(level)`.

**Test cases:**
- `answers tracked with nothing configured` — Given no level configured and hosted mode off, when `current` is asked, then `"tracked"`.
- `reads only catalog_entry_id of lots, with no account` — Given an owned printing, when `ids("widgets")` is asked, then it includes the printing's id.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/prices/history_level.rb
module Prices::HistoryLevel
  ENV_NAME = "WYRMS_HOARD_PRICE_HISTORY"
  LEVELS = %w[off tracked full].freeze
  DEFAULT = "tracked"

  # A configured value that isn't a level, or a level a hosted instance can't have.
  class Invalid < ArgumentError; end

  def self.configured_in(env, hosted:) = raise(NotImplementedError)

  def self.current = raise(NotImplementedError)
end

# app/models/prices/tracked_printings.rb
module Prices::TrackedPrintings
  PARTS = {}.freeze

  def self.ids(collectible_type) = raise(NotImplementedError)
end

# spec/support/price_history.rb
RSpec.configure do |config|
  config.around(:each, :price_history) do |example|
    previous = Rails.configuration.x.price_history
    Rails.configuration.x.price_history = example.metadata[:price_history].to_s
    example.run
  ensure
    Rails.configuration.x.price_history = previous
  end
end

# For an example tagged `price_history:`, which restores the level afterwards, and changes it partway.
#
# @api private
module PriceHistoryHelpers
  def change_price_history(level) = Rails.configuration.x.price_history = level.to_s
end

RSpec.configure { |config| config.include PriceHistoryHelpers }

# spec/models/prices/history_level_spec.rb
require "rails_helper"

RSpec.describe Prices::HistoryLevel do
  it "answers tracked with nothing configured" do
    expect(described_class.current).to eq("tracked")
  end
end

# spec/models/prices/tracked_printings_spec.rb
require "rails_helper"

RSpec.describe Prices::TrackedPrintings, type: :model do
  it "reads only catalog_entry_id of lots, with no account" do
    entry = create(:catalog_entry, collectible_type: "widgets", external_key: "w-1")
    create(:lot, entry:)

    expect(described_class.ids("widgets")).to include(entry.id)
  end
end
```

Run `bin/rspec spec/models/prices/history_level_spec.rb spec/models/prices/tracked_printings_spec.rb` and confirm both FAIL with `NotImplementedError`. Commit: `test(119): add contract tests`.

## Wave 1: The level, the twin rule, the columns

### Task T1: The level

**Files:**
- Modify: `app/models/prices/history_level.rb`, `spec/models/prices/history_level_spec.rb`
- Create: `config/initializers/price_history.rb`, `spec/price_history_reads_spec.rb`
- Modify (tag `price_history: :full` on the `RSpec.describe` line, nothing else): `spec/models/prices/refresh_spec.rb`, `spec/models/prices/refresh_measurements_spec.rb`, `spec/models/prices/refresh_end_to_end_spec.rb`, `spec/models/prices/refresh_timing_spec.rb`, `spec/jobs/prices/refresh_job_spec.rb`

**Interfaces:**
- Consumes: T0's stubs; `Hosted.on?`; `Hosted.enabled_in?` is NOT used (`spec/hosted_reads_spec.rb` forbids it).
- Produces: `configured_in` (nil for unset or blank; a value stripped and downcased; raises `Invalid`), `current` (`"full"` when `Hosted.on?`, else `Rails.configuration.x.price_history.presence || DEFAULT`; `presence` because an unset custom key answers empty options, which are truthy).

The initializer is an `after_initialize` hook (it loads after `hosted.rb`, whose name sorts before it) that sets `Rails.configuration.x.price_history` to nil in the test environment and to `configured_in(ENV, hosted: Hosted.on?)` elsewhere, and there logs `price history level: <level> (set)` or `(default)` at info, the level being what `Prices::HistoryLevel.current` answers (so a hosted instance with nothing set logs `full (default)`). Model it on `config/initializers/hosted.rb`; test it as `spec/models/hosted_spec.rb` lines 38-60 do (load the file again with `ENV` and `Rails.env` stubbed). The guard is modelled on `spec/hosted_reads_spec.rb`, over `app lib config spec` (`config/deploy*.yml` excluded), with patterns for the variable's name, `\bx\.price_history\b`, `x[:price_history]` and `HistoryLevel::ENV_NAME|HistoryLevel\.configured_in`; allowed: `app/models/prices/history_level.rb`, `config/initializers/price_history.rb`, `spec/support/price_history.rb`, `spec/models/prices/history_level_spec.rb`, `spec/price_history_reads_spec.rb`, `spec/image_publishing_spec.rb`.

**Test cases:**
- `configures no level for an unset or blank variable` — Given `{}` and `{ENV_NAME => "  "}`, when parsed, then nil.
- `takes each level in any case with spaces` — Given `off`, `Tracked`, ` FULL `, when parsed with hosted false, then `off`, `tracked`, `full`.
- `refuses another value, naming the variable, the value and the levels` — Given `some`, when parsed, then `Invalid` whose message includes all of them.
- `refuses off and tracked on a hosted instance` — Given `off` and `tracked` with hosted true, when parsed, then `Invalid` naming a hosted instance and full; `full` and unset pass.
- `answers tracked with nothing configured` (Q2's one test) — as T0.
- `answers the configured level when not hosted` — Given `price_history: :off`, then `off`.
- `answers full when hosted, whatever is configured` — Given `:hosted` with `price_history: :off`, then `full`; and with nothing configured, `full`.
- `never reads the environment in the test environment` — loading the initializer with the variable set leaves nil.
- `parses the environment elsewhere with hosted mode and logs the level` — Given production and `full`, then `full` and a log line `(set)`; given `tracked` under `:hosted`, then loading raises `Invalid`; given nothing, the log says `tracked (default)`, and `full (default)` under `:hosted`.
- `the guard: the variable and the key are left to the parser, the initializer and the test support` — and a second example showing the patterns match those files.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.6
**Depends on:** T0
**Wave:** 1

### Task T2: The twin rule gets one home

**Files:**
- Create: `app/models/prices/twins.rb`, `spec/models/prices/twins_spec.rb`
- Modify: `app/models/prices/reader.rb` (`#find_twins` calls the new method; `#share_set` stays in the reader)

**Interfaces:**
- Consumes: `Prices.sources_for(type)`, `.reference_language`.
- Produces: `Prices::Twins.reference_language(collectible_type) # Prices::Sources::Language | nil`; `Prices::Twins.find(entries, columns: nil) # Hash{Integer (entry id) => Catalog::Entry}` — entries respond to `id`, `collectible_type`, `catalog_set_id`, `number`, `kind`, `language`; one statement, none when no entry needs a twin; `Prices::Twins::COLUMNS # Array<Symbol>` (`id collectible_type catalog_set_id number kind language retired_at`, all the rule reads) narrows the select when passed as `columns:`.

**Test cases:**
- `finds the printing of the reference language with the same set, number and kind` — active before retired, then lowest id (copy the cases' setup from `spec/models/prices/reader_twin_spec.rb`).
- `needs no twin for the reference language or a type with no reference` — Given only such entries, then `{}` and no statement.
- `selects only the asked columns` — Given `columns:`, then the statement names no `name` column.
- The existing `spec/models/prices/reader_spec.rb`, `reader_twin_spec.rb` and `spec/price_display_guard_spec.rb` pass unchanged.

**Implements:** FR-3 | **Satisfies:** AC-3.4
**Depends on:** T0
**Wave:** 1

### Task T4: The run records the level

**Files:**
- Create: `db/prices_migrate/20261224190001_add_price_refresh_run_history.rb`
- Modify: `spec/prices_schema_spec.rb` (one example built with its `migrated_database` helper: migrate through `20261224100001`, insert a source and a run, migrate on, check the row, then migrate back to `20261224100001`), `db/prices_structure.sql` (dumped by `bin/rails db:migrate`, never by hand), `app/models/price_refresh_run.rb`, `spec/models/price_refresh_run_spec.rb`, `spec/prices_core_spec.rb` (6 files becomes 7), `script/upgrade/seeds/next.rb` (the run it inserts fills `history_level`, `history_rows`, `tracked_printings`)

**Interfaces:**
- Consumes: nothing.
- Produces: columns `history_level` (string), `history_rows` (integer), `tracked_printings` (integer), nullable, no default; `PriceRefreshRun::HISTORY = %i[history_rows tracked_printings]`, included in what `skip!`, `finish!`, `fail!` and `progress!` store; `PriceRefreshRun.start!(source, job_id:, history_level: nil, now: Time.current)` sets `history_level` on the `running` and the `skipped` row.

After `bin/rails db:migrate`, read the diff of `db/prices_structure.sql`: it must only add the three columns and the version. If the dump changed anything else (another database's schema included), restore that with `git checkout -- <file>`.

**Test cases:**
- `records the level on a run it opens and on one refused as already running`.
- `stores the history figures with every write` — Given `history_rows: 3, tracked_printings: 2` passed to `progress!`, `finish!`, `fail!`, `skip!`, then stored; another unknown key ignored.
- `adds the columns, keeps a run of the old shape with nils, and reverses` — in `spec/prices_schema_spec.rb`.
- `spec/prices_schema_spec.rb`, `spec/backup_guards_spec.rb`, `spec/prices_core_spec.rb` pass; `ruby script/upgrade/guard.rb` passes.

**Implements:** FR-2 | **Satisfies:** AC-6.1, AC-6.4
**Depends on:** T0
**Wave:** 1

## Wave 2: The set

### Task T3: The tracked set

**Files:**
- Modify: `app/models/prices/tracked_printings.rb`, `spec/models/prices/tracked_printings_spec.rb`

**Interfaces:**
- Consumes: T2's `Prices::Twins`.
- Produces: `PARTS = { owned: ->(collectible_type) {...} }` (frozen); `ids(collectible_type) # Set<Integer>`.

The owned part is `Lot.where(catalog_entry_id: Catalog::Entry.where(collectible_type:).select(:id)).distinct.pluck(:catalog_entry_id)`, with the comment the multi-tenancy rule asks of a cross-account query (spec decision 8). Twins are added for the members whose language is not the reference language: read those members in slices of `Prices::Refresh::BATCH_SIZE` ids, restricted to the type, order them by `catalog_set_id`, and call `Twins.find` in slices of `BATCH_SIZE` with `columns: Prices::Twins::COLUMNS` (the members are read with the same columns), so one call's cross product stays small. The module's comment says what a part is and how to add one (a name, and a callable answering the type's entry ids; it may expand a card into printings).

**Test cases:**
- `includes each owned printing once, whoever owns it` — Given two accounts with lots of one printing, then one id.
- `leaves out an unowned printing, a proxy and another type's lot` — a deck and its proxy refuse a widget entry, so the proxy part uses the factories' default type and asks `ids("mtg")`.
- `includes a lot in a deck zone`.
- `adds the twin of an owned printing of another language` — and only the owned printing when there is no twin; nothing for an unowned one. (Give the widget source a reference language: `use_widget_sources(languages: %w[en ja]).define_singleton_method(:reference_language) { Prices::Sources::Language.new(code: "en", name: "English") }`; T5 does the same.)
- `takes a second part and its twins` — Given `stub_const("Prices::TrackedPrintings::PARTS", PARTS.merge(wished: ->(_) { [ ja.id ] }))`, then `ja` and its twin.
- `reads only catalog_entry_id of lots, with no account` — Given lots in two accounts, when the statements are recorded, then the one naming `lots` selects `"lots"."catalog_entry_id"` and no other column of `lots`, `Current.account` is nil.
- `only the refresh refers to the tracked set` — a guard over `app/**/*.rb`: `TrackedPrintings` appears only in its own file and `app/models/prices/refresh.rb` (it passes before T5 too).

**Implements:** FR-3 | **Satisfies:** AC-3.3, AC-3.4, AC-3.6, AC-3.9, AC-3.10
**Depends on:** T2
**Wave:** 2

## Wave 3: History for covered printings

### Task T5: History only for covered printings

**Files:**
- Modify: `app/models/prices/refresh.rb` (and its header comment), `spec/models/prices/refresh_measurements_spec.rb` (one example only, below)
- Create: `spec/models/prices/refresh_levels_spec.rb`

**Interfaces:**
- Consumes: `Prices::HistoryLevel.current`, `Prices::TrackedPrintings.ids`, `PriceRefreshRun.start!(..., history_level:)`, `HISTORY`.
- Produces: in `Prices::Refresh`, private `covers?(entry_id) # Boolean`, `@level`, `@tracked` (Set or nil), `@history` (`history_rows:`, `tracked_printings:`), merged into `recorded`.

The level is read once, in `initialize`. In `measured_apply`, inside the timed block and before `apply`: read the tracked set at tracked, set `history_rows` to 0 and `tracked_printings`, and write them with `@run.progress!(recorded)`. `write_judged` and `remove` add history rows only for covered printings and add to `history_rows` after their transaction commits. Current price writes don't change. A run that reads no file leaves both nil.

That write before the first quote is one more write of the run row than spec 111's example `adds no write of the run row (FR-1)` counts. Tag that example `price_history: :off` and make its figure 21, its comment naming the history figures' write; its subject (measuring adds none) is unchanged.

**Test cases:**

All use the widget sources and lots as needed, tagged with the level. Seed earlier prices only with `seed_price` (the current price and its history row together), so catching up (T6) adds nothing to these examples.

- `writes current prices and no history at off` — new, changed, unchanged and removed prices; counts as at full; `history_rows` 0; no statement names `lots`.
- `writes history only for owned printings at tracked, in every series` — an owned and an unowned printing, two series.
- `writes a tracked removal's blank row, and none for an untracked one`.
- `writes the history of an owned printing's twin` — Given an owned Japanese printing and its English twin that no lot names, both quoted, then both have rows.
- `writes history for a second part's printings and their twins` — Given `PARTS` stubbed with a second part, then they have rows; the refresh is as built.
- `keeps earlier rows when the level is lowered` — Given history and then a run at off, then every earlier row is as it was.
- `writes no row for a printing whose last copy was removed, and keeps its old rows`.
- `keeps a covered removal and its blank row in one transaction` — a SQLite trigger that refuses a blank history row, as the example `leaves both or neither of a removal batch's current price and blank history row` of `refresh_spec.rb` does, leaves the current price.
- `reads no lot at full` — no statement names `lots`.
- `records the level, the rows and the size of the tracked set` — `history_level` on a finished, a skipped, a failed and an `already running` run; `history_rows` counts changes and removals; a failed run keeps the count so far; a skipped run has nil for both; `tracked_printings` nil at off and full.
- `writes history_rows 0 and tracked_printings before the first flush` — a callable record at the head of the file reads the running row.
- `carries history_rows on the progress writes` — `BATCH_SIZE` 1, a callable record after the first flush reads the running row.
- `uses one level and one tracked set for the whole run` — a callable record in the fake source adds a lot and calls `change_price_history` mid-read; the run is unaffected.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-2.1, AC-2.2, AC-3.1, AC-3.4, AC-3.5, AC-3.7, AC-3.9, AC-4.1, AC-5.1, AC-6.1, AC-6.2, AC-6.3
**Depends on:** T1, T3, T4
**Wave:** 3

## Wave 4: Catching up

### Task T6: Catching up

**Files:**
- Create: `app/models/prices/history_catch_up.rb`, `spec/models/prices/history_catch_up_spec.rb`, `spec/models/prices/refresh_catch_up_spec.rb`
- Modify: `app/models/prices/refresh.rb`, `spec/models/prices/refresh_spec.rb` and `spec/models/prices/refresh_measurements_spec.rb` (the named examples only, below)

**Interfaces:**
- Consumes: T5's `covers?`, `@level`, `@tracked`, `@history`.
- Produces: `Prices::HistoryCatchUp.new(source:, series_ids:, on:)` and `#write!(entry_ids) # Integer (rows written)`.

`write!` runs one short transaction on the prices database: the current prices of the printings and series; the latest history row of each printing and series of this source; then one `upsert_all` of a row dated `on` for every key where the two disagree (cents, or nil for no current price; nil and 0 differ; neither present, or a blank latest row with no current price, writes nothing). The latest rows are looked up by the history's primary key, one key at a time inside a single statement that takes the entry ids as one bound value and crosses them with the series, never by grouping the history, so the cost doesn't grow with its length. All values are bound.

In `Prices::Refresh#apply`: after `flush`, move the `no valid quotes` guard here (before anything else), then catch up unless the level is off, then `remove_absent`. The covered printings are walked in slices of `BATCH_SIZE`, the primary read outside any transaction: at full by keyset on `Catalog::Entry.where(collectible_type:, language: @languages)`; at tracked `@tracked.sort.each_slice`, narrowed by the same scope. Each slice adds to `history_rows`, samples memory and calls `@run.progress!(recorded)`.

Each catch-up slice also samples memory and touches the run, so existing examples that count either after the read need the level off. Tag these `price_history: :off`, changing no assertion: `touches the run for each slice of the removal walk (AC-4.7)` in `refresh_spec.rb`, and the three generated examples `takes the start and the largest memory sample, here the one at …` in `refresh_measurements_spec.rb`. After this task run `refresh_spec.rb`, `refresh_measurements_spec.rb`, `refresh_end_to_end_spec.rb` and `refresh_levels_spec.rb`: any other failure is a defect in the catch-up, not a number to update, unless it too counts writes or memory samples, which is reported to the controller.

**Test cases:**
- `writes a row only where the latest row disagrees with the current price` (unit) — nine keys: no history with a price (row); agreeing (none); differing (row); latest blank with a price (row); history with cents and no price (blank row); latest blank and no price (none); neither (none); 0 and 0 (none); blank latest and price 0 (row with 0).
- `reads the run's source only` (unit) — history of another source doesn't count.
- `finds each latest row through the primary key` (unit) — `EXPLAIN QUERY PLAN` of the lookup shows `SEARCH` on `price_changes` by primary key and no `SCAN` of it.
- `gives a newly owned printing its first row, dated the file` — and nothing on a second run of a later file with the same price.
- `gives a printing owned again its row only if the price moved, and a blank one if it went away`.
- `writes nothing extra at full where history agrees` — the upgraded instance.
- `catches up on a raised level, and writes no row dated earlier` — off then full, off then tracked, tracked then full.
- `writes nothing while the day's file is already applied`.
- `leaves a language not read, a printing the primary lacks and an undeclared series alone`.
- `has caught up a run that breaches the removal ceiling`.
- `writes no row when the file has no quote, or is cut short` — the second with a record that raises `Zlib::Error`.
- `leaves one blank row for a newly covered price the file removes` — and `history_rows` is 2: a row replaced the same day is counted each time.
- `gives a second source's price its own row` (unit, two `PriceSource` rows, no registry change) — history of the first only, a catch-up for the second writes the second's row.
- `writes nothing for a card added while the file is read, and the next run does`.
- `samples memory at each catch-up slice` — a counting memory report answers one call more per slice than the same file at off.
- `catches up in short transactions and touches the run at each slice` — `BATCH_SIZE` stubbed to 2, as the AC-4.4 example of `refresh_spec.rb`.

**Implements:** FR-2 | **Satisfies:** AC-3.2, AC-3.8, AC-3.11, AC-3.12, AC-4.1, AC-4.2, AC-5.1 to AC-5.8, AC-6.2, AC-6.5
**Depends on:** T5
**Wave:** 4

## Wave 5: Deployment and guards

### Task T7: The setting reaches the deployment

**Files:**
- Modify: `compose.yaml` (a header line after `WYRMS_HOARD_HOSTED`'s and the key `WYRMS_HOARD_PRICE_HISTORY: "${WYRMS_HOARD_PRICE_HISTORY:-}"`), `spec/image_publishing_spec.rb`, `README.md` (the settings table and a short section: the three values, the default, hosted is full, a change needs a restart, lowering deletes nothing, an open catalog with `tracked` would show which cards have history once a page shows it; no cost figures, which are #370's), `docs/releasing.md` (the upgrade note: an upgraded instance records `tracked` unless `full` is set; the days not recorded can't be fetched)
- Don't edit `config/deploy.yml` (ruled at Gate B): its two commented lines are owed to the maintainer (spec, Owed to the Maintainer). The README's Kamal sentence says to add the variable under `env: clear:`, not to uncomment it.

**Interfaces:**
- Consumes: T1's variable name.
- Produces: nothing code calls.

**Test cases:**
- `passes the price history level to the container, empty unless set, and names it in the header` — `compose.yaml` text and the `contain_exactly` list of keys.
- `the README says how to set it under Compose and Kamal` — verified by reading, recorded in `verification.md`.

**Implements:** FR-1 | **Satisfies:** AC-1.5
**Depends on:** T1
**Wave:** 5

### Task T8: Guards and the timing example

**Files:**
- Modify: `spec/price_source_core_spec.rb` (add `config/initializers/price_history.rb` to the core files), `spec/models/prices/refresh_timing_spec.rb`

**Interfaces:**
- Consumes: T5, T6.
- Produces: nothing.

**Test cases:**
- `names no collectible in the level's files` — the guard's list covers `app/models/prices/**` already; the initializer is added.
- `records a run at each level` — the timing example (`:timing`; it keeps its `price_history: :full` tag, which restores the level, and calls `change_price_history` between runs): a first run and a typical day at full, then a typical day at off and at tracked with 10,000 owned printings (lots inserted with `Lot.insert_all`), 1,000 of them Japanese with an English twin; it prints each run's counts, measurements and history figures. Run it once with `SCANNER_TIMING=1 bin/rspec spec/models/prices/refresh_timing_spec.rb` and keep the lines for `verification.md`.

**Implements:** FR-3 | **Satisfies:** AC-6.6, AC-6.7
**Depends on:** T6
**Wave:** 5

## Wave 6: Documents

### Task T9: Area documents

**Files:**
- Modify: `docs/architecture/prices.md` (scope, glossary, invariants, what a run records, named constants, accepted limits, sources, distillation log; the rule that a gap between two rows is not evidence the price held unless the level was full throughout), `docs/architecture/tenancy-and-accounts.md` (the cross-account reads; the jobs that touch tenant data), `docs/architecture/release-and-deploy.md` (the pass-through), `CLAUDE.md` (one sentence), `../docs/roadmap.md` (the #368 line of the prices lane), `docs/specs/README.md` (this spec's row, and the "Superseded by" cells of rows 089 and 111, naming what the spec's header supersedes)

**Interfaces:**
- Consumes: the built behaviour.
- Produces: nothing.

**Test cases:**
- `bin/yard doc builds without a warning` — `bin/yard doc` exits 0.
- `the documents state the levels, the setting, the default, the cross-account read and the upgrade's effect` — verified by reading, recorded in `verification.md` (AC-6.8).

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-6.8
**Depends on:** T7, T8
**Wave:** 6

## Wave 7: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 7

- The controller, not an implementer: `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then the full `bin/ci` in a slot the coordinator grants (the pre-push hook runs it).
- Check every acceptance criterion against evidence and record it in `verification.md`, with the boot order spec decision 4 leaves to reading (`config/initializers/hosted.rb` sorts before `price_history.rb`, both `after_initialize`).
- Commit: `docs(119): verification`.
