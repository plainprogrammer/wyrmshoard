# Implementation Plan: Prices on the Wish List

**Goal:** Each wish on the Wishlist shows today's market price, the "At or under your price" tag, and the list sorts by price within a limit.
**Spec:** docs/specs/124-prices-on-the-wish-list/spec.md
**Decisions:** none (no ADR)
**Created:** 2026-12-24

## Global Constraints

- Every price is read through `Prices::Reader`; `Prices::Reader` is unchanged in what it answers. The object that reads takes the currency as an argument and never reads `Current.account`.
- A fixed number of statements: none per wish or per printing; no statement joins, attaches or subqueries across the two database files; no statement on the prices file once rendering begins and none in a price partial; a printing's whole extension record is never loaded to learn its finishes.
- Never convert a price or store one on a wish; never put a price behind payment; no alerts, totals or price filter.
- Copy, exactly: "Market $X", "Market from $X", "No market price", "You'd pay $X", "At or under your price", "Retired", "Market price" (the sort option), "Sorting by market price works for up to 1,200 wishes. Filter by name to sort these.", and the note partial's existing sentences.
- Core files name no collectible, source, marketplace, format or zone key, comments included.
- Never fade, crop, tint or overlay a card image. Tokens and `c-*` classes only; use the `wyrms-hoard-design-system` skill before touching a view, stylesheet or UI copy.
- No migration, no export or import change, no new dependency.
- Public code gets a YARD summary (`.claude/rules/code-documentation.md`).
- Tests: `type:` tagged explicitly; multi-expectation examples use `:aggregate_failures`; price specs fix the clock with `travel_to` and use `seed_market_price` / `finish_price_run`.
- Each task runs its own spec files with `bin/rspec <files>` (expected: 0 failures) and `bin/rubocop` on the files it touched (no offenses). The plan ends with `bin/ci checks` (passes) and `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (0 failures). The full `bin/ci` runs in the push hook, under the coordinator's slot. Never two test runs at once in this worktree.
- Commits follow `docs/git-convention.md`, one per task, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; write the message to a file and run `git commit -F <file>` alone, with nothing chained; one git operation per shell call; never `--no-verify`.
- Coordinator rulings, open to the maintainer's veto, each kept in one place: the sort and its limit (task T5), the sort's direction (one constant, `Wish::List::PRICE_DIRECTION`), the note (the one partial `collections/_price_note`).

## Review Focus

1. **The price read grows with the list.** A statement per wish or printing would pass every functional test. Pinned in T6: test case "runs the same statements for one and for ten of each kind, in every sort".
2. **A tag across currencies.** A USD price under a GBP limit must never tag. Pinned in T2: test case "never tags a price in another currency".
3. **Leaving out other-language printings loses a finish.** A finish only the Japanese printing lists must still be asked of the English one, and no twin statement may run. Pinned in T2: test case "asks the reference printing for the left-out printing's finishes".
4. **The note built from everything read.** Page 2 of a price sort, all unpriced, must not show page 1's source line. Pinned in T5: test case "builds the note from the page shown".
5. **The CSS hide rule.** Narrowing it must still hide the collection table's note from 640px to 899px. Pinned in T7: test case "shows the wish list's note at 640px and 899px and still hides the table's".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-3
**Files:** `app/models/wish/market_prices.rb`, `app/models/mtg/collecting.rb`, `spec/support/other_collecting.rb`, `spec/models/wish/market_prices_spec.rb`, `spec/models/mtg/collecting_spec.rb`, `spec/wish_core_spec.rb`, `spec/price_source_core_spec.rb`, `spec/price_display_guard_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: `Wish::MarketPrices.read(wishes, currency:)`; `Wish::MarketPrices#for(wish) -> Wish::MarketPrices::Shown(reading, from, at_or_under) | nil`; `Wish::MarketPrices#summary(wishes) -> Wish::MarketPrices::Summary(notes, loaded; loaded?) | nil`; vocabulary `finishes_by_entry(entry_ids) -> Hash{Integer => Array<String>}`.

**Test cases:**
- `reads a named printing's named finish, tagged at or under the price` — Given a foil price of 310 and a wish with a limit of 400, when read in USD, then cents 310, not "from", tagged.
- `reads the lowest over the card's printings, marked from` — Given printings priced 200 and 142, when an any-printing wish is read, then cents 142, "from".
- `answers nil for a type with no price source` — Given no registered source, when read, then `for` and `summary` are nil.
- `lists many printings' finishes in one statement` — Given two printings and an id with no record, when `finishes_by_entry` is asked, then each has its finishes in the vocabulary's order, the id is absent and one statement ran.

**Depends on:** nothing
**Wave:** 0

The stubs and contract tests:

```ruby
# app/models/wish/market_prices.rb
# The market price each of a set of wishes shows, read once through `Prices::Reader` (spec 124 decisions 1 to 4 and 8).
#
# @see file:collection-and-lots.md
class Wish::MarketPrices
  # What one wish's row says: the price (a `Prices::Reading`, nil for "No market price"), whether it reads "from", and whether
  # it is tagged "At or under your price".
  Shown = Data.define(:reading, :from, :at_or_under) do
    # Whether the row reads "from".
    #
    # @return [Boolean] whether the wish leaves the printing or the finish open
    def from? = from
    # Whether the row is tagged.
    #
    # @return [Boolean] whether the price is at or under what the collector would pay
    def at_or_under? = at_or_under
  end

  # What the note under the list reads (`collections/_price_note`).
  Summary = Data.define(:notes, :loaded) do
    # Whether a date can be told for the prices.
    #
    # @return [Boolean] whether every source asked has a finished refresh
    def loaded? = loaded
  end

  # Reads every price the wishes ask for.
  #
  # @param wishes [Array<Wish>] with `identity` and `entry` loaded
  # @param currency [String] an ISO 4217 code
  # @return [Wish::MarketPrices]
  def self.read(wishes, currency:) = raise(NotImplementedError)

  # What one wish's row says about the market price.
  #
  # @param wish [Wish] one of those read
  # @return [Wish::MarketPrices::Shown, nil] nil when the wish's collectible type has no price source
  def for(wish) = raise(NotImplementedError)

  # The facts of the note under the list.
  #
  # @param wishes [Array<Wish>] the wishes a page shows
  # @return [Wish::MarketPrices::Summary, nil] the note's facts from those rows alone; nil when none has a price source
  def summary(wishes) = raise(NotImplementedError)
end

# app/models/mtg/collecting.rb, after finishes_across
  # The finishes of many printings, by entry id (spec 124 decision 8; the contract is `Catalog.collecting`'s).
  #
  # @param entry_ids [Array<Integer>]
  # @return [Hash{Integer => Array<String>}]
  def self.finishes_by_entry(entry_ids) = raise(NotImplementedError)

# spec/support/other_collecting.rb, after finishes_across
  # Nor does any of many printings.
  def self.finishes_by_entry(_entry_ids) = {}

# spec/models/wish/market_prices_spec.rb
require "rails_helper"

RSpec.describe Wish::MarketPrices, type: :model do
  let(:account) { create(:user).account }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:set) { create(:catalog_set) }

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  def printing(number: "1", language: "en", finishes: %w[nonfoil foil], **attributes)
    create(:mtg_printing, finishes:, entry: create(:catalog_entry, identity:, set:, number:, language:, **attributes)).entry
  end

  def wish(entry: nil, finish: nil, **attributes) = create(:wish, account:, identity:, entry:, finish:, **attributes)

  def read(wishes, currency: "USD") = described_class.read(account.wishes.where(id: wishes.map(&:id)).preload(:identity, :entry).to_a, currency:)

  def shown(one, currency: "USD") = read([ one ], currency:).for(one)

  it "reads a named printing's named finish, tagged at or under the price", :aggregate_failures do
    entry = printing
    seed_market_price(entry, 310, finish: "foil")
    finish_price_run(on: Date.new(2026, 11, 12))

    market = shown(wish(entry:, finish: "foil", max_price_cents: 400))

    expect(market.reading.cents).to eq(310)
    expect(market).not_to be_from
    expect(market).to be_at_or_under
  end

  it "reads the lowest over the card's printings, marked from", :aggregate_failures do
    seed_market_price(printing(number: "1"), 200)
    seed_market_price(printing(number: "2"), 142)
    finish_price_run(on: Date.new(2026, 11, 12))

    market = shown(wish)

    expect(market.reading.cents).to eq(142)
    expect(market).to be_from
  end

  it "answers nil for a type with no price source", :aggregate_failures do
    one = wish(entry: printing)
    unregister_price_source
    prices = read([ one ])

    expect(prices.for(one)).to be_nil
    expect(prices.summary([ one ])).to be_nil
  end
end

# spec/models/mtg/collecting_spec.rb, a new describe
  describe ".finishes_by_entry (spec 124 decision 8)" do
    it "lists many printings' finishes in the collectible's order, in one statement", :aggregate_failures do
      both = create(:mtg_printing, finishes: %w[foil nonfoil]).entry
      foil = create(:mtg_printing, finishes: %w[foil]).entry
      bare = create(:catalog_entry)
      statements = []
      counter = ->(*, payload) { statements << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

      found = ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { described_class.finishes_by_entry([ both.id, foil.id, bare.id ]) }

      expect(found).to eq(both.id => %w[nonfoil foil], foil.id => %w[foil])
      expect(statements.size).to eq(1)
    end
  end
```

Also in T0: `spec/wish_core_spec.rb` counts the new model (`9 + 1 + 1 + 5 + 7 + 1 + 3`, and its comment says so); `app/models/wish/market_prices.rb` joins `price_display_files` in `spec/price_source_core_spec.rb` and `files` in `spec/price_display_guard_spec.rb`.

Run `bin/rspec spec/models/wish/market_prices_spec.rb spec/models/mtg/collecting_spec.rb` and confirm the four new examples FAIL with `NotImplementedError`. Commit: `test(124): contract stubs and failing tests`.

## Wave 1: The vocabulary

### Task T1: Finishes of many printings, and a reading's note

**Files:**
- Modify: `app/models/mtg/collecting.rb`, `app/models/catalog.rb`, `app/models/prices/reading.rb`, `app/models/prices/reader.rb`, `spec/models/mtg/collecting_spec.rb`, `spec/models/prices/reader_spec.rb`

**Interfaces:**
- Consumes: the `finishes_by_entry` stub.
- Produces: `MTG::Collecting.finishes_by_entry(entry_ids) -> Hash{Integer => Array<String>}`; `Prices::Reading#note -> Prices::Reader::Note`.

`finishes_by_entry` returns `{}` with no statement for no ids, else one pluck of entry id and finishes, each list in `FINISH_ORDER`; a printing with no record is absent. Its contract is added to `Catalog.collecting`'s comment as a required member. `Prices::Reader` builds its `notes` with `Reading#note`; the reader's comment about the statement's size stays true.

**Test cases:**
- `lists many printings' finishes in the collectible's order, in one statement` — the T0 example passes.
- `asks nothing for no printing` — Given `[]`, when asked, then `{}` and no statement.
- `note carries the reading's source line` — Given a reading, when `note` is called, then a `Prices::Reader::Note` with its label, source name, address, attribution, date and both currencies (`spec/models/prices/reader_spec.rb` still passes).

**Implements:** FR-1, FR-3 | **Satisfies:** AC-3.1
**Depends on:** T0
**Wave:** 1

## Wave 2: A wish's price

### Task T2: `Wish::MarketPrices`

**Files:**
- Modify: `app/models/wish/market_prices.rb`, `spec/models/wish/market_prices_spec.rb`

**Interfaces:**
- Consumes: `finishes_by_entry`, `Prices::Reading#note`, `Prices::Reader.read(wants, currency:)`, `Prices.sources_for(type)`, `Prices::Twins.reference_language(type)`, `Prices::Twins::COLUMNS`, `Catalog::Entry.searchable`.
- Produces: the T0 signatures, implemented.

Behaviour (spec decisions 1 to 4, 6 and 8):
- Only wishes of a type with a registered source are asked about.
- Candidates for any-printing wishes: one statement, `Catalog::Entry.searchable` of those cards, selecting `Prices::Twins::COLUMNS` and `catalog_identity_id`.
- Finishes: one `finishes_by_entry` per collectible type, for printing wishes with no finish and every candidate.
- Where the type has a reference language, candidates of one card, set, number and kind that include a reference-language printing keep only those, each with the union of the group's finishes.
- A printing wish asks `[entry, finish]` for its finish (listed or not), else for each listed finish; an any-printing wish asks each candidate's listed finishes, or only its own finish where listed.
- One `Prices::Reader.read` over all pairs. `for(wish)` picks `min_by [fallback? ? 1 : 0, currency, cents, twin ? 1 : 0]`; `from` when `catalog_entry_id` or `finish` is nil; `at_or_under` when there is a reading, not a fallback, a `max_price_cents`, and `cents <= max_price_cents`. Memoized per wish.
- `summary(wishes)`: nil unless one of them has a source; `notes` = those rows' readings' `note`, distinct, in the rows' order; `loaded` = the reader's `loaded?`.

**Test cases:**
- `tags an equal price and not a dearer one` — Given 310 and limits 310, 200 and nil, then tagged, not, not (AC-1.1, AC-1.2).
- `leaves retired printings and tokens out of an any-printing wish` — Given 200, 142 and foil 500 searchable, 10 retired and 5 token, then 142 (AC-1.3).
- `reads an any-printing finish wish from printings that list the finish` — Given foil 300 and 400 listed and foil 50 unlisted, nonfoil 100, then 300 (AC-1.4).
- `reads the lowest finish of a printing with any finish` — Given nonfoil 50 and foil 200, then 50 from; with only foil, 200 (AC-1.5).
- `reads no price` — Given no price, a 0 price, or a card with no searchable printing, then `reading` nil, not tagged, `Shown` present (AC-1.6).
- `reads a twin's price and says so` — Given a Japanese printing wish with a priced English twin, then `reading.twin` present; given an any-printing wish with a searchable English printing priced N and a searchable Japanese printing of another number whose English twin is retired and priced N (so the Japanese one is kept and both give N), then cents N and `reading.twin` nil (the own price wins the tie), asserted in both creation orders (the searchable English printing created before and after the Japanese one and its retired twin), so the example doesn't depend on the candidates' order; given a searchable Japanese printing whose English twin is retired, then the twin's price with twin (AC-1.7).
- `never tags a price in another currency` — Given GBP, a USD price of 142 and a limit of 300, then `reading.fallback?` and not tagged; given EUR with a fake EUR series of 130 and limit 200, tagged (AC-1.8).
- `reads a retired printing wish and a finish no longer listed` — Given stored prices, then both are read (AC-1.15, AC-1.16).
- `orders prices in two currencies` — Given two readings, then the asked currency wins over a smaller amount, and between two others the lower code wins (AC-1.17; test through a fake second source, or the ordering method).
- `asks the reference printing for the left-out printing's finishes` — Given an English printing listing nonfoil and a Japanese one listing foil, of one set, number and kind, the English foil price stored, then it is read and no statement on `catalog_entries` filters by `number` (no twin lookup) (AC-3.6).
- `builds the summary from the rows given` — Given a priced and an unpriced wish, when `summary([unpriced])`, then no notes; with no finished run, `loaded?` false.
- `reads no statement for no wish` — Given `[]`, then no statement.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.5, AC-1.6, AC-1.7, AC-1.8, AC-1.15, AC-1.16, AC-1.17, AC-3.3, AC-3.6
**Depends on:** T1
**Wave:** 2

## Wave 3: The list reads its prices

### Task T3: Rows carry the market price

**Files:**
- Modify: `app/models/wish/list.rb`, `app/controllers/wishes_controller.rb`, `spec/models/wish/list_spec.rb`, `spec/models/collection_import/wishes_round_trip_spec.rb`

**Interfaces:**
- Consumes: `Wish::MarketPrices`.
- Produces: `Wish::List.new(account:, currency:, query: nil, sort: nil, page: nil)`; `Wish::List::Row(wish, printing, name, owned, market)` where `market` is `Wish::MarketPrices::Shown | nil`; `Wish::List#price_summary -> Wish::MarketPrices::Summary | nil`; `Wish::List#load -> self`.

`rows` reads the page's prices with the currency given. `load` reads the rows when the filter keeps any wish; `WishesController#index` includes `PriceViewing`, passes `price_currency` and calls `load` before rendering.

**Test cases:**
- `carries each row's market price` — Given a priced and an unpriced wish, then `rows.map(&:market)` holds a reading and an empty `Shown`.
- `summarises the rows shown` — Given a finished run and one priced wish, then `price_summary.notes` has one note.
- `reads no price for a filter that matches nothing` — Given no match, when `load`, then no statement on the prices database (AC-1.12).
- `reads another account's wishes never` — the existing isolation examples pass with `currency:` given (AC-1.13).

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-1.12, AC-1.13
**Depends on:** T2
**Wave:** 3

## Wave 4: The row and the note

### Task T4: The row, the note and the stylesheet

**Files:**
- Create: `app/views/wishes/_prices.html.erb`
- Modify: `app/views/wishes/_row.html.erb`, `app/views/wishes/index.html.erb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/requests/wishes_spec.rb`, `spec/requests/wish_additions_spec.rb`, `spec/support/statement_recorder.rb`, `spec/price_source_core_spec.rb`, `spec/price_display_guard_spec.rb`, `spec/wish_core_spec.rb`

**Interfaces:**
- Consumes: `Row#market`, `Wish::List#price_summary`, `market_price(reading)`, `market_price_twin_tag(reading)`, `wish_price(cents)`, `collections/_price_note` (`prices:`), `icons/check`.
- Produces: partial `wishes/_prices` with locals `(wish:, market:)`.

`_prices` writes `WishRow.md`'s prices block: the market line (`c-wish__market`, `is-muted` for "No market price", "from" when `market.from?`, the twin tag as `span.c-price__tag`), "You'd pay $X", then `span.c-badge.c-badge--success` with `icons/check`. The row renders it when `row.market || wish.max_price_cents`; a row with neither has no block. The index renders `collections/price_note` after the list when `price_summary` is present. In `additions.css` the rule at "Hidden for a container of 640 to 899px" hides `.c-table ~ .c-price__note` instead of every `.c-price__note`; no other rule changes unless a width test needs it. `_prices` joins `StatementRecorder::PRICE_VIEWS`, both guards' file lists and the wish core count (8 wish views).

**Test cases:**
- `shows the price beside what you'd pay, tagged` — AC-1.1 and AC-1.2 by request; the existing interim expectation (`no .c-wish__market, .c-badge`) is replaced, and `spec/requests/wish_additions_spec.rb`'s row lines (around line 147) gain "No market price" before "You'd pay $4.00".
- `shows each account only its own tags` — Given two accounts with wishes for one priced printing, limits of $4.00 and $2.00 and a price of $3.10, when each opens the list, then each sees its one row, the first tagged and the second not (AC-1.13).
- `says from, No market price and English printing` — AC-1.3, AC-1.6, AC-1.7.
- `writes another currency with its code and no tag, and says so in the note` — AC-1.8.
- `writes one note under the list` — Given two priced rows and a run of Nov 12, then one `p.c-price__note` with the source line (AC-1.9).
- `says prices aren't loaded, or that no row has one` — AC-1.10 without the sort.
- `shows no market line, tag or note for a type with no source` — AC-1.11.
- `shows no note on an empty list or a filter that matches nothing` — AC-1.12.
- `shows the same prices to each role and in both hosted modes` — `in_both_hosted_modes`, AC-1.14.
- `shows a retired printing's price beside Retired` — AC-1.15.
- `guards` — `spec/price_display_guard_spec.rb`, `spec/price_source_core_spec.rb`, `spec/wish_core_spec.rb`, `spec/design_system_files_spec.rb` pass.

**Implements:** FR-2, FR-4 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.6, AC-1.7, AC-1.8, AC-1.9, AC-1.10, AC-1.11, AC-1.12, AC-1.13, AC-1.14, AC-1.15, AC-3.3
**Depends on:** T3
**Wave:** 4

## Wave 5: The sort

### Task T5: Sort by market price, with its limit

**Files:**
- Modify: `app/models/wish/list.rb`, `app/views/wishes/index.html.erb`, `spec/models/wish/list_spec.rb`, `spec/requests/wishes_spec.rb`

**Interfaces:**
- Consumes: T3's and T4's.
- Produces: `Wish::List::SORTS = %w[name market newest]`; `PRICE_SORT_LIMIT = 1_200`; `PRICE_DIRECTION = 1` (1 cheapest first, -1 dearest); `Wish::List#over_price_sort_limit? -> Boolean`.

With `sort == "market"` and no more than `PRICE_SORT_LIMIT` wishes kept by the filter: load all of them in the Name order, read their prices once, order by `[0, fallback? ? 1 : 0, currency, PRICE_DIRECTION * cents]` or `[1]` for no price, then by their place in the Name order, and take the page; printings and owned counts are read for the page only. Over the limit: the Name order, the page's prices only, and the view writes the line in a `p.c-price__note` above the list. The select offers Name, Market price, Newest; the pager keeps any sort but `name`.

Two existing expectations change on purpose: `spec/models/wish/list_spec.rb` (around line 68) reads `"market"` as the Name sort, and `spec/requests/wishes_spec.rb` (around line 56) expects two options in the select.

**Test cases:**
- `orders cheapest first with unpriced last` — Given $5.00, $1.00 and unpriced, then 1.00, 5.00, unpriced, and the select keeps `market` (AC-2.1).
- `keeps the name order among equal and unpriced wishes` — AC-2.2, and with no finished run the whole list is in the Name order.
- `pages the sorted list` — Given 121 wishes, the cheapest named last, then page 1 starts with it, page 2 holds one row, the pager links keep `sort=market`, the filter applies first (AC-2.3).
- `reads any other sort as name` — AC-2.4.
- `returns to the sorted list after an edit, a removal and Got it` — the row's links carry `return_to` with `sort=market` (AC-2.5).
- `keeps the name order over the limit, says why and still prices each row` — `stub_const("Wish::List::PRICE_SORT_LIMIT", 2)` with 3 wishes; a filter that keeps 2 sorts and shows no line (AC-2.6).
- `builds the note from the page shown` — Given page 2 of a price sort holds only unpriced wishes, then the note reads "No market price for the rows on this page." (AC-1.10).

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.10, AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-2.6
**Depends on:** T4
**Wave:** 5

## Wave 6: Bounds, widths and documents

### Task T6: The page's statements

**Files:**
- Modify: `spec/requests/query_counts_spec.rb`, `spec/price_display_guard_spec.rb`

**Interfaces:**
- Consumes: the finished page.
- Produces: nothing.

**Test cases:**
- `runs the same statements for one and for ten of each kind, in every sort` — Given one wish of each kind of decision 1 (one a Japanese printing priced through its twin), then ten of each on different cards with several printings, then `queries_for` is equal for `name`, `market` and `newest` (AC-3.1). Warm each path once first.
- `the wish list's prices file statements stay off the views` — the guard's `price_pages` gains the Wishlist in each sort: the two files never meet in one statement, at most 4 prices statements, none while rendering, none in `wishes/_prices` or the note, no network call (AC-3.2).

**Implements:** FR-3, FR-4 | **Satisfies:** AC-3.1, AC-3.2
**Depends on:** T5
**Wave:** 6

### Task T7: Widths and themes in the browser

**Files:**
- Create: `spec/system/wishlist_prices_spec.rb`
- Modify: `app/assets/stylesheets/wyrms_hoard/additions.css` (only if a case fails)

**Interfaces:**
- Consumes: the finished page; the width helpers `spec/system/wishlist_spec.rb` and `spec/system/market_price_spec.rb` use.
- Produces: screenshots for `verification.md`, written outside the repository.

**Test cases:**
- `reads every figure and tag whole at 313, 639, 640, 899 and 900px of container` — rows "Market from $62,000.00 USD" with "English printing" and "You'd pay £99,999,999.99", one currency with both tags, a two-currency row and an unpriced row; no element scrolls sideways (AC-3.4).
- `shows the wish list's note at 640px and 899px and still hides the table's` — the note and the over-limit line are visible on the Wishlist; `spec/system/market_price_spec.rb` still passes (AC-3.4).
- `reads in light and dark` — token colours of price, tag, note and line in both themes at 1280px and 390px, with screenshots (AC-3.5).

**Implements:** FR-2 | **Satisfies:** AC-3.4, AC-3.5
**Depends on:** T5
**Wave:** 6

### Task T8: Design system, area docs and status

**Files:**
- Modify: `docs/design-system/components/WishRow.md`, `docs/design-system/components/WishlistPage.md`, `docs/design-system/components/MarketPrice.md`, `docs/design-system/previews/WishRow.html`, `docs/design-system/previews/WishlistPage.html`, `docs/design-system/previews/WishlistPagePhone.html`, `docs/design-system/README.md`, `docs/architecture/collection-and-lots.md`, `docs/architecture/prices.md`, `docs/architecture/catalog-core.md`, `docs/specs/README.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: the finished code.
- Produces: nothing.

Each changed statement carries its source (spec 124 criterion or #491). Remove the "as built today" interim paragraphs; "the source and date are the footer's" becomes the note under the list; the two-currency sample's "$2.10" is written "$2.10 USD"; MarketPrice.md names the wish row among the places; WishRow.md gains the twin tag's markup (`span.c-price__tag` in the market line); the specs index's row 124 gets its status and areas and the rows of specs 101, 105 and 110 name 124 in "Superseded by"; document the over-limit line in WishlistPage.md and the narrowed CSS rule in MarketPrice.md; prices.md gets the wish list as the reader's second caller, its statements and unbounded-by-120 `IN` lists, and the sort within its limit against "no sort or filter by price"; collection-and-lots.md gets the wish list's price rules and constants (`PRICE_SORT_LIMIT`, `PRICE_DIRECTION`); catalog-core.md the vocabulary's new member; CLAUDE.md's status paragraph one sentence.

**Test cases:**
- `documents match the page` — Given the finished code, when each document above is read against it, then no sentence says the wish list shows no price; recorded in `verification.md`. `bin/ci checks` passes (YARD builds the pages).

**Implements:** FR-4 | **Satisfies:** AC-3.3
**Depends on:** T5
**Wave:** 6

## Wave 7: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 7

- Run `bin/ci checks` and `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then `bin/rspec spec/system/wishlist_prices_spec.rb spec/system/wishlist_spec.rb spec/system/market_price_spec.rb spec/system/design_system_wish_list_spec.rb`.
- Time the seeded lists of the spec's Performance section (120 any-printing wishes of 50 printings, then 1,200, a second language on some; Name and Market price) with a throwaway spec file in the scratchpad that rolls back, and record the times.
- Check every acceptance criterion against evidence in `verification.md`.
- Commit: `docs(124): verification`.
