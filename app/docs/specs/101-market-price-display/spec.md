# Feature 101: A Card's Market Price on Its Page and in the Collection

**Type:** architectural
**Status:** Approved by the coordinator under the maintainer's delegation (2026-12-23), after two Mode A review rounds (Fable 5.2); the maintainer ruled decision 4 (option A) on 2026-12-23
**Version:** 0.3.4
**Created:** 2026-12-23
**Last Updated:** 2026-12-23
**Branch:** `101-market-price-display`
**Plan:** retired in `af3ae174d505243f1967910647970e6b7ef94fef`; read it with `git show af3ae174d505243f1967910647970e6b7ef94fef^:docs/specs/101-market-price-display/plan.md`
**Issue:** [#369](https://github.com/plainprogrammer/wyrmshoard/issues/369) (labels `app`, `design-system`, `theme: prices`; 1.0 milestone)
**Builds on:** [`prices.md`](../../architecture/prices.md) (the prices database and the daily refresh: its first reader), [spec 081](../081-prices-database-in-backup/spec.md), [spec 085](../085-price-source-contract/spec.md), [spec 089](../089-daily-price-refresh/spec.md), [research 083](../083-non-english-printing-prices/research.md) and [ruling 41](../../../../docs/roadmap.md#2026-11-13-prices-on-non-english-printings-research-083) (the English twin), the [price data design](../../superpowers/specs/2026-11-13-price-data-design.md) ("Display in 1.0"), [spec 038](../038-currency-per-account/spec.md) (an account's currency), [spec 023](../023-signed-out-catalog-browsing/spec.md) (the open catalog), [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`catalog-core.md`](../../architecture/catalog-core.md), the [design system](../../design-system/README.md)
**Supersedes:** spec 085 decision 1's list of what a source provides (it gains two members, decisions 3 and 5); spec 038 decision 2's last paragraph and FR-4's "must not call the instance default when showing a price", as far as a visitor's market price reads the instance default through `Account` (decision 4); `prices.md`'s "whether to show 0.00 is the display's (#369)" (decision 7)
**Areas it will change:** [prices](../../architecture/prices.md) (the reader, the display rules, the contract's new member), [collection and lots](../../architecture/collection-and-lots.md) (the table's Market column), [catalog core](../../architecture/catalog-core.md) (the card page's price block and the twin's index), the [design system](../../design-system/README.md) (a `MarketPrice` component)
**Frozen:** the current rules are in [`prices.md`](../../architecture/prices.md) (whole spec: the reader, the display rules, the two contract members), [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (the table's Market column and its hidden band) and [`catalog-core.md`](../../architecture/catalog-core.md) (the card page's price block and the twin's index); see the [specs index](../README.md)

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.3.4 | 2026-12-23 | Implementation review round 2 (the coordinator's ruling under the maintainer's delegation): the Market column and the table's note are hidden for a container of 640 to 899px, not 799px, because a row with a paid price, a three-digit market price or a long card name outgrew its container from 800px; a table of 640 to 899px shows no market price (the card page does); decision 8 and AC-2.8 (PATCH) |
| 0.3.3 | 2026-12-23 | Implementation review round 1: a twin's price in the phone line is followed by its tag ("$3.10 English printing"), since the cell that carries the tag is hidden on a phone; decision 8 and AC-4.9 (PATCH, a Ruling in progress.md) |
| 0.3.2 | 2026-12-23 | Execution (T10, system specs): the Market column and the table's note are hidden for a container of 640 to 799px, because the column's width pushed the table past its container there and the #208 and spec 048 sizings of that band could not give it (11 existing table-fit examples failed); the price shows in the phone line below 640px and in the column from 800px. Decision 8 and AC-2.8 (PATCH, a Ruling in progress.md) |
| 0.3.1 | 2026-12-23 | Plan review: Interface Contracts brought into line with decisions 1, 3 and 8 (the reader's `#offered?`, `#loaded?` and notes without the currency sentence, the shared card-page builder, the reading's fields); the composed source line is the helper's, from the stored row's name; the phone line puts the price before the place; AC-5.11 says a registered source offers prices (PATCH) |
| 0.3.0 | 2026-12-23 | Review round 2 (Fable 5.2, APPROVE WITH CHANGES, not re-reviewed: two rounds is the limit): the quick-add refusal's card page builds the reader too; the latest finished run has a tie-break; every entry is passed, a lot with no finish included, and the reader says whether prices are offered and loaded; the currency sentence is the helper's, from the reading's fallback flag; a source's currencies must be among the 20; the twin statement's shape, the source row versus the class, the kept index and the core guard's file list are written; fixes of wording |
| 0.2.0 | 2026-12-23 | Review round 1 (Fable 5.2, REVISE): the reader is loaded by the controller from the page's (entry, finish) pairs, and the bulk refusal re-renders build it too (decision 1); only registered sources are read, the unregistered fallback is dropped (decisions 1 and 3); the twin rule is a source declaration, `reference_language`, not a core constant (decision 5); a composite index serves the twin lookup (Data Model); a price needs its language in the as-of run's languages and a series declared today (decision 6); a type with no source shows nothing, a source with no finished run shows a note (decision 7); a retired twin still counts; the currency owner, the visitor and what options B and C change are written out (decision 4); acceptance criteria fixed and added; decision 4 ruled option A by the maintainer (2026-12-23), the sentence reads "Shown in US dollars; not converted to GBP." |
| 0.1.0 | 2026-12-23 | First draft. Decision 4 (what an account whose currency is neither USD nor EUR sees) is pending the maintainer's ruling; the recommendation is written in |

---

## Problem Statement

The instance records Scryfall's market prices every day (specs 081, 085, 089) and nothing reads them. A collector looking at a card, or at their collection, can't see what it trades for, and the data the maintainer moved into 1.0 for exactly this use is invisible. The reader must also keep the rules the data was built under: prices are global and live in a file of their own that no query joins to the primary, a price names its source and its date, a non-English printing shows its English twin's price labelled as such (ruling 41), and no price is ever behind payment.

**Outcome (issue #369):** a collector sees a card's market price on its card page and on their collection's rows, with where it comes from and its date; an anonymous visitor of an open catalog sees the same on the card page.

## Goals

- The card page shows the printing's market price for each of its finishes, with its source, what the price is and the date it is current as of, to a visitor of an open catalog, a free account and a paid one alike.
- A collection table row shows the price for the row's finish (never the lot's condition or language), with the source and date once for the page.
- One reader of the prices database, for any page that later needs a price (#368's history, a wish list's prices), that answers a whole page in a bounded number of queries and joins nothing across the two files.
- A non-English printing shows its English twin's price for the same finish, named as the English printing's (ruling 41).
- Every absence is explained: a finish with no price, a printing with none, an instance with no refresh yet.

## Non-Goals

- **Totals, estimated value, value of a lot or of the collection, charts, history, alerts** (the issue; design non-goals). A row's price is one copy's market price; the row does not multiply it by its quantity.
- **A price by condition or language** (the source has one price per finish).
- **Converting between currencies**, a rate source, or any network call during a render (spec 038 non-goals; `external-data-and-portability.md`).
- **A price in the collection grid's tiles, in search results, on the printings list, on a deck page or in the card page's "Your copies" table.** The issue names the card page and the collection's rows; the table is the collection's rows. The grid's tile aggregates several lots of a printing in several finishes and shows no price paid either (spec 038 decision 8).
- **Sorting or filtering the collection by market price.** The price lives in another file: a sort would need a join across the two (`prices.md` invariant) or a fetch of the whole collection.
- **Prices in the export, the import or a backup beyond what spec 081 already holds** (`data-portability.md`).
- **A stale-data warning or a setting that hides prices.** The date is the honesty (decision 6); #370 documents the operator's side.
- **Refusing a source by `hosted_paid_allowed?`** (`prices.md`: nothing does yet; hosted mode is #392).

## Users and Context

**Primary users:** a collector on the card page and the collection's table view, on a phone or a desktop; a visitor of an open catalog (`WYRMS_HOARD_PUBLIC_CATALOG`) on a card page.
**Secondary users:** an operator, who sees nothing new except that the prices database now has a reader; a later issue that reads prices (#368).
**Usage context:** a request that renders HTML from the local databases. Nothing calls Scryfall.
**Vocabulary:** *price* is one printing's market price of one finish in one currency from one source; *as of* is the day the source's latest finished refresh read its file; *twin* is the English printing with the same set and collector number (ruling 41). Glossary terms (series, current price, quote, reported on) are `prices.md`'s.

## Decisions

### 1. A reader in the core, loaded by the controller from the page's pairs

`Prices::Reader` is a plain Ruby object under `app/models/prices/` (core: it names no collectible, source or marketplace, `spec/price_source_core_spec.rb`). A controller builds it with `Prices::Reader.read(wants, currency:)`, where `wants` is the page's `[entry, finish]` pairs (the card page's printing with each of its finishes; every lot of the table with its finish, a lot with no finish included and given no reading: the reader still sees its entry, so it can tell a page with no source from a page with unpriced rows). It runs every statement then, in a fixed number whatever the pairs: a view only looks a reading up with `#reading(entry, finish)`, a hash lookup, and runs no statement (`.claude/rules/hotwire.md`). Statements:

1. the twin entries of the pairs' entries (decision 5), from the primary database; skipped when no entry has a twin to look for;
2. `CurrentPrice` rows of the entries and their twins, by `catalog_entry_id` (the table's key, `WITHOUT ROWID`, `prices.md`), in the prices database;
3. the `PriceSource` rows and 4. the `PriceSeries` rows (two small tables, read whole);
5. the latest finished run of each source (decision 6), one statement for all sources.

The twin statement is `catalog_set_id IN (…) AND number IN (…) AND language = ?` on the composite index, narrowed to the exact (set, number, kind) pairs in Ruby (an `OR` of pairs would grow with the page and defeat the plan). Besides the readings, the reader answers `#offered?` (some pair's collectible type has a registered source: the block and the column appear only then) and `#loaded?` (every offering source has a finished run: otherwise "Market prices haven't been loaded yet."), both built at load.

No statement joins, attaches or subqueries across the two files; entry ids travel as values (`prices.md` "Nothing crosses the two files"). Only the printings the page asks about are read, so a price row that names an entry the primary lacks is never read. The reader reads the sources registered for the entry's collectible type in key order (`Prices.sources_for`) and takes the first that has a price for the series, never blending two (design anti-goal); a row of a source no build registers gives no reading (the source is not refreshed, so its prices are frozen). A series is read only if the source class declares it today (`prices.md`: a series no longer declared goes stale with no marker).

The pages that re-render the collection with a refusal (`Collections::SelectionsController`, `Collections::BulkRemovals::UndosController`, through `CollectionListing#prepare_collection_at`) show the same table, so the reader is built where the table is: in `prepare_collection`, for the table view only (the grid has no price, non-goals). The card page is re-rendered too, by `Catalog::QuickAddsController#render_full_lot` (a quick add refused for a full lot), so one shared builder serves it and `EntriesController#show`.

A `Prices::Reading` carries `cents`, `currency`, `asked_currency`, `label` (the series label alone, decision 3), `source_name`, `source_url` and `attribution` (from the stored source row), `as_of` (a Date), `twin` (the entry the price is of, or nil) and `twin_name` (the reference language's name when a twin is used). `Reading#fallback?` is true when its currency isn't the one asked for (decision 4). `#notes` is the distinct source lines of the page's readings in the order the pairs were asked, each with its series label, source name, link, attribution, date and the shown and asked currency codes (no sentence: the helper writes it), for the table's note and the card page's source line; it is built at load, not at render, and the helper writes the currency sentence from it (a visitor's and an account's differ, and only the view knows which it is: `collector?`).

**Alternatives not chosen:** a `has_many` from `Catalog::Entry` to `CurrentPrice` (a cross-database association that invites the join the invariant forbids and an N+1 on lists); caching prices in the primary (a copy of data with a second source of truth, and daily writes to the primary, the design's anti-goal); loading on first use from the view (statements in a render, and a note that depends on render order).

### 2. Which price a row or finish shows

The series is chosen by the finish asked for and the currency shown (decision 4). Condition and language play no part, except that a printing of a language the source prices through another printing looks its price up under that one (decision 5). A lot with no finish (unspecified) shows no price: guessing a finish would show a number that might be another product's. The card page asks for the finishes the printing lists, in the vocabulary's order (`finishes_for`), so a finish it doesn't list is never asked; a table row asks for the lot's finish whatever the printing lists (a lot is validated against it already), and a finish the source has no series for has no reading. An etched price is read like any other when the source quotes one.

### 3. The label comes from the source: a new member of the contract

A page says what a price is ("TCGplayer market price via Scryfall"). The price tables hold the source's name and attribution but not what each series means, and core code can't name a marketplace. So `Prices::Sources` gains a required member, `.series_label(series)`, a non-blank String for each declared series ("TCGplayer market price" for Scryfall's USD series, "Cardmarket price" for its EUR ones), and the helper composes "`<series_label>` via `<source name>`" with the name of the stored row. `Prices::Sources.verify!` checks that every declared series has one. `series_label` of a series the source doesn't declare raises `ArgumentError`. The wording is code that ships with the build, as the attribution is (`prices.md`: no migration seeds text). The source's name, attribution and address are read from the stored `price_sources` row (a correction takes effect at the next sync, `prices.md`), `series_label` and `reference_language` from the registered class, and the address is checked as `https` again at render.

The source's `attribution` text appears once on the card page, under the prices (the contract says it is "the text a page shows beside this source's prices"), and the source's name in the source line, on the page and in the table's note, links to `attribution_url` with `rel="noopener"` when the source has one and is plain text when it hasn't.

**Alternatives:** a `label` column on `price_series` (series are global and shared between sources, so one label per series is wrong for a second source); building the label from the attribution paragraph (a sentence, not a label); a fallback to the stored name for an unregistered source (rejected in decision 1: its prices are never read).

### 4. Currency: what an account sees (ruled by the maintainer, 2026-12-23)

The source quotes USD and EUR; an account's currency may be any of the 20 of spec 038 (issue #369's open question). **Ruled: option A.** An account whose currency is neither USD nor EUR sees the USD price written with its code, "$1.42 USD", and the line "Shown in US dollars; not converted to GBP." (its own code). The rules:

- A price is never converted (no rate source: spec 038 non-goal) and never written with a symbol it isn't in (spec 038 relabels the collector's own prices paid, which are theirs; a market price is the source's).
- The reader is given the currency to show (`currency:`) and answers in a currency that a declared series of the source has: the given one when some series has it, else the first currency the source declares, which for Scryfall is USD. The caller never maps currencies; the reader owns the fallback. A price in a currency other than the one asked for is written with its symbol and its code ("$1.42 USD"), and the source line gains the sentence, with the shown currency's name from `WyrmsHoard::Currency::NAMES` (a new table of the 20 supported codes' English names, "US dollars", "euros" and the rest, kept equal to `SYMBOLS` by a spec) and the asked currency's code.
- A source may declare any three-letter currency (`Prices::Sources::CURRENCY`), but this instance can write only the 20: a guard spec fails when a registered source declares a series outside `WyrmsHoard::Currency::SYMBOLS`.
- An account in USD sees the USD series, an account in EUR the EUR series, written "$1.42" and "€1.30", with no sentence, and no fallback between them (a missing EUR price is not replaced by a USD one: they are different markets).
- A **visitor** has no account and is shown what a new account on the instance would start with (`Account.default_currency_code`, a class method beside the attribute's default), under the same rule; a visitor of an instance defaulting to GBP reads "Shown in US dollars." (no "converted" clause: there is no account currency to refuse). This supersedes spec 038 decision 2's last paragraph and its guard as far as that one reading goes; the guard still fails on any other read of `x.default_currency` outside `Account` and its initializer.

**Alternatives not chosen (the maintainer's options):** B, no price with a line for 18 of the 20 currencies; C, both prices labelled, two numbers per finish where a row has room for one.

### 5. A printing of a language the source prices through another printing (ruling 41)

The twin rule is a fact about one source's file (research 083: Scryfall gives a non-English printing with an English twin no price of its language), so the source declares it: `.reference_language`, the second new member of the contract, a `Prices::Sources::Language` (a code and a name) or nil. It names the language whose printing's price stands for the other languages' printings of the same set and collector number, and is nil when the source prices each language. Scryfall's source answers `Language.new(code: "en", name: "English")`. A later source that prices each language answers nil and its prices are shown as they are.

The reader applies it for the entries of a collectible type whose first source declares one: an entry whose language isn't that language looks for the entry with the same set (`catalog_set_id`), the same `number`, the same `kind` and the reference language, **retired or not** (a retired twin is still the printing whose price was copied; where more than one matches, an active one first, then the lowest id). If one exists, the reading is the twin's price for the same finish and its `twin` is that entry; a finish the twin has no price for has no price (the twin's other finish is a different product). If none exists, the entry's own price is used, with no twin. The stored rows are unchanged (they carry what the file carries, the copied EUR included: spec 085 decision 5).

The page says so: the price is labelled "English printing" (a card page line "Price of the English printing, `<set> <number>`"; a row's cell carries the tag "English printing"); the language's name comes from the declaration, so the core says "the English printing" without knowing the language. The wording names the printing, not a marketplace's language, because Cardmarket may price one product across languages (research 083, inferred, not verified). A lot's own language doesn't change its price; the tag says why. The twin shares the entry's set, so its set label is the entry's own: no statement.

### 6. "As of" is the source's latest finished refresh, not the row's date

`current_prices.reported_on` is the day the price was last written, not the day it was last confirmed (`prices.md`: unchanged writes nothing). A price that hasn't moved in a week would read "as of" a week ago while being current. So the date a price is current as of is the `run_on` of the source's latest **finished** run (`PriceRefreshRun.finished`), found for every source in one statement. Two finished runs can share a `run_on` (a same-day file with another version or language set is applied, `prices.md`), so "latest" is the greatest `id` among the finished runs, which is also the greatest `run_on` (an older file is skipped, never finished); its `languages` are the ones the check below reads. A source with prices and no finished run has no reading: a date can't be told, and a price with no date is not shown. Skipped and failed runs don't move the date. A failed run may have written rows newer than the label; that is accepted, as `prices.md` accepts it (the label is never newer than what the page shows). The date is written "Nov 12" in the current year and "Nov 12, 2025" in another, in UTC, the day Scryfall's file is dated; specs fix the clock.

A price is current as of that run only if the run read it: an entry whose language isn't among that run's `languages` (a comma-separated string) has no reading (the language was dropped; its prices have gone stale with no marker on their row, `prices.md`). A twin is read in the reference language, which every run reads (the catalog source always adds it), and the check applies to the twin's language.

### 7. What isn't shown, and what is said

- A price of 0 cents is no price (`"0.00"` is a quote of 0 cents: spec 085 decision 6; a market price of nothing is an absence).
- A finish with no price reads "No price" on the card page and "—" in a row (the table's mark for no value, as `lot_price`). A printing with no priced finish reads "No market price for this printing."
- A printing whose collectible type has **no registered price source** shows no price block and the table no Market column: the instance has no prices to explain. (Only the card page's block and the column are omitted; nothing says "not loaded".)
- A type **with** a source and no finished run yet reads "Market prices haven't been loaded yet." on the card page, in the Market column's note under the table, and its cells read "—".
- A printing with no listed finishes shows "No market price for this printing."

### 8. Where it appears

- **Card page** (`catalog/entries#show`): a price block in the item's body after the details and before the collector's stats, shown whether or not the viewer is a collector, so the open catalog's visitor sees it; it lists the printing's finishes in the vocabulary's order, each with its price; then the source line (label, "as of", the twin's note, the currency sentence) and the attribution. A visitor of a catalog that isn't open is sent to sign in, as today.
- **Collection table:** a "Market" column after "Paid" (`is-num is-opt`), one price per row for the row's finish, and a note under the table: the source line once. On a phone width, where "Paid" and the other optional columns are hidden, the price is in the line under the name, after the finish, condition and language and before the place (spec 033 AC-2.2 keeps the place last), and a row with no reading adds nothing to the line. A twin's price in that line is followed by the same tag ("$3.10 English printing"), because the cell that carries the tag is hidden on a phone. Bulk mode and the refusal re-renders show the same prices (`_lot_cells` is the table's alone). The column isn't sortable. It, and the note under the table, are hidden for a table container of 640 to 899px: the other columns need about 531px at 640px (#208), the place line gives only from 700px (spec 048), and a row with a paid price, a three-digit market price or a long card name needs about 850px, so no width in that band is left for a column of about 90px; the price is in the line under the name below 640px and in the column from 900px, and a table of 640 to 899px shows no market price (the card page does).
- Nowhere else (non-goals).

### 9. A design-system component

The block and the cell are one new pattern, `MarketPrice` (`c-price`), documented in `docs/design-system/components/MarketPrice.md` with a preview in `docs/design-system/previews/`, its CSS in `wyrms_hoard/additions.css` from tokens, and its README entry (the issue carries the `design-system` label). It follows the design system's voice: sentence case, exact numbers, status never by colour alone.



## User Stories

All date criteria fix the clock (`travel_to`, UTC) so "the current year" is anchored; all examples use a finished refresh run unless they say otherwise.

### Story 1: A price on the card page

**As a** collector, or a visitor of an open catalog
**I want** the card page to show what this printing is worth in each finish
**So that** I know the market before I buy, sell or add a copy.

- [ ] **AC-1.1** Given a printing with a nonfoil USD price of 142 cents and a foil one of 310, a finished refresh of Nov 12 and an account in USD, When the account opens the card page, Then the page lists "Nonfoil $1.42" and "Foil $3.10" in the finish order and the source line "TCGplayer market price via Scryfall · as of Nov 12".
- [ ] **AC-1.2** Given the same data and an open catalog (`:public_catalog`) whose default currency is USD, When an anonymous visitor opens the card page, Then it shows the same prices, source line and date, and no account data is read.
- [ ] **AC-1.3** Given the same data, When an account of each role opens the page, Then all see the same prices; a guard spec fails on `hosted_paid_allowed`, a role or an admin test in the reader and the price views (no plan exists in the schema; the guard says one never will be read).
- [ ] **AC-1.4** Given the source has an attribution text and an `https` address, When the card page shows a price, Then the attribution text is on the page once and the source's name in the source line links to the address with `rel="noopener"`; given the source has no address, Then the name is plain text.
- [ ] **AC-1.5** Given a printing whose finishes are nonfoil and foil, with only the foil priced, When the page renders, Then it reads "Nonfoil No price" and the foil's price.
- [ ] **AC-1.6** Given a printing with an etched finish and a quoted etched price, When the page renders, Then the etched price is listed after foil.
- [ ] **AC-1.7** Given a catalog that is not open and a visitor, When they open a card page, Then they are sent to sign in, as before.
- [ ] **AC-1.8** Given a quick add refused because the lot is full (`Catalog::QuickAddsController#render_full_lot`), When the HTML fallback re-renders the card page with 422, Then it shows the same price block as the page does.

### Story 2: A price on the collection's rows

**As a** collector
**I want** each row of my collection table to show the market price of its finish
**So that** I see what a copy trades for next to what I paid.

- [ ] **AC-2.1** Given lots of one printing in nonfoil and in foil with different prices, in different conditions and languages, When the table renders, Then each row shows the price of its own finish, whatever its condition and language.
- [ ] **AC-2.2** Given a lot with no finish, or of a finish the source has no price for, When the table renders, Then its cell reads "—".
- [ ] **AC-2.3** Given a table with priced rows, When it renders, Then a note under it gives the source line once ("TCGplayer market price via Scryfall · as of Nov 12") and the column header is "Market".
- [ ] **AC-2.4** Given a phone width (390 px) and a priced row, When the table renders, Then the price is in the line under the row's name and the Market column is not shown, as the Paid column isn't.
- [ ] **AC-2.5** Given bulk mode (`?view=table&bulk=1`) and a refused bulk action whose 422 page re-renders the table (`Collections::SelectionsController`, `Collections::BulkRemovals::UndosController`), When each renders, Then the rows show the same prices.
- [ ] **AC-2.6** Given a row of quantity 3, When it renders, Then its price is one copy's price, not three times it.
- [ ] **AC-2.7** Given the grid view, When the collection renders, Then no tile shows a price and the reader runs no statement.
- [ ] **AC-2.8** Given a table container of 640 to 899px (frames of 735 to 994px), When the table renders, Then the Market column and the note under the table are not shown and the table is no wider than its container; given 900px of container or more (a 995px frame), Then the column is shown and the table, with a place, a tagged price, a paid price of 12.00, a three-digit market price and a long card name, is no wider than its container.

### Story 3: The account's currency

**As a** collector whose account has a currency
**I want** prices in my currency where the source has one, and a clear answer where it hasn't
**So that** I'm never shown a figure in a currency it isn't in.

- [ ] **AC-3.1** Given an account in EUR and a printing with a EUR price of 130 cents and a USD price, When the card page and the table render, Then the EUR series is shown, written "€1.30", labelled "Cardmarket price via Scryfall", with no sentence, and the USD price is not shown.
- [ ] **AC-3.2** Given an account in EUR and a printing with a USD price and no EUR one, When it renders, Then the finish shows no price (no substitution of USD).
- [ ] **AC-3.3** Given an account in GBP and a USD price of 142 cents, When the card page renders, Then it shows "$1.42 USD", never "£1.42", and the source line adds "Shown in US dollars; not converted to GBP."
- [ ] **AC-3.4** Given an account in GBP, When the table renders, Then each price reads "$1.42 USD" and the note under the table adds the same sentence once.
- [ ] **AC-3.5** Given a visitor of an instance whose default currency is GBP, When the card page renders, Then it shows "$1.42 USD" and "Shown in US dollars." with no "converted" clause.
- [ ] **AC-3.6** Given the files of the reader and the price views, When a guard spec reads them, Then none calls `currency_unit` or `Current.account`, and the only reads of the instance default are `Account`'s and the initializer's plus `Account.default_currency_code` (decision 4).
- [ ] **AC-3.7** Given `WyrmsHoard::Currency::NAMES`, When its guard spec runs, Then it has a non-blank name for exactly the codes of `SYMBOLS`; and every currency a registered source's series declares is one of them.

### Story 4: A printing priced through another printing

**As a** collector of Japanese cards
**I want** a Japanese printing to show a price that says what it is
**So that** I don't read the English card's price as the Japanese one's.

- [ ] **AC-4.1** Given a Japanese printing and its English twin (same set, number and kind) with a foil USD price, and none on the Japanese printing's own row, When its card page renders, Then the foil reads the twin's price with "Price of the English printing, `<set number>`" as `set_number` writes it.
- [ ] **AC-4.2** Given the same pair and a Japanese foil lot, When the table renders, Then the row shows the twin's foil price with the tag "English printing".
- [ ] **AC-4.3** Given a Japanese printing whose twin has no price for the finish asked, When it renders, Then there is no price for that finish (the twin's other finish is not lent).
- [ ] **AC-4.4** Given a Japanese printing with no twin and a price of its own, When it renders, Then it shows its own price with no tag.
- [ ] **AC-4.5** Given a Japanese printing with a twin and a stored EUR price copied from the twin's, When it renders for an account in EUR, Then it shows the twin's price once, tagged.
- [ ] **AC-4.6** Given a retired English twin, When the Japanese printing renders, Then the twin's price is shown, tagged; given an active and a retired twin, Then the active one is used.
- [ ] **AC-4.7** Given a source whose `reference_language` is nil, When a non-English printing renders, Then its own price is shown and no twin is looked up (no twin statement).
- [ ] **AC-4.8** Given a page of English entries only, When the reader runs, Then it issues no twin statement.
- [ ] **AC-4.9** Given a phone width (390 px) and a Japanese foil lot priced through its English twin, When the table renders, Then the line under the row's name reads the price followed by "English printing", before the place.

### Story 5: Absence and freshness

**As a** collector
**I want** a missing or old price explained
**So that** I don't take a gap for a fault or an old number for today's.

- [ ] **AC-5.1** Given a finished run of Nov 12 and a later failed run of Nov 13, When a page renders, Then the date is "Nov 12".
- [ ] **AC-5.2** Given a price row last written on Nov 5 (`reported_on`) and a finished run of Nov 12, When it renders, Then the date is "Nov 12", not "Nov 5"; given a run of Nov 12 of last year and today in this year, Then it reads "Nov 12, 2025".
- [ ] **AC-5.3** Given a source with price rows and no finished run, When the card page renders, Then it reads "Market prices haven't been loaded yet.", the table's note says the same and its cells read "—".
- [ ] **AC-5.4** Given a price of 0 cents, When it renders, Then it is shown as no price.
- [ ] **AC-5.5** Given a printing with no price in any finish, or with no listed finish, When the card page renders, Then it reads "No market price for this printing."
- [ ] **AC-5.6** Given a price row of a source that no build registers, When a page renders, Then it gives no reading and raises nothing.
- [ ] **AC-5.7** Given a price row whose printing isn't in the catalog, When any page renders, Then nothing about it appears and nothing raises.
- [ ] **AC-5.8** Given a collectible type with no registered price source, When its card page and a table of its lots render, Then the page shows no price block, no note and no Market column, and nothing raises.
- [ ] **AC-5.10** Given two finished runs of the same day, the later with another language set, When a page renders, Then the later run's `languages` decide which entries have a reading.
- [ ] **AC-5.11** Given a table of lots that all have no finish, When it renders, Then the Market column and note show (a registered source offers prices) and every cell reads "—".
- [ ] **AC-5.9** Given a price row of a series the source no longer declares, or of an entry whose language isn't among the latest finished run's `languages`, When it renders, Then it gives no reading.

### Story 6: One reader, bounded

**As a** maintainer
**I want** the reader to be one object that costs a fixed number of statements
**So that** no page grows an N+1 and the two files stay apart.

- [ ] **AC-6.1** Given a collection table page of a few lots and a page of many lots, both holding a non-English lot that has a twin and priced rows, When each is loaded, Then the two requests run the same number of statements (`spec/requests/query_counts_spec.rb`).
- [ ] **AC-6.2** Given the card page of a printing with prices and a non-English printing with a twin, When it is loaded with few and with many lots, Then the statement count is the same.
- [ ] **AC-6.3** Given any page that reads prices, When its statements are recorded, Then no statement mentions a table of the other file, and rendering the view runs no statement of the reader's.
- [ ] **AC-6.4** Given `Prices::Reader`, `Prices::Reading`, the `MarketPrice` helper and the price partials, When `spec/price_source_core_spec.rb` runs (its file list gains the helper and the partials), Then they name no collectible, source or marketplace.
- [ ] **AC-6.5** Given a source class with no `.series_label` for a declared series, or no `.reference_language`, When `PriceSource.sync!` verifies it, Then it raises `Prices::Sources::ConfigurationError` naming the member; `series_label` of an undeclared series raises `ArgumentError`; the spec support's fake source gains both members; Scryfall's source gives "TCGplayer market price" for its USD series, "Cardmarket price" for its EUR ones and `Language(en, English)`.
- [ ] **AC-6.6** Given a render, When prices are read, Then no network call is made (WebMock blocks any).
- [ ] **AC-6.7** Given the twin statement, When its plan is explained, Then it uses the composite index on `catalog_entries`; the migration is reversible, safe on an instance with data, and an upgrade proof passes.
- [ ] **AC-6.8** Given a lot of another account, When its collection pages are requested, Then the response is the same 404 as before (tenancy unchanged).

### Story 7: Both themes, phone and wide

- [ ] **AC-7.1** Given the card page and the collection table, When each renders in light and dark at 1280 px and 390 px, Then prices, source line and note are readable at 4.5:1 contrast and nothing overflows, with screenshots in `verification.md`.
- [ ] **AC-7.2** Given the `MarketPrice` doc and preview, When the design-system guard specs run, Then the component is listed in the README and its CSS uses only token variables.

## Functional Requirements

### FR-1: Read prices through `Prices::Reader` only

**Must:** every page that shows a price gets its readings from the reader, loaded by the controller; the reader reads the prices database by printing ids and the primary database for twins, in separate statements.
**Must not:** join, attach or subquery across the files; call a source over the network; read `Current.account` (it takes the currency as an argument, so a job or another page can use it); write.

### FR-2: Render from prepared locals

**Must:** the view looks readings up on the prepared reader; the cell and the block take a `Prices::Reading`.
**Must not:** query in a view or a partial (`.claude/rules/hotwire.md`).

### FR-3: Nothing is behind payment

**Must:** the same readings for every viewer of a page.
**Must not:** read a role, a plan or `hosted_paid_allowed?`.

## Design and Contracts

### Data Model

One migration on the primary database: a composite index on `catalog_entries (catalog_set_id, number, language)`, because the existing index is on `catalog_set_id` alone and the twin lookup (up to 120 sets of a table page, each holding hundreds of entries) would filter every entry of each set. It is reversible, a plain `add_index` safe to run on boot, and adds no uniqueness (two active matches are possible in principle, so the lookup's order decides: decision 5). The old index on `catalog_set_id` becomes a redundant prefix and is kept, so the migration only adds. No table or column of the prices database changes; the reader reads `current_prices`, `price_sources`, `price_series` and `price_refresh_runs`. `db/schema.rb` changes with the index; the export format, its version and the backup are unchanged.

### Interface Contracts

- **`Prices::Sources.series_label(series)`** (new, required, class method of a source): a non-blank String for each declared series. **`Prices::Sources.reference_language`** (new, required): a `Prices::Sources::Language` (code, name) or nil. Both are written in `Prices::Sources`' comment, the contract's one home, and `verify!` checks them.
- **`WyrmsHoard::Currency::NAMES`** and **`Account.default_currency_code`** (decision 4).
- **`Prices::Reader.read(wants, currency:)`** to a reader; **`#reading(entry, finish)`** to a `Prices::Reading` or nil; **`#offered?`** (some pair's collectible type has a registered source) and **`#loaded?`** (every offering source has a finished run); **`#notes`** the page's distinct source lines (series label, source name, link, attribution, date, shown and asked currency; the sentence is the helper's). Safe for an empty `wants` (no statement). Documented with `@param`, `@return` and its statement count.
- **Routes, controllers, params:** none new. `Catalog::EntriesController#show` and `Catalog::QuickAddsController#render_full_lot` (through one shared builder) and `CollectionListing#prepare_collection` (the table view only) build the reader.
- **Views:** `catalog/entries/_price.html.erb` (the block), `collections/_lot_cells.html.erb` (the cell), the table's header and note, a `MarketPrice` helper for the formatting.

## Non-Functional Requirements

### Performance

- Five statements for the reader at most, independent of the number of lots, entries, printings or sources: twins, current prices, sources, series, latest finished runs. A page with nothing to look a twin up for skips the first.
- One `IN` list of at most 240 ids (120 rows and their twins) on the table.

### Security

- Prices are global data: no account scopes them and the reader never takes an account. Another account's lot is still a 404 (AC-6.8).
- Output is escaped; the source address is rendered as a link only when it is an `https` URL (the contract's rule), with `rel="noopener"`.

### Reliability

- A page renders when the prices database has no row, no run or an unregistered source. A missing prices file is the start check's (spec 086).

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A source with no finished refresh yet | No price; "Market prices haven't been loaded yet." (card page, table note) |
| A collectible type with no price source | No block, note or column |
| Printing has no price row | "No market price for this printing." |
| One finish has no price | "No price" on the card page, "—" in a row |
| Price row of an unregistered source, an undeclared series or an unread language | No reading |
| Price of 0 cents | Treated as no price |
| Lot without a finish | "—" |
| Account currency not USD or EUR | The USD price with its code and the sentence (decision 4) |

## Open Questions

None. Decision 4 was ruled by the maintainer on 2026-12-23.

## Out of Scope (Future Considerations)

- A price in the grid's tiles, the printings list, search results and the deck page.
- A per-condition or per-language price, charts, history, alerts, totals and value (#368 and later).
- A second source's labels and a choice between sources.
- Prices that follow a printing Scryfall merges (#371).

## Changelog

See the table at the top.
