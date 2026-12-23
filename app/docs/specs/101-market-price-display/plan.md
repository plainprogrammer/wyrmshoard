# Implementation Plan: A Card's Market Price on Its Page and in the Collection

**Goal:** Deliver spec 101 (51 acceptance criteria): `Prices::Reader`, the two new price source contract members, the card page's price block and the collection table's Market column, with a `MarketPrice` design-system component, for every viewer of an open catalog and every account.
**Spec:** docs/specs/101-market-price-display/spec.md (v0.3.1, Approved 2026-12-23)
**Decisions:** none new (no ADR: the decisions are the spec's; the area docs carry the rules, as for specs 085 and 089)
**Created:** 2026-12-23

## Global Constraints

- Run every command from `app/`. One test run at a time in this worktree (the databases are shared). A targeted `bin/rspec <file>[:line]` of request, model or helper specs needs no slot; any `spec/system/` run of more than a few files, `bin/ci`, `bin/ci rspec` and any `git push` need the coordinator's slot (`bin/ci checks`, `bin/ci fast` and targeted runs do not). Tasks run one after another, never two test runs at once, whatever their wave.
- The suite command per task: `bin/rspec <the task's spec files>` expecting `0 failures`; after each Ruby edit `bin/rubocop -a <files>`. The gate at the end is `bin/ci checks` (the rubyzip advisory on `main` is #531's, not this branch's) and `bin/ci fast`.
- Every example that renders a date fixes the clock with `travel_to` (UTC), so "Nov 12" does not turn into "Nov 12, 2026" in 2027.
- Test first: every task starts with its failing examples. Tag spec types explicitly (`type: :request`, `type: :model`, `type: :system`); `:aggregate_failures` on multi-expectation examples. Specs set currency and build facts through factories, never ENV; an open catalog is `:public_catalog`.
- Core files (`app/models/prices/**`, and the new helper and partial) name no collectible, source or marketplace, comments included (`spec/price_source_core_spec.rb`). Collectible words live in `MTG::Scryfall::PriceQuotes`.
- No statement joins, attaches or subqueries across the primary and prices files; the reader runs at most five statements and the views run none (spec decision 1, FR-1, FR-2).
- No price is converted, and an amount is never written with a symbol of a currency it isn't in (spec decision 4, AC-3.5, AC-3.6).
- Comments follow `.claude/rules/code-documentation.md`: new and changed public code has a summary (the why, `@param`, `@return`, side effects and statement counts for the reader); `bin/yard doc` builds with no warning; no `{…}` outside backticks.
- UI follows the design system: token variables and `c-*` classes only; the new pattern gets `docs/design-system/components/MarketPrice.md`, a preview and a README entry; sentence case, no emoji, exact numbers (`wyrms-hoard-design-system` skill).
- Released migrations are never edited; the new one is reversible and only adds an index.
- Commits: one per task, `<type>(<scope>): <message>` per `docs/git-convention.md`, ending with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`; one git operation per shell call; the message in a file and `git commit -F`.

## Pre-implementation checks

- Simplicity: three components (the reader and its contract members; the card page's block; the table's column) plus a small component for the display kit. Complexity notes: the migration (T3) and `WyrmsHoard::Currency::NAMES` (T2) exist because the spec's twin lookup and the maintainer's sentence need them; each is a few lines.
- Anti-abstraction: Active Record and Rails helpers used directly; `Prices::Reading` and `Note` are `Data` values the reader hands to views, not a parallel model chain.
- Integration-first: Wave 0 writes the reader's interface and its failing contract examples before any implementation.

## Review Focus

1. **"As of" is the latest finished run, not the row's date.** A wrong date puts an old day on a current price. Pinned in T4: test case "as of is the latest finished run, not reported_on".
2. **Nothing crosses the two files, and a view runs no statement.** A join or a lazy load breaks the prices invariant and the query guard. Pinned in T9: test cases "no statement of a price page mentions the other file's tables" and "rendering the view runs no statement of the reader's".
3. **The twin rule's edges.** A retired twin, a finish the twin lacks and two matches each have a stated answer. Pinned in T5: test cases "a finish the twin lacks gets no price", "a retired twin still counts", "an active twin beats a retired one" and the cross-product case.
4. **Statement count independent of lots, with twins on the page.** The twin statement is conditional, so the guard's two runs must both hold one. Pinned in T9: test case "table statements are the same for few and many lots with a twin".
5. **The refusal re-renders show the same prices.** Two controllers re-render the table and one the card page, outside the pages' own actions. Pinned in T7 and T8: test cases "full-lot quick add re-render shows the price block", "a refused selection re-render shows prices" and "the bulk undo re-render shows prices".

## Wave 0: Contracts and Stubs

Wave 0 is the only place fenced code is allowed.


### Task T0: Reader interface, spec helper and failing contract examples

**Implements:** FR-1 | **Satisfies:** AC-6.4 (stubs under the core guard)
**Files:** Create `app/models/prices/reading.rb`, `app/models/prices/reader.rb`, `spec/support/market_price_helpers.rb`, `spec/models/prices/reader_contract_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: `Prices::Reading`, `Prices::Reader::Note`, `Prices::Reader.read(wants, currency:)`, `#reading`, `#offered?`, `#loaded?`, `#notes` (signatures below), and the spec helpers in `spec/support/market_price_helpers.rb` (module `MarketPriceHelpers`, which builds on `PriceRefreshHelpers`' `series_row` and writes through `PriceSource.sync!`, never through the fake source): `seed_market_price(entry, cents, finish: "nonfoil", currency: "USD", kind: "market", source: MTG::Scryfall::PriceQuotes, on: Date.new(2026, 11, 12)) -> CurrentPrice` (syncs the source row and the series, inserts the current price and its history row); `finish_price_run(on:, source: MTG::Scryfall::PriceQuotes, languages: "en", status: "finished") -> PriceRefreshRun`; `unregister_price_source(key = "scryfall")` (removes it from `Prices.sources` for the example and restores it after).

**Test cases:**
- `a reader answers nil for a pair it was not asked` — Given a reader built for one entry, when `reading` is called with another entry, then nil.
- `an empty page costs no statement` — Given `read([], currency: "USD")`, when it loads, then no statement runs and `offered?` is false.
- `a Reading and a Note both carry the stored row's attribution` — Given the stubs, then `Reading` and `Note` each have an `attribution` member (T4 fills both from the `PriceSource` row).
- `the helper seeds a price the reader can find` — Given `seed_market_price(entry, 142, finish: "nonfoil", currency: "USD")` and `finish_price_run(on: Date.new(2026, 11, 12))`, when the reader reads `[entry, "nonfoil"]`, then it returns a reading of 142 cents as of Nov 12 (fails until T4).

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/prices/reading.rb
# One price as a page shows it: what it costs, in which currency, what it is and who says so (spec 101 decision 1).
class Prices::Reading < Data.define(:cents, :currency, :asked_currency, :label, :source_name, :source_url, :attribution, :as_of, :twin, :twin_name)
  # @return [Boolean] whether the price is in another currency than the one asked for (spec 101 decision 4)
  def fallback? = currency != asked_currency
end

# app/models/prices/reader.rb  (stub; every public method raises NotImplementedError until T4)
class Prices::Reader
  Note = Data.define(:label, :source_name, :source_url, :attribution, :as_of, :currency, :asked_currency) # label is the series label alone; the helper writes "<label> via <source_name>"
  def self.read(wants, currency:) = raise(NotImplementedError)  # wants: Enumerable<[Catalog::Entry, String|nil]> -> Prices::Reader
  def reading(entry, finish) = raise(NotImplementedError)       # -> Prices::Reading or nil
  def offered? = raise(NotImplementedError)                     # some pair's type has a registered source
  def loaded? = raise(NotImplementedError)                      # every offering source has a finished run
  def notes = raise(NotImplementedError)                        # -> Array<Prices::Reader::Note>, distinct, in the order asked
end
```

Run `bin/rspec spec/models/prices/reader_contract_spec.rb` and confirm the examples FAIL. Commit: `test(101): add the reader's interface and contract examples`.

## Wave 1: Contract members, currency names, index

### Task T1: The two new price source contract members

**Implements:** spec decisions 3 and 5, FR-1 | **Satisfies:** AC-6.5, AC-3.7 (second clause)
**Files:**
- Modify: `app/models/prices/sources.rb` (contract comment, `CLASS_MEMBERS`, `verify!`, new `Language`), `app/models/mtg/scryfall/price_quotes.rb`, `spec/support/fake_price_source.rb`, `spec/models/prices/sources_spec.rb` (the existing contract spec; find it with `rg -l "Sources.verify!" spec`), `spec/models/mtg/scryfall/price_quotes_spec.rb`, `spec/models/prices_spec.rb` (the registered-sources example gains: every currency a registered source declares is among `WyrmsHoard::Currency::SYMBOLS`)
- Create: `spec/models/mtg/scryfall/price_quotes_labels_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `Prices::Sources::Language = Data.define(:code, :name)` (both non-blank Strings, validated on build, `ArgumentError` otherwise); a source class answers `.series_label(series) -> String` (non-blank; `ArgumentError` for a series it doesn't declare) and `.reference_language -> Prices::Sources::Language | nil`; `Prices::Sources.verify!` raises `ConfigurationError` naming `series_label` or `reference_language` when missing or wrong (`series_label` checked for every declared series; `reference_language` must be nil or a `Language`); `MTG::Scryfall::PriceQuotes.series_label` answers "TCGplayer market price" for its three USD series and "Cardmarket price" for its three EUR series; `.reference_language` answers `Language.new(code: "en", name: "English")`; `FakePriceSource.series_label(series)` answers "Fake market price" when `series` is among the class's `.series` **as read at call time** (so `FakePriceSource.with(series: …)` and `use_widget_sources(series:)` keep working) and raises `ArgumentError` otherwise, and `.reference_language` answers nil.

**Test cases:**
- `verify! names a missing series_label` — Given a class lacking `.series_label`, when verified, then `ConfigurationError` mentions `series_label`.
- `verify! refuses a blank label for a declared series` — Given `.series_label` answering "" for a series, then `ConfigurationError`.
- `verify! refuses a reference_language that is not a Language or nil` — Given it answers "en", then `ConfigurationError`.
- `series_label of an undeclared series raises ArgumentError` — Given Scryfall's source and a series of another kind, then `ArgumentError`.
- `Scryfall labels every declared series` — Given its six series, then each label is a non-blank String and USD ones read "TCGplayer market price", EUR ones "Cardmarket price".
- `Scryfall's reference language is English` — then `Language(code: "en", name: "English")`.
- `Language refuses a blank code or name` — then `ArgumentError`.
- `PriceSource.sync! still works for the fake source and for a fake with its own series` — Given the updated `FakePriceSource` and `FakePriceSource.with(series: [...])`, when synced, then no error.
- `every registered source declares only supported currencies` — Given `Prices.sources`, then each declared series' currency is a key of `WyrmsHoard::Currency::SYMBOLS`.

**Depends on:** Wave 0
**Wave:** 1

The contract's comment in `Prices::Sources` is updated in this task (the one home of the contract); the existing specs that build a source class by hand (`FakePriceSource.with(...)`, `PriceRefreshHelpers#use_widget_sources`) keep passing because the fake answers both members.

### Task T2: Currency names and the instance default for a visitor

**Implements:** spec decision 4 | **Satisfies:** AC-3.7 (first clause), AC-3.6 (default read)
**Files:**
- Modify: `lib/wyrms_hoard/currency.rb`, `app/models/account.rb`, `spec/currency_reads_spec.rb`
- Create: `spec/lib/wyrms_hoard/currency_names_spec.rb`, `spec/models/account_default_currency_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `WyrmsHoard::Currency::NAMES` (frozen Hash of the 20 codes of `SYMBOLS` to their English plural names such as "US dollars", "euros", "pounds sterling"); `Account.default_currency_code -> String` (the code a new account starts with, the same value as the `currency` attribute's default; the one read of `x.default_currency` outside the initializer stays in `app/models/account.rb`).

**Test cases:**
- `NAMES has a non-blank name for exactly the codes of SYMBOLS` — Given the two tables, then their keys are equal and every value is a non-blank String.
- `Account.default_currency_code is what a new account starts with` — Given an instance default of EUR, when `Account.new.currency` and `Account.default_currency_code` are read, then both are "EUR".
- `the currency reads guard still passes` — Given the whole tree, then only `app/models/account.rb` and the initializer read `x.default_currency`.

**Depends on:** Wave 0
**Wave:** 1

### Task T3: A composite index for the twin lookup

**Implements:** spec Data Model | **Satisfies:** AC-6.7 (migration part)
**Files:**
- Create: `db/migrate/<timestamp>_add_set_number_language_index_to_catalog_entries.rb`, `spec/migrations/catalog_entries_twin_index_spec.rb`
- Modify: `db/schema.rb` (dumped by the migration)

**Interfaces:**
- Consumes: nothing.
- Produces: index `index_catalog_entries_on_set_number_language` on `catalog_entries (catalog_set_id, number, language)`; the existing `catalog_set_id` index is kept; `change` is reversible and uses no application model (`.claude/rules/sqlite-and-migrations.md`).

**Test cases:**
- `the index exists on the three columns in order` — Given the schema, then `connection.indexes("catalog_entries")` includes it with columns `[catalog_set_id, number, language]` and no unique flag.
- `the old catalog_set_id index is still there` — then it is listed.
- `ruby script/upgrade/guard.rb passes` — run as a step of the task's verification (the guard names no index). The upgrade proof itself (`bin/upgrade-smoke`) is CI's image job; its result is recorded in `verification.md`, not run here.

**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The reader

### Task T4: `Prices::Reader` and `Prices::Reading` without the twin rule

**Implements:** FR-1, spec decisions 1, 2, 4, 6, 7 | **Satisfies:** AC-1.1 (data part), AC-3.1 to AC-3.3, AC-5.1 to AC-5.4, AC-5.6 to AC-5.11 (reader parts), AC-6.3 (no cross-file statement), AC-6.4
**Files:**
- Modify: `app/models/prices/reader.rb`, `app/models/prices/reading.rb`, `app/models/price_refresh_run.rb` (one class method for the latest finished run of each source), `spec/models/prices/reader_contract_spec.rb` (becomes the reader's spec), `spec/support/market_price_helpers.rb`
- Create: `spec/models/prices/reader_spec.rb`

**Interfaces:**
- Consumes: T1's `series_label` and `Language`; T2's `Account.default_currency_code` is not read here (the caller passes `currency:`); T0's stubs; `Prices.sources_for(type)`, `Prices.source_class(key)`, `CurrentPrice`, `PriceSource`, `PriceSeries`.
- Produces: `Prices::Reader.read(wants, currency:)` (a `Reader`, loaded, at most five statements: current prices, sources, series, latest finished runs, and the twin statement of T5, none for an empty `wants`); `#reading(entry, finish)`, `#offered?`, `#loaded?`, `#notes` as in T0; `PriceRefreshRun.latest_finished(source_ids) -> Hash{Integer => PriceRefreshRun}` (greatest `id` among finished runs per source, one statement); a `Reading` (with `twin_name`, the source's `reference_language.name` when a twin is used, set by T5) built per decisions 2, 4, 6 and 7 (the asked currency if a declared series has it, else the source's first declared currency, `asked_currency` carrying the asked one; the first registered source in key order with a price; a series the class declares today only; `as_of` the latest finished run's `run_on`; no reading when the source has no finished run, when the entry's language isn't in that run's comma-separated `languages`, when cents is 0, when the source key isn't registered, or the finish is nil).

**Test cases:**
- `as of is the latest finished run, not reported_on` — Given a price row with `reported_on` Nov 5 and a finished run of Nov 12, when read, then `as_of` is Nov 12.
- `a failed run does not move the date` — Given finished Nov 12 and failed Nov 13, then Nov 12.
- `the later of two same-day finished runs decides the languages` — Given two finished runs of one day, the later with languages "en,ja", then a Japanese entry has a reading; and with the later "en", none.
- `no finished run gives no reading and loaded? is false` — Given rows and no finished run, then nil, `offered?` true, `loaded?` false.
- `a price of 0 cents is no reading` — then nil.
- `a series the source no longer declares gives no reading` — Given a stored series the class doesn't declare, then nil.
- `an unregistered source gives no reading` — Given a row of a source key no build registers, then nil and no error.
- `a printing the catalog lacks is never read` — Given a price row for an unknown entry id, then no reading for any asked entry and no error.
- `the asked currency is used when a series has it` — Given EUR asked and both series priced, then the EUR reading with `fallback?` false.
- `a currency the source lacks falls back to its first declared currency` — Given GBP asked and a USD price, then USD, `asked_currency` "GBP", `fallback?` true.
- `EUR asked with no EUR price does not use USD` — then nil.
- `a registered source with no price_sources row is offered but not loaded, and raises nothing` — Given the MTG source registered and no `sync!` yet (a fresh instance, as every existing request spec is), then `offered?` true, `loaded?` false, nil readings.
- `a reading and a note both carry the stored row's name, address and attribution` — Given a synced source whose row is then corrected, then the Note shows the row's text.
- `an entry of a type with no source is not offered` — then `offered?` false and nil readings.
- `a lot with no finish asks nothing but its entry counts for offered?` — Given only `[entry, nil]` pairs of a type with a source and a finished run, then `offered?` true, `loaded?` true, `reading` nil.
- `notes are distinct and in the order asked` — Given two rows sharing source, series and date, then one Note.
- `the whole load issues the stated statements and none names a primary table` — Given a page of three entries, then at most five statements and none on the prices connection names `catalog_entries`.

**Depends on:** T1, T2, T3
**Wave:** 2
On a page that mixes two collectible types, one with a finished run and one without, what `#loaded?` says is not decided (one type exists today); it answers false unless every offering source has a finished run, and the spec's later types decide the wording.
Documentation: `Prices::Reader` summary states the statements it runs, `@param wants`, `@return`, that it needs no `Current.account`, and links `@see file:prices.md`.

## Wave 3: The twin rule

### Task T5: The twin lookup in the reader

**Implements:** spec decision 5 | **Satisfies:** AC-4.1 to AC-4.8 (reader parts), AC-6.7 (the plan uses the index)
**Files:**
- Modify: `app/models/prices/reader.rb`, `spec/models/prices/reader_spec.rb`
- Create: `spec/models/prices/reader_twin_spec.rb`

**Interfaces:**
- Consumes: T4's reader, T1's `reference_language`, T3's index.
- Produces: in `Reader.read`, for pairs whose source declares a `reference_language`, one statement `catalog_set_id IN (…) AND number IN (…) AND language IN (the reference languages of the pairs)` on `Catalog::Entry` (retired included), narrowed in Ruby to the exact `(catalog_set_id, number, kind)`; the chosen twin is the active one first, then the lowest id; an entry already of the reference language is its own; `Reading#twin` is the twin `Catalog::Entry` with its `set` association set to the entry's own set when that is loaded (no statement; the reader never loads it); a finish the twin has no price for gives no reading; a language not read by the as-of run is checked on the twin's language; no twin statement when no pair needs one.

**Test cases:**
- `a non-English entry with a twin reads the twin's price` — Given Japanese and English printings of one set, number and kind, and an English foil price, then the Japanese foil reading's cents is the twin's and `twin` is the English entry.
- `a finish the twin lacks gets no price` — Given the twin priced only nonfoil, when the Japanese foil is read, then nil.
- `a retired twin still counts` — then the reading exists with that twin.
- `an active twin beats a retired one` — then the active entry is `twin`.
- `no twin means its own price, untagged` — Given no English match and its own price, then `twin` is nil and the price is its own.
- `a copied EUR is shown once, as the twin's` — Given the Japanese entry's own stored EUR row (copied) and the twin's, when read for EUR, then the twin's price with `twin` set.
- `a source with no reference language looks up no twin` — Given a fake source answering nil, then no twin statement runs and the own price is read.
- `an English-only page issues no twin statement` — then the statement count is one less than with a Japanese entry.
- `the twin statement uses the composite index` — Given `EXPLAIN QUERY PLAN` of the twin statement, then its detail mentions `index_catalog_entries_on_set_number_language`.
- `the twin shares the entry's set object` — Given an entry whose set is loaded, then reading `twin.set` runs no statement.
- `the narrowing drops the cross product` — Given set A number 5 and set B number 7 asked, and English printings A-7 and B-5 but not A-5 or B-7, then neither asked entry has a twin.
- `a printing of another kind is not a twin` — Given an English entry of the same set and number but another `kind`, then no twin.

**Depends on:** T4
**Wave:** 3

## Wave 4: The display kit

### Task T6: `MarketPrice` component, helper and the controller concern

**Implements:** FR-2, spec decisions 3, 4, 7 and 9 | **Satisfies:** AC-3.3 to AC-3.5 (wording), AC-7.2
**Files:**
- Create: `app/helpers/market_price_helper.rb`, `app/controllers/concerns/price_viewing.rb`, `docs/design-system/components/MarketPrice.md`, `docs/design-system/previews/MarketPrice.html`, `spec/helpers/market_price_helper_spec.rb`
- Modify: `app/assets/stylesheets/wyrms_hoard/additions.css` (a block "Market price (spec 101)": `c-price`, `c-price__row`, `c-price__finish`, `c-price__amount`, `c-price__source`, `c-price__tag`, `c-price__note`, tokens only), `docs/design-system/README.md` (the component in the lists), `spec/design_system_files_spec.rb` (a block guard like spec 021's)

**Interfaces:**
- Consumes: T4's `Reading`, `Note`; `WyrmsHoard::Currency` (`SYMBOLS`, `NAMES`); `Account.default_currency_code`.
- Produces:
  - `MarketPriceHelper#market_price(reading) -> String` ("$1.42", "€1.30"; with the code when `reading.fallback?`: "$1.42 USD");
  - `#market_price_source_line(note) -> ActiveSupport::SafeBuffer` ("TCGplayer market price via Scryfall · as of Nov 12", "Scryfall" a link with `rel="noopener"` when `source_url` is an `https` URL, plain text otherwise; "Nov 12" in the current year, "Nov 12, 2025" otherwise);
  - `#market_price_currency_sentence(note) -> String | nil` (nil when not a fallback; for a collector "Shown in US dollars; not converted to GBP."; for a visitor "Shown in US dollars."; the collector test is `collector?`);
  - `#market_price_twin_tag(reading) -> String | nil` (nil without a twin; otherwise "`<reading.twin_name>` printing", "English printing" for Scryfall's source);
  - `PriceViewing` (controller concern): `price_currency -> String` (the signed-in account's currency, else `Account.default_currency_code`; pinned by T7's and T8's request examples, the project has no controller specs) and `read_prices(wants) -> Prices::Reader`.
  - The `MarketPrice` doc with markup for the block (finish rows, source line, attribution), the table cell and note, the phone line, and the empty/absent states; a preview in light and dark at wide and phone widths.

**Test cases:**
- `market_price writes the symbol and no code in the asked currency` — then "$1.42" and "€1.30".
- `market_price adds the code for a fallback reading` — then "$1.42 USD".
- `the source line links only an https address` — Given a nil address, then the name is plain; given an http address, then plain.
- `the date drops the year in the current year only` — Given a fixed clock, then "Nov 12" and "Nov 12, 2025".
- `the currency sentence differs for a visitor and an account` — then the two wordings.
- `the market price block uses only tokens and sits in one block of additions.css` — as spec 021's guard does.
- `the MarketPrice doc and preview exist` — Given their paths, then both exist (the README's entry is read in review, not by RSpec: `.claude/rules/testing.md`; a deliberate deviation from AC-7.2's wording, recorded in `verification.md`).

**Depends on:** T4, T5
**Wave:** 4

## Wave 5: The two pages

### Task T7: The card page's price block

**Implements:** FR-1, FR-2, FR-3, spec decision 8 | **Satisfies:** AC-1.1 to AC-1.8, AC-3.1 to AC-3.5 (card page), AC-4.1, AC-4.5, AC-5.3, AC-5.5, AC-5.8 (card page)
**Files:**
- Create: `app/views/catalog/entries/_price.html.erb`, `app/controllers/concerns/card_prices.rb`, `spec/requests/catalog/card_page_prices_spec.rb` (with the existing `spec/requests/catalog/` card page specs re-run: every card page gains the note)
- Modify: `app/controllers/catalog/entries_controller.rb`, `app/controllers/catalog/quick_adds_controller.rb` (`render_full_lot`), `app/views/catalog/entries/show.html.erb`

**Interfaces:**
- Consumes: T6's `PriceViewing`, helpers and CSS; T4/T5's reader; `Catalog.collecting_for(type).finishes_for(entry)` through `@overview.vocabulary`.
- Produces: `CardPrices#prepare_card_prices -> Prices::Reader` (sets `@prices` and `@price_finishes`, reading the printing's finishes in the vocabulary's order, passing `[entry, nil]` when the printing lists none so the page can say "No market price for this printing.", and preloading the entry's `:set` when it isn't loaded, which the quick add's re-render needs); `catalog/entries/_price.html.erb` (locals `entry:, prices:, finishes:` where `finishes` is an array of `[key, label]` pairs from the vocabulary; renders nothing when `prices.offered?` is false; "Market prices haven't been loaded yet." when `prices.loaded?` is false; "No market price for this printing." when no finish is priced; each finish "Nonfoil $1.42" or "Nonfoil No price"; the source line, the currency sentence, the twin line "Price of the English printing, `<set number>`", the attribution once); both the entries `show` and the quick add's `render_full_lot` call `prepare_card_prices`.

**Test cases:**
- `shows each finish's price, the source line and the date` — Given AC-1.1's data and an account in USD, then "Nonfoil $1.42", "Foil $3.10" and "TCGplayer market price via Scryfall · as of Nov 12".
- `an anonymous visitor of an open catalog sees the same` (`:public_catalog`, default USD) — then the same text, and no `lots` statement.
- `every account sees the same prices` — Given a free and an admin account, then equal text.
- `the attribution text is shown once and the name links to the address` — then one occurrence and a link with `rel="noopener"`.
- `a printing that lists no finish reads No market price for this printing` (AC-5.5), and `the quick add's re-render of a card whose entry came without its set runs no extra statement for the twin's set`.
- `a finish with no price reads No price` and `a printing with no priced finish reads No market price for this printing`.
- `an etched price is listed after foil`.
- `a visitor of a closed catalog is redirected to sign in`.
- `a EUR account sees the EUR series, with no sentence` and `a EUR account with no EUR price sees no price (no USD substitution)`.
- `a GBP account sees $1.42 USD and the sentence` and `a visitor of a GBP-default instance sees the sentence without the converted clause`.
- `a Japanese printing shows the twin's price with the English printing line` and `a Japanese printing with a copied EUR for an EUR account shows the twin's price once, tagged` (AC-4.5).
- `a registered source with no sync yet shows Market prices haven't been loaded yet, and raises nothing`.
- `the signed-in account's currency, or the instance default for a visitor, decides the series` (the `price_currency` rule).
- `no finished refresh reads Market prices haven't been loaded yet`, `a type with no source shows no block`.
- `full-lot quick add re-render shows the price block` — Given a lot of 9,999 copies and a non-script POST, then 422 and the block is present.

**Depends on:** T6
**Wave:** 5

### Task T8: The collection table's Market column

**Implements:** FR-1, FR-2, spec decision 8 | **Satisfies:** AC-2.1 to AC-2.7, AC-3.1, AC-3.4, AC-4.2, AC-5.2, AC-5.3 (table), AC-5.8 (table), AC-5.11, AC-6.8
**Files:**
- Create: `spec/requests/collection_prices_spec.rb`
- Modify: `app/controllers/concerns/collection_listing.rb` (`prepare_collection`), `app/views/collections/show.html.erb` (where the table is rendered and its note), `app/views/collections/_table.html.erb`, `app/views/collections/_lot_cells.html.erb`, `app/views/collections/_bulk.html.erb` (it renders `collections/table` with strict locals), `spec/requests/collection_places_spec.rb` (its exact header list gains "Market"), `app/helpers/lots_helper.rb` (`lot_row_summary(lot, places:, reading: nil)` gains the price before the place; its comment, which says the place is last and the line has no price, is updated in the same commit), and the existing assertions on the phone line (`spec/requests/collection_table_spec.rb`, `spec/system/collection_row_place_spec.rb`) only where they name the line's full text; the existing `spec/requests/collection_*` specs are re-run

**Interfaces:**
- Consumes: T6's `PriceViewing`, helpers and CSS; T4/T5's reader; `CollectionTable#lots`.
- Produces: `prepare_collection` sets `@prices` (a `Prices::Reader` read from every lot's `[entry, finish]`, the lot with no finish included) for the table view only and `nil` for the grid; `_table` takes `prices:` and shows a `<th class="is-num is-opt">Market</th>` and, after the table, the note (the source line, the currency sentence, or "Market prices haven't been loaded yet.") only when `prices.offered?`; `_lot_cells` takes `prices:` and renders the cell `<td class="is-num is-opt">` (the price for one copy, with the twin tag where `twin` is set, or "—") and adds the price to the phone line under the name (`c-table__sub`) **after the finish, condition and language and before the place**, so the place stays last (spec 033 AC-2.2); a row with no reading adds nothing to the line, and the twin tag is not repeated there; the grid and its tiles are unchanged.

**Test cases:**
- `each row shows the price of its own finish` — Given nonfoil and foil lots of one printing in different conditions and languages, then each row its finish's price.
- `a lot with no finish, or a finish with no price, reads —`.
- `the note under the table names the source and date once` and `the header is Market`.
- `the phone line carries the price before the place` — Given a priced row in a location, then the `c-table__sub` text is `<set · number>, <finish>, <condition>, <language>, <price>, <place>` joined as the line is today, and the Market cell has the `is-opt` class; given no reading, then the line is exactly as today.
- `bulk mode shows the same prices`.
- `a refused selection re-render shows prices` — Given the bulk table and a selection refused with 422 (`Collections::SelectionsController`, nothing selected), then the table shows prices.
- `the bulk undo re-render shows prices` — Given a refused undo (`Collections::BulkRemovals::UndosController`), then the table shows prices.
- `no finished run: the note says so and every cell reads —` (AC-5.3).
- `a EUR account's rows read €1.30 with the Cardmarket label` (AC-3.1).
- `a row of quantity 3 shows one copy's price`.
- `the grid shows no price and reads nothing` — Given `view=grid`, then no price text and no statement on the prices connection.
- `a Japanese foil lot shows the twin's price tagged English printing`.
- `a GBP account's rows read $1.42 USD and the note carries the sentence once`.
- `a table of lots all without a finish still shows the column and note`.
- `no source for the type shows no column or note`.
- `another account's lot is still a 404` — then 404 as before.

**Depends on:** T6
**Wave:** 5 (files disjoint from T7)

## Wave 6: Guards

### Task T9: Statement counts and guard specs

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.3, AC-3.6, AC-6.1 to AC-6.4, AC-6.6, AC-6.7
**Files:**
- Modify: `spec/requests/query_counts_spec.rb`, `spec/price_source_core_spec.rb` (file list gains `app/helpers/market_price_helper.rb`, `app/views/catalog/entries/_price.html.erb`, `app/views/collections/_table.html.erb`, `app/views/collections/_lot_cells.html.erb`)
- Create: `spec/price_display_guard_spec.rb`

**Interfaces:**
- Consumes: T4 to T8.
- Produces: guard and count examples only; no production code (a failure found here is fixed in its owning task's files, with its commit named for the task).

**Test cases:**
- `table statements are the same for few and many lots with a twin` — Given a few lots and 30 lots, both holding a Japanese lot with a twin and priced rows, then equal counts.
- `the card page's statements are the same for few and many lots with a twin on the page`.
- `no statement of a price page mentions the other file's tables` — Given the statements of a table page and a card page recorded with their connection, then those on the prices connection name none of `catalog_entries`, `lots`, `catalog_sets`, and those on the primary name none of `current_prices`, `price_sources`, `price_series`, `price_refresh_runs`.
- `rendering the view runs no statement of the reader's` — Given a request, then no prices-connection statement follows the first byte of rendering (the count equals the count with the reader pre-loaded by the controller).
- `no network call is made` — Given WebMock's block, then the pages render.
- `the reader, reading, helper and partials call neither currency_unit nor Current.account and read no role or hosted_paid_allowed` (AC-1.3, AC-3.6) — Given the reader, reading, helper, the `_price` partial, `collections/_table.html.erb` and `collections/_lot_cells.html.erb` (`LotsHelper` stays out: `lot_price` reads `Current.account` for the price paid), then none matches `currency_unit`, `Current.account`, `hosted_paid_allowed`, `admin?` or `.role` (an ARIA `role=` attribute is not a match).
- `the core guard covers the helper and the three partials`.

**Depends on:** T7, T8
**Wave:** 6

## Wave 7: Both themes, phone and wide

### Task T10: System specs and screenshots

**Implements:** spec decision 9 | **Satisfies:** AC-7.1, AC-2.4
**Files:**
- Create: `spec/system/market_price_spec.rb`, `docs/specs/101-market-price-display/screenshots/*.png`, `docs/specs/101-market-price-display/verification.md` (the evidence section for the screenshots; the review is added at the end)

**Interfaces:**
- Consumes: T7, T8; `open_in_narrow_frame`, the theme attribute on `<html>`, `system_sign_in_as`.
- Produces: system examples and eight screenshots (the card page and the collection table, each light and dark, 1280 px and 390 px).

**Test cases:**
- `the card page shows its prices in light and dark at wide and phone widths` — Given priced data, then the block is visible, its text has no overflow and its text and the source line are present in each of the four combinations.
- `the collection table shows its Market column on a wide page and the price in the name line on a phone` — Given a 390 px frame, then the Market header is hidden and the price is in the line under the name; given 1280 px, then the column is visible.
- `a visitor of an open catalog sees prices on the card page` (`:public_catalog`).
- `contrast of the price text is at least 4.5:1 in both themes` — Given computed styles, then the ratio check passes (the helper of `spec/system/` that other specs use, or a small in-spec computation).
- `the page does not scroll sideways at 360 px`.
- The existing `spec/system/collection_table_spec.rb` and `spec/system/collection_row_place_spec.rb` run in the same slot, since T8 touched the table they drive.

**Depends on:** T7, T8
**Wave:** 7
A browser-suite slot is needed before running this task's file (the system file and the two existing table system specs are run once, after the coordinator's `go`; the screenshots follow the "PR screenshots workflow" memory: headless Firefox, `data-theme` set for light too, a short pause after a theme switch).

## Wave 8: Documents

### Task T11: Area docs, index, CLAUDE.md

**Implements:** all FRs | **Satisfies:** the issue's "area doc updated"
**Files:** Modify `docs/architecture/prices.md` (the reader, the display rules, the two contract members, as-of, the twin rule, currency, the statements; Sources and Distillation log), `docs/architecture/collection-and-lots.md` (the Market column), `docs/architecture/catalog-core.md` (the card page's block, the twin's index), `docs/specs/README.md` (row: status, areas, supersessions both directions), `CLAUDE.md` (the project status paragraph's prices sentence), `docs/design-system/README.md` (live status of `MarketPrice`).

**Interfaces:** documents only; each new statement carries its source (spec decision or criterion) inline.
**Test cases:** none (documents are verified by reading and recorded in `verification.md`, `.claude/rules/testing.md`); `bin/ci checks` (YARD, the old-name check, the comment ratchet) must pass.
**Depends on:** T10
**Wave:** 8
The `distill-feature` skill writes these at the end of the session; this task is its checklist, and the supersession lines (spec 085 decision 1, spec 038 decision 2 and FR-4, `prices.md`'s 0.00 line) are added to the spec index in both directions.

## Wave 9: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 9

- Run `bin/ci checks` and `bin/ci fast`, and the system file of T10 with the coordinator's slot; confirm they pass.
- Check every acceptance criterion of the spec against evidence in `verification.md` (spec, test, screenshot).
- Record the implementation review (an Opus read-only review) under `## Implementation review` in `verification.md`.
- Commit: `feat(101): complete a card's market price on its page and in the collection`.
