# Implementation Plan: An Admin Reads the Price Refresh Log

**Goal:** A read-only, admin-only page at `/admin/price_refreshes` that lists the price refresh runs, 30 a page, with what each changed, the prices database's size, plain failure sentences and the days with no run.
**Spec:** docs/specs/132-admin-price-refresh-log/spec.md (approved at Gate A). Every wording, label, format and sentence is the spec's; read its Design and Contracts before a task.
**Decisions:** no ADR (Gate A).
**Created:** 2026-12-25

## Global Constraints

- Every command runs from `app/`.
- Read only: no statement that writes to the prices database, no job queued, no HTTP call. No migration. No change to `Prices::Refresh`, its job's code, its schedule or `PriceRefreshRun`'s columns (a sibling branch edits a query inside `Prices::Refresh`; don't touch that file).
- At most 3 statements on the prices database and at most 31 run rows a page.
- Core files name no collectible, source or marketplace, comments included (`app/models/prices/**`, and the page's files once they are in `spec/price_source_core_spec.rb`'s list).
- Every new public class, module and method has a YARD summary (`.claude/rules/code-documentation.md`); no braces in comments outside backticks.
- CSS uses token variables only, in `app/assets/stylesheets/wyrms_hoard/additions.css`, above the reduced-motion block, which stays last. No new JavaScript.
- Copy is sentence case, no exclamation marks, no "we".
- Test first. Spec types are tagged explicitly; multi-expectation examples use `:aggregate_failures`; no `sleep`.
- One commit per task, `<type>(132): <message>`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; write the message to a file and run `git commit -F <file>` as its own call; `git add` as its own call; never `--no-verify`.
- Tests: targeted `bin/rspec <files>` only inside a task, never two runs at once. `bin/ci checks` and `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` are the worker's in verification. A full or system-wide run needs a slot from the coordinator and is never a task's.
- Never run: `bin/rails console`/`c`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, `sqlite3`, `curl` with a body or a method, `kamal deploy|rollback|setup`. Never edit `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**`, `.claude/settings*.json`.
- Never read, search or edit: `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, the repository's `deploy/`.

## Review Focus

1. **A missed day at a page boundary** is stated once, below the last row of the newer page. Pinned in T2: "states the days between a page's last run and the next page's first, once".
2. **Days are the UTC date of `started_at`**, not `run_on` (nil on early skips) and not the order of anything else; today is never missed. Pinned in T2: "counts days by the UTC date a run started".
3. **The guard's message is cut after its first sentence**, taken from a real refresh so a change to the message is caught. Pinned in T1: "cuts the ceiling guard's real message after its first sentence".
4. **The page's work is bounded.** Pinned in T3: "sends the prices database the same statements for 1 and 200 runs".
5. **Every status renders with nothing measured**, and a stored source that no build registers is not read. Pinned in T4: "renders every status with nothing measured"; in T3: "names the source, counts its runs and links to Jobs".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1
**Files:** `app/models/prices/failure_reason.rb`, `app/models/prices/run_log.rb`, `spec/models/prices/failure_reason_spec.rb`, `spec/models/prices/run_log_spec.rb`
**Interfaces:**
- Consumes: `Catalog::Pagination.for(total_count:, requested_page:, per_page:)`, `PriceRefreshRun`, `PriceSource`, `Prices.sources`, `Prices.source_class(key)`.
- Produces:
  - `Prices::FailureReason.sentence(error, collectible_type) -> String`
  - `Prices::RunLog.new(page: nil, now: Time.current)`; `#source -> PriceSource, nil`; `#collectible_type -> String, nil` (`Prices.source_class(source.key).collectible_type`, nil without a source; no statement); `#total -> Integer`; `#pagination -> Catalog::Pagination`; `#entries -> Array<Prices::RunLog::Entry>`
  - `Prices::RunLog::Entry = Data.define(:run, :missed_above, :missed_below)` (each missed value a `Range<Date>` or nil)
  - `Prices::RunLog.missed_days(later, earlier) -> Range<Date>, nil` (the dates strictly between two dates)
  - `Prices::RunLog::PER_PAGE = 30`

**Test cases:**
- `words an interrupted run` — Given the error "interrupted", when worded, then "Interrupted before it finished."
- `gives the dates strictly between two days` — Given 20 Dec and 17 Dec 2026, when asked, then 18 Dec to 19 Dec; given 18 and 17 Dec, then nil.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/prices/failure_reason.rb
# Why a price refresh run failed, in plain words for the price log (spec 132 decision 8). The run stores
# "<error class>: <message>"; this gives the sentence, and the page shows the stored text only as technical detail.
#
# @see file:prices.md
class Prices::FailureReason
  # The plain sentence for a failed run's stored error.
  #
  # @param error [String, nil] the run's `error`
  # @param collectible_type [String] the type of the run's price source, whose catalog source words its own errors
  # @return [String]
  def self.sentence(error, collectible_type) = raise(NotImplementedError)
end

# app/models/prices/run_log.rb
# One page of the price log: the registered price source's runs, newest first, with the days that had none (spec 132).
# Reads the prices database only, in at most three statements and at most PER_PAGE + 1 run rows, and writes nothing.
#
# @see file:prices.md
class Prices::RunLog
  # About a month of days with one run each (spec 132 decision 3).
  PER_PAGE = 30

  # One run of the page, with the days missed above it (only the page's newest run, against today) and below it (against
  # the next older run); each a range of dates or nil.
  Entry = Data.define(:run, :missed_above, :missed_below)

  # The calendar days strictly between two days.
  #
  # @param later [Date]
  # @param earlier [Date]
  # @return [Range<Date>, nil] nil when there is no day between them, or `later` isn't after `earlier`
  def self.missed_days(later, earlier) = raise(NotImplementedError)
end
```

```ruby
# spec/models/prices/failure_reason_spec.rb
require "rails_helper"

RSpec.describe Prices::FailureReason, type: :model do
  it "words an interrupted run" do
    expect(described_class.sentence("interrupted", "widgets")).to eq("Interrupted before it finished.")
  end
end

# spec/models/prices/run_log_spec.rb
require "rails_helper"

RSpec.describe Prices::RunLog, type: :model do
  describe ".missed_days" do
    it "gives the dates strictly between two days", :aggregate_failures do
      expect(described_class.missed_days(Date.new(2026, 12, 20), Date.new(2026, 12, 17))).to eq(Date.new(2026, 12, 18)..Date.new(2026, 12, 19))
      expect(described_class.missed_days(Date.new(2026, 12, 18), Date.new(2026, 12, 17))).to be_nil
    end
  end
end
```

Run `bin/rspec spec/models/prices/failure_reason_spec.rb spec/models/prices/run_log_spec.rb` and confirm both fail with `NotImplementedError`. Commit: `test(132): add the price log's contracts`.

## Wave 1: The page's logic

### Task T1: Failure sentences

**Files:**
- Modify: `app/models/prices/failure_reason.rb`, `spec/models/prices/failure_reason_spec.rb`

**Interfaces:**
- Consumes: `Catalog::FailureReason.for(message, collectible_type).sentence` (don't change that class), `Catalog::FailureReason::GENERIC`.
- Produces: `Prices::FailureReason.sentence` as in T0.

The table is spec "Failure sentences". An error with a class name is `"<class>: <message>"` (`Catalog::FailureReason::ERROR_TEXT` matches it). Match the guard by `Prices::Refresh::GuardError`, any class under `Zlib::` by prefix, the two configuration errors and `Prices::Sources::IntegrityError` by exact name; delegate the rest of the classed errors to `Catalog::FailureReason`; `interrupted` exactly; anything else, nil or blank included, is `Catalog::FailureReason::GENERIC`. Ask `Catalog::FailureReason` only for a classed error none of the rows here matched: its `.for` raises `ArgumentError` for an unregistered collectible type, so every example that delegates passes `"mtg"` or calls `use_widget_sources` first. The first sentence of the guard's message ends at the first full stop followed by a space or the end; without one, the whole message, capitalised, with a full stop added.

**Test cases:**
- `cuts the ceiling guard's real message after its first sentence` — Given a real `Prices::Refresh` run over widget sources, tagged `price_history: :full` (never write `Rails.configuration.x.price_history`: a guard fails on it): two `widget_entry` with `seed_price` each and a file quoting one of them (`use_widget_sources(records: ...)`), when the refresh raises and the failed run's `error` is worded, then it equals (here "1 of 2") "N of M current prices are missing from the file, more than the P percent a day may lose, so nothing was removed." with N, M and P built from the data and the constant.
- `shows the whole message of the guard that found no quote` — Given `"Prices::Refresh::GuardError: the file yielded no valid quotes (3 malformed), so nothing was written or removed"`, then "The file yielded no valid quotes (3 malformed), so nothing was written or removed."
- `words a damaged file, whatever its Zlib class` — `Zlib::GzipFile::Error`, `Zlib::DataError`, `Zlib::BufError`.
- `words each configuration and file error` — `Catalog::Sources::ConfigurationError`, `Prices::Sources::ConfigurationError`, `Prices::Sources::IntegrityError`.
- `uses the catalog page's sentences for the errors they share` — `Catalog::Sources::TransientError`, `RateLimitedError`, `IntegrityError`, `ActiveRecord::StatementTimeout`, `SQLite3::BusyException` equal `Catalog::FailureReason::REASONS`'s; and `MTG::Art::Decoder::Error` with `"mtg"` gives `MTG::Scryfall::Source.failure_reasons`'s sentence.
- `says an unexpected error stopped it otherwise` — `"NoMethodError: undefined method"`, nil, "" and free text all give `GENERIC`, and no sentence of the table contains "::".

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2
**Depends on:** T0
**Wave:** 1

### Task T2: The run log

**Files:**
- Modify: `app/models/prices/run_log.rb`, `spec/models/prices/run_log_spec.rb`

**Interfaces:**
- Consumes: `Prices.sources` (key => class name), `PriceSource.find_by(key:)`, `PriceRefreshRun` (`price_source_id`, `id`, `started_at`), `Catalog::Pagination`.
- Produces: the methods of T0's Produces.

`#collectible_type` is nil when no source row was found, otherwise the registered class's type. `PER_PAGE` is read where it is used (never copied to another constant or a default argument), so a spec can stub it. The source is the row of the one registered key (`Prices.sources.keys.min`); with none registered, or no row, `#source` is nil, `#total` 0 and `#entries` empty. Runs are ordered by `id` descending; read `PER_PAGE + 1` rows from the page's offset in one statement, the last only to judge `missed_below` of the 30th. A run's day is `started_at.utc.to_date`. `missed_above` is set only for the first entry of page 1, against `now.utc.to_date`. Memoise, so asking twice reads once.

Build rows with `PriceRefreshRun.create!` (there is no factory; 200 rows are one `insert_all`) on the registered source's row, `PriceSource.sync!(MTG::Scryfall::PriceQuotes)`.

**Test cases:**
- `lists the registered source's runs newest first` — Given three runs and one of a second `price_sources` row (created with an unregistered key), then three entries, newest first, `total` 3, and `collectible_type` "mtg".
- `is empty with no run and with no registered source` — Given no rows; and given `unregister_price_source`, with runs stored: `source` and `collectible_type` nil, `total` 0, no entries.
- `pages 30 runs and clamps a bad page` — Given 31 runs: page 1 has 30, page 2 the oldest; page "9" is page 2; "abc" is page 1.
- `counts days by the UTC date a run started` — inside `Time.use_zone("Pacific/Auckland")`, given runs started 17 Dec 23:30 UTC and 20 Dec 00:10 UTC, `run_on` nil on one and a far date on the other: `missed_below` of the newer is 18..19 Dec (local dates would give 19 only). Given consecutive days, several on one day, or a later `id` with an earlier day: nil.
- `states the days from the newest run to yesterday, never today` — inside the same zone, given `now: Time.zone.parse("2026-12-25 23:00 UTC")` (a zoned time, so a missing `.utc` is caught) and a newest run on 22 Dec: `missed_above` 23..24; newest on 24 or 25 Dec: nil; on page 2: nil.
- `states the days between a page's last run and the next page's first, once` — Given a gap between the 30th and 31st run: it is `missed_below` of page 1's last entry and `missed_above` of page 2's first is nil.
- `reads at most three statements and 31 rows` — Given 200 runs and a fresh log, when `source`, `total` and `entries` are read once under both subscribers at once: exactly 3 statements (`count_queries`), the sum of `payload[:record_count]` of `instantiation.active_record` for `PriceRefreshRun` is 31 (as `spec/models/prices/tracked_printings_timing_spec.rb` sums it), and no write (`write_statements_to("price_refresh_runs")` empty).

**Implements:** FR-1 | **Satisfies:** AC-1.8, AC-3.1 to AC-3.4, AC-4.1, AC-4.2
**Depends on:** T0
**Wave:** 1

## Wave 2: The page

### Task T3: Route, controller, list and paging

**Files:**
- Create: `app/controllers/admin/price_refreshes_controller.rb`, `app/helpers/price_refreshes_helper.rb`, `app/views/admin/price_refreshes/index.html.erb`, `app/views/admin/price_refreshes/_run.html.erb`, `spec/requests/admin/price_refreshes_spec.rb`
- Modify: `config/routes.rb` (inside `namespace :admin`: `resources :price_refreshes, only: :index`), `spec/requests/drawn_for_spec.rb` (the list "is these controllers and no other" gains `Admin::PriceRefreshesController` between `Admin::JobsController` and `Admin::SignUpSettingsController`), `spec/price_source_core_spec.rb` (a `let(:price_log_files)` for the controller, helper and two views, concatenated into `core_files`; an example "covers the price log's files"; the AC-1.9 example)

**Interfaces:**
- Consumes: T2's `Prices::RunLog`, `AdminOnly`, `AdminHelper#utc_time`, `catalog/_pagination` (`pagination:`, `link_params: {}`), `admin_jobs_path`, `number_with_delimiter`.
- Produces: `admin_price_refreshes_path`; `Admin::PriceRefreshesController#index` assigning `@log = Prices::RunLog.new(page: params[:page])`. Helper: `price_run_status(run) -> String`; `missed_days_sentence(range) -> String`.

Markup (classes are styled in T6):

- `main.c-main.c-runlog`; a `c-pagehead` with `h1` "Price refreshes", stats "<source name> · <N> run(s)" (only with a source), action "Jobs" (`a.c-btn`), repeated as `a.c-btn.c-btn--secondary.c-admin__add` as the catalog page does.
- No runs: `p.c-empty` with the spec's sentence, no list, no pager.
- Otherwise `ol.c-list.c-runlog__list`; a missed-days line is `li.c-runlog__gap`; a run is `li.c-runlog__run#price_refresh_run_<id>` with `div.c-runlog__head` (the start through `utc_time`, `span.c-runlog__status`). Then the pager.
- Put no `is-data` class on anything inside the list: `.c-list .is-data` doesn't wrap, and a long value would scroll the page sideways.
- Views ask the prices database nothing beyond `@log`: don't call `run.price_source`.

**Test cases:**
- `is for admins only` — an admin gets 200; a member 404; nobody is redirected to sign in, in an example also tagged `:public_catalog`.
- `lists each run with its start and status, newest first` — the four statuses (AC-1.3).
- `states missed days between runs and above the newest` — both wordings (AC-3.1, AC-3.3), with `travel_to`.
- `pages 30 runs` — "Page 1 of 2", a next link with `page=2`, the 31st on page 2 (AC-4.1).
- `says there is no run yet` — the sentence, no `ol`, no pager (AC-1.7).
- `names the source, counts its runs and links to Jobs` — a run of an unregistered source is not listed; both Jobs links have `href` `admin_jobs_path` (AC-1.8, AC-2.6).
- `sends the prices database three statements for 1 run and for 200` — `StatementRecorder`; its `database == "prices"` statements are 3 both times, none matches `/\A\s*(INSERT|UPDATE|DELETE)\b/i`, and `PriceRefreshRun` `record_count`s sum to 31 with 200 runs (AC-4.2, FR-1).
- In `spec/price_source_core_spec.rb`: `covers the price log's files`; `keeps to one registered price source, or the price log needs a choice of source` — matches of `/Prices\.sources\s*(\[[^\]]*\]\s*=(?!=)|=(?!=)|\.(merge!|store\b|update\b))/` in `app/`, `config/` and `lib/` are exactly one, with a failure message saying the price log page needs a choice of source (AC-1.9). The `mattr_accessor :sources, default: {}` line doesn't match.

**Implements:** FR-1 | **Satisfies:** AC-1.2, AC-1.3, AC-1.7, AC-1.8, AC-1.9, AC-3.1, AC-3.3, AC-4.1, AC-4.2
**Depends on:** T2
**Wave:** 2

## Wave 3: What a run says, and the way to it

### Task T4: Reasons, counts, size and figures

**Files:**
- Modify: `app/helpers/price_refreshes_helper.rb`, `app/views/admin/price_refreshes/_run.html.erb`, `app/views/admin/price_refreshes/index.html.erb` (pass `@log.collectible_type` to the row), `spec/requests/admin/price_refreshes_spec.rb`

**Interfaces:**
- Consumes: T1's `Prices::FailureReason.sentence`, T2's `Prices::RunLog#collectible_type`, T3's view and helper, `PriceRefreshRun#left_behind?(job_id: nil)`, `admin_jobs_path(status: "failed")`, `utc_time`, `number_with_delimiter`, `number_to_human_size`.
- Produces: helper `price_run_reason(run, collectible_type) -> String, nil` (the failure sentence, "Skipped: <error>", or the no-progress sentence); `price_run_counts(run) -> Array<String>`; `price_run_database_size(run) -> String, nil`; `price_run_figures(run) -> Array<Array(String, String)>` (a value may be the `<time>` element `utc_time` returns). Never `html_safe` or `raw`: the stored error is escaped by ERB.

The no-progress sentence, for a running run that is left behind: "No progress for N minutes. The next refresh closes it as interrupted." N is the whole minutes of `Time.current - run.updated_at`, floored.

Markup added to a run, in this order after the head: `p.c-runlog__reason` when there is one; `p.c-runlog__counts` (joined with " · ") when any; on a failed run a link "Failed jobs"; `p.c-runlog__size` "Prices database <size>" unless running; `details.c-runlog__details` with `summary` "Run details" and a `dl.c-details` with each pair in its own `div` (`dt`, `dd`), as `Details.md` draws it. A run with no figure has no `details` at all.

**Test cases:**
- `shows what a finished run changed` — 1,204 / 30 / 12 / 98,000, and "3 removals withheld" only when above 0 (AC-1.4).
- `shows the database size, "Not measured", or nothing while running` — 432_013_312 gives "412 MB" (AC-1.5).
- `lists each recorded figure in its format, and only those` — every column set, then a bare run (AC-1.6). Include "en, ja", "0.0 s", free pages × page size, "Technical detail" for a failed run and for a finished run with an error.
- `says why a run failed and keeps the class out of the line` — the row's text outside `details` holds the sentence and no "::", the details hold the stored error, and there is a link to `admin_jobs_path(status: "failed")` (AC-2.1, AC-2.2, AC-2.6).
- `escapes the stored error` — an error holding `<b>x</b>` is in the body escaped.
- `shows each skip reason as stored, with no counts` (AC-2.3).
- `says a running run has made no progress once it is left behind, and changes nothing` — `updated_at` 22 minutes old gives the sentence with 22; 5 minutes old none; the row is unchanged (AC-2.4, `travel_to`).
- `shows no counts for a failed or running run that counted nothing` (AC-2.5).
- `renders every status with nothing measured` — bare rows of each status, `interrupted` and `already running` included.

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-1.5, AC-1.6, AC-2.1 to AC-2.6
**Depends on:** T1, T3
**Wave:** 3

### Task T5: Navigation

**Files:**
- Modify: `app/views/layouts/_appbar.html.erb`, `app/views/mores/show.html.erb` (one link each, "Price refreshes", after "Catalog" and before "Jobs"), `app/jobs/prices/refresh_job.rb` (comment only), `spec/requests/admin/navigation_spec.rb` (the local `admin` list serves both selectors), `spec/requests/footer_spec.rb`, `spec/requests/catalog/visitors_spec.rb`, `spec/requests/admin/users_spec.rb`, `spec/requests/locations_spec.rb` (add `admin_price_refreshes_path` to their lists of admin pages)

**Interfaces:**
- Consumes: `admin_price_refreshes_path`.
- Produces: nothing.

The job comment has two stale sentences: "there is no button or task until the admin page (#367)" and "before #367 shows the runs". The page is read only, so there is still no button; say the runs are read at `/admin/price_refreshes` and that the failed job stays the place to retry. Change no code in that file.

**Test cases:**
- `links Price refreshes for an admin, after Catalog` — the lists of `navigation_spec` with the new row (AC-1.1); the member example stays as it is (AC-1.2).
- The extended lists of the three other specs pass: the page has the footer, a visitor sees no link to it, and it names no location or deck.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.1, AC-1.2
**Depends on:** T3
**Wave:** 3

## Wave 4: Styling, the design system and the current rules

### Task T6: Styles, component docs and browser checks

**Files:**
- Create: `docs/design-system/components/PriceRefreshLog.md`, `spec/system/admin_price_refreshes_spec.rb`
- Modify: `app/assets/stylesheets/wyrms_hoard/additions.css` (a block headed `/* ---------- Price refresh log (spec 132) ---------- */` above the reduced-motion block), `docs/design-system/README.md` (the App additions list: a line for spec 132), `docs/design-system/components/Details.md` (why this page writes "Not measured" and leaves unmeasured figures out, spec 132 decision 6), `docs/design-system/components/MorePage.md` (the new row in the markup and the list of admin links), `docs/design-system/previews/MorePage.html` (the same row), `spec/system/small_controls_touch_floor_spec.rb`

**Interfaces:**
- Consumes: T3's and T4's classes `c-runlog`, `__list`, `__run`, `__gap`, `__head`, `__status`, `__reason`, `__counts`, `__size`, `__details`; `system_sign_in_as`, `open_in_narrow_frame`, `within_narrow_frame`, `CoarsePointer` as the touch floor spec uses it.
- Produces: nothing.

The CSS block sits directly above the reduced-motion heading, with a blank line before its own heading. Its comments and rules cite no spec number but 132 (guards count others' numbers in the whole file), use no quote characters and no `!important`. `.c-list li` (specificity 0,1,1) sets `display:flex`, a min-height and padding, so the row rules need at least that: `.c-runlog__list > .c-runlog__run { display:block; min-height:0; padding:var(--space-3) 0; }` and `.c-runlog__list > .c-runlog__gap` (block, no min-height, `ink-muted` on `surface-sunken`, `space-2` padding). Text in the head, reason, counts, size and summary wraps anywhere; the status word is semibold; `.c-runlog__details > summary` has the `focus` ring, and inside `@media (pointer: coarse)` the rule `.c-runlog__details > summary { min-height:var(--touch-floor); box-sizing:border-box; }`.

The touch floor audit (`spec/system/small_controls_touch_floor_spec.rb`): add to `pages`, in the admin context, `"price refreshes" => { path: admin_price_refreshes_path, wide: [ [ ".c-pager .c-btn--sm", "Next" ] ] }`; `stub_const("Prices::RunLog::PER_PAGE", 1)` beside the other stubs; two runs of the registered source in `make_fixtures` (for example `finish_price_run(on:)` twice); and the page's second page in `second_pages` for "Previous". Every example that loops over `pages` then judges this page at 1280px and 360px, so run the whole file.

**Test cases:**
- `never scrolls sideways at 360px and 375px` — Given a failed run with a long unbroken error, a long `source_version`, every figure set and a missed day, when opened in the narrow frame with details closed and opened, then it fits (AC-4.3).
- `opens a run's details with scripting off` — in a context of its own, `before { driven_by :rack_test }` before the sign-in; a figure is absent (default visibility), `find("summary", text: "Run details").click`, then it is present (AC-1.6). Don't use `visible: :all`.
- `gives the details summary 44px on a coarse pointer` — `inject_coarse(needs: ...)` naming the summary rule's selector, then measure it.
- The whole touch floor spec passes with the new page.
- `spec/design_system_files_spec.rb` and `spec/design_system_tokens_spec.rb` pass.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.6, AC-4.3
**Depends on:** T4, T5
**Wave:** 4

### Task T7: The current rules

**Files:**
- Modify: `docs/architecture/prices.md`, `CLAUDE.md` (the app's: the price sentences that say #367 is to come, and the admin pages bullet gets one line pointing to `prices.md`), `docs/specs/README.md` (a row for spec 132: Approved, areas Prices, plan present), `README.md` (the app's: under the catalog and jobs pages, one bullet for the price refreshes page; "Both pages are for admins only" becomes true of all three)

**Interfaces:**
- Consumes: the built page.
- Produces: nothing.

In `prices.md`: the Scope paragraph; a section "What an admin reads" (the address, the one source and the guard, the missed-day rule, the database size's "Not measured", where the failure sentences live, the bounds, that history figures of runs before spec 119 are not shown), each statement with its spec criterion; "What an operator sees when the job fails every day" no longer says there is no page; the "Errors and their fates" invariant's reason becomes: a failed job is what an admin sees without opening the log and is where the run is retried, neither of which the log does; `Prices::RunLog::PER_PAGE` (30, spec 132 decision 3) in the Named constants table; a Sources entry and a distillation log row ("spec 132's pull request").

**Test cases:**
- Verified by reading (`.claude/rules/testing.md`: no RSpec over prose), recorded in `verification.md`; `bin/ci checks` passes.

**Implements:** FR-2 | **Satisfies:** FR-2
**Depends on:** T4, T5
**Wave:** 4

## Wave 5: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 5

- The worker's own, not an implementer's: merge `origin/main` (not before: the coordinator's direction); add `admin_price_refreshes_path` to the admin pages' list in `spec/requests/drawn_for_forms_spec.rb`, which spec 127 rewrote; run `bin/ci checks`, `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and the touched system specs, then the Opus implementation review and `verification.md`.
- The full `bin/ci` is the push hook's, in a slot the coordinator grants.
