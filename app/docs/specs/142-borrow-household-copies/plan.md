# Implementation Plan: Borrow Copies From the Household's Collection

**Goal:** A member puts household copies into a deck of their own, the household sees who has them, and they come back.
**Spec:** docs/specs/142-borrow-household-copies/spec.md (0.2.3)
**Decisions:** docs/adr/0039-a-borrowed-copy-is-in-a-loan-location.md, docs/adr/0038 (the crossing)
**Created:** 2026-12-25

## Global Constraints

- Paths are relative to `app/`. Read the area docs the task touches first (`tenancy-and-accounts`, `collection-and-lots`, `data-portability`).
- Core files name no collectible, finish or zone key other than `Catalog::Formats::CONSIDERING` (spec FR-4).
- No account, household or user id is ever read from a request (FR-1). Another account's record is a 404.
- A write that touches both collections runs inside `Household::Crossing.write(user:, to: "shared", stamp:)`, reads every row it judges by id through the two accounts inside that block, and never rescues or raises `ActiveRecord::Rollback` inside it.
- A form of a write that crosses carries the drawn-for `kind` (added by the form helpers), `direction=shared` and `household_stamp`.
- A page of the household collection never says "you" of a borrower and never names a borrower's deck or zone. Sentences that differ by collection use `by_collection`. The two standing checks of spec 127 stay green after **every** task, so a task that adds a page or write route updates `spec/support/collection_pages.rb`, `spec/requests/household_result_lines_spec.rb` and the FR-2 table in the same commit.
- How the crawls take this feature's pages (T4 builds it, T6 and T8 extend it). `CollectionPagesHelpers` gains `loan_pages(records)` (all three new pages, whatever the kind, for the route sweep of `household_wording_spec.rb`), `pages(records)` holds the ones of the records' kind while households show (a household's "Mark returned"; one's own borrowing and return pages), and `other_loan_write_routes(records)` names the new write routes no form of that kind posts to (all three when households don't show), which `drawn_for_forms_spec.rb` subtracts from `missed`. `fill` adds the loan data by kind (a household: an unlinked loan with a lot; one's own with households showing: a free household lot of the card and a loan linked to the deck's Main zone). `pages_after_a_write` removes those loans just before it asks for the import preview, which would otherwise be refused and draw no apply form.
- A new core file is named in `spec/deck_core_spec.rb`'s patterns (and its file count raised) in the task that creates it.
- Design system only: token variables and `c-*` classes, new CSS in `app/assets/stylesheets/wyrms_hoard/additions.css`, a component doc per new piece. Read the `wyrms-hoard-design-system` skill before any view or CSS change.
- Comments follow `.claude/rules/code-documentation.md`; a new or changed public method has a summary.
- Copy is exact where the spec quotes it. Numbers are delimited (`number_with_delimiter`).
- Test first: each test case fails before its code. Targeted runs: `bin/rspec <files>`. Before a batch is reported: `bin/rubocop` on changed files and the listed spec files green. The whole suite: `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (expect 0 failures), in the background, never two test runs at once.

## Review Focus

1. **The rebuild of `locations` fires a restrict, cascade or null and loses pointers.** Pinned in T1: "upgrade keeps every row and pointer".
2. **`NOT IN` over a NULL `location_id` drops unplaced lots from "not borrowed".** Pinned in T1: "not_borrowed keeps an unplaced lot".
3. **The foreign key silently nulls `loans.zone_id` when a zone is removed by a deck removal, a format change or an import.** Pinned in T9: "a removal returns before it removes", "a format change re-points before the zones go"; T12: "an apply that would remove a deck with borrowed copies is refused".
4. **A stale or departed member's page writes across households.** Pinned in T5: "a departed member's borrow writes nothing"; T8: "a return drawn in the old household writes nothing".
5. **The export's settled check reads a loan as a deck's zone and never settles.** Pinned in T11: "a household with a borrowed lot exports".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1
**Files:** `app/models/loan.rb`, `app/models/loan/borrowing.rb`, `app/models/loan/returning.rb`, `spec/models/loan/contract_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: `Loan::Borrowing.new(household:, borrower:, zone:, picks:).call!` and `Loan::Returning.new(household:, picks:).call!`, both returning the copies moved and raising `Lot::MoveIntoZone::Refused`; `picks` is `[[Lot, Integer]]`.

**Test cases:**
- `a borrow then a return leaves the household as it was` — Given a member of a household of two, a deck of theirs and a household lot of 3 in a place, when 2 are borrowed into Main and then returned, then the lot holds 3 in the place and no loan or loan location is left.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/loan.rb
# A borrow: the loan location in the household collection that holds borrowed copies, who has them and in which deck zone
# (ADR 0039). Stub.
class Loan < ApplicationRecord
end

# app/models/loan/borrowing.rb
# Moves picked copies of a household's free lots into a borrower's loan for a zone. Runs inside the caller's crossing.
class Loan::Borrowing
  def initialize(household:, borrower:, zone:, picks:)
    @household, @borrower, @zone, @picks = household, borrower, zone, picks
  end

  # Lends the picks.
  #
  # @return [Integer] the copies moved
  # @raise [Lot::MoveIntoZone::Refused] with nothing written
  def call! = raise(NotImplementedError)
end

# app/models/loan/returning.rb
# Gives borrowed copies back to where each loan took them from. Writes the household collection only.
class Loan::Returning
  def initialize(household:, picks:)
    @household, @picks = household, picks
  end

  # Returns the picks.
  #
  # @return [Integer] the copies returned
  # @raise [Lot::MoveIntoZone::Refused] with nothing written
  def call! = raise(NotImplementedError)
end
```

```ruby
# spec/models/loan/contract_spec.rb
require "rails_helper"

RSpec.describe "The loan contract", type: :model do
  it "leaves the household as it was after a borrow and a return", :aggregate_failures do
    pending "built by plan task T2"
    member = household_of_two.last
    household = household_collection_of(member)
    deck = create(:deck, account: member.account)
    place = create(:location, account: household, name: "Binder")
    lot = create(:lot, account: household, location: place, quantity: 3)

    moved = Loan::Borrowing.new(household:, borrower: member, zone: deck.zone("main"), picks: [ [ lot, 2 ] ]).call!
    borrowed = household.lots.borrowed.sole
    returned = Loan::Returning.new(household:, picks: [ [ borrowed, 2 ] ]).call!

    expect([ moved, returned ]).to eq([ 2, 2 ])
    expect(household.lots.reload.pluck(:location_id, :quantity)).to eq([ [ place.id, 3 ] ])
    expect(household.locations.loans).to be_empty
    expect(Loan.count).to eq(0)
  end
end
```

Run it without the `pending` line and confirm it fails, then add the line (T2 removes it, so the suite stays green between tasks). Commit: `test(142): add the loan contract`.

## Wave 1: The data

### Task T1: Migration, the loan kind and the Loan model

**Files:**
- Create: `db/migrate/20261226120000_add_loans.rb`, `spec/migrations/add_loans_spec.rb`, `spec/models/loan_spec.rb`, `spec/factories/loans.rb`
- Modify: `db/schema.rb`, `app/models/location.rb`, `app/models/loan.rb`, `app/models/lot.rb`, `app/models/account.rb`, `docs/export-format/README.md` (`loans` in Coverage as "Left out", which the suite requires of a table with `account_id`; T11 makes it "Exported"), `spec/export_format_document_spec.rb` (the left-out tables), `spec/deck_core_spec.rb` (patterns `app/models/loan.rb`, `app/models/loan/*.rb`), `spec/models/location_spec.rb`, `spec/models/lot_spec.rb`, `spec/models/account_spec.rb`

**Interfaces:**
- Consumes: `spec/migrations/add_decks_spec.rb` as the pattern for a migration spec; `AddDecks` as the pattern for a guarded, `disable_ddl_transaction!` migration.
- Produces:
  - `Location::KINDS` gains `"loan"`; `Location::LOAN_NAME_LIMIT = 100`; `scope :loans`; `#loan?`; `#label` is "Borrowed by <name>" for a loan; `Location.borrowed_label(name) -> String`; `#loan_name=(name)` sets `name` as given (not normalised) and `name_key` to `Name.key(borrowed_label(name)) + "\u0001" + SecureRandom.hex(8)`.
  - `scope :top_level` and the room check leave loans out, both ways.
  - `Loan belongs_to :account, :location`, and, each optional, `:borrower` (User), `:zone` and `:from_location` (Location); `Account has_many :loans, dependent: nil`.
  - `Loan.linked(owner:, zones:) -> Relation<Loan>`: loans whose `zone_id` is in `zones` (a relation or ids), whose borrower is the user of the account `owner`, in the shared account of the household `owner` is in now. One statement with subqueries; a shared `owner` matches none.
  - `Loan.copies_of(loans) -> Integer`: the copies in those loans' locations, one statement.
  - `Lot.borrowed`, `Lot.not_borrowed` (written as `location_id IS NULL OR location_id NOT IN (loan locations)`), `Lot#borrowed?` (`location&.loan?`).
  - Factory `:loan` with a household, a borrower, a zone and its loan location, and a `:unlinked` trait.
- The migration: outside a transaction; add `locations_kind_known_with_loan` (`kind IN ('place','deck','deck_zone','loan')`) and `locations_name_length_by_kind` (`length(name) BETWEEN 1 AND CASE WHEN kind = 'loan' THEN 100 ELSE 60 END`), then remove `locations_kind_known` and `locations_name_length`, each step guarded by the constraint's presence; `create_table :loans, if_not_exists: true` with `account` (cascade), `location` (unique, cascade), `borrower` (users, nullable, nullify), `zone` and `from_location` (locations, nullable, nullify), indexes on every foreign key. `down` raises `ActiveRecord::IrreversibleMigration` ("1 loan exists; mark the borrowed copies returned before rolling back" / "N loans exist; …") while any loan or loan location exists, else restores the old checks and drops `loans`.

**Test cases:**
- `upgrade keeps every row and pointer` — Given places, a deck with zones, a proxy, lots placed and zoned, a scanner sitting with a place, when migrated from the previous version, then every row and every `location_id` is unchanged, `PRAGMA foreign_key_check` is empty, `PRAGMA foreign_keys` is 1, both partial unique indexes and every check exist.
- `a stopped run finishes` — Given only the first new constraint added, when migrated, then it completes with the same end state.
- `down refuses with loans` / `down restores` — as AC-9.3, with the count in the message.
- `a loan location` — Given a household account, when a location of kind loan is saved with `loan_name` of 100 characters, then it is valid; with 101 invalid; a place of 61 characters stays invalid.
- `the limit neither counts nor applies` — Given 500 places and decks, then a loan location saves; given 499 and one loan, then a place saves.
- `placeable, places and top_level leave a loan out`; `find_placeable! of a loan id raises RecordNotFound`; `Location::Choices offers no loan`.
- `two loan locations of one borrower name coexist`.
- `linked reads only the borrower's own zones in the current household` — Given a linked loan, an unlinked one and one in another household, then only the first; given a shared owner, none.
- `not_borrowed keeps an unplaced lot` — Given an unplaced, a placed, a zoned and a borrowed lot, then `not_borrowed` is the first three and `borrowed` the fourth; `free` is the first two.
- `deleting a user or a zone nulls the loan's link; an account's destroy removes its loans` (AC-6.3's foreign keys; the household's lots go before its locations).

**Implements:** FR-2, FR-4 | **Satisfies:** AC-4.5 (limit, pickers), AC-9.1, AC-9.2, AC-9.3
**Depends on:** T0
**Wave:** 1

## Wave 2: Moving copies into and out of a loan

### Task T2: Borrowing, returning, re-pointing

**Files:**
- Modify: `app/models/loan/borrowing.rb`, `app/models/loan/returning.rb`
- Modify also: `spec/deck_core_spec.rb` (1 more file)
- Create: `app/models/loan/repoint.rb`, `spec/models/loan/borrowing_spec.rb`, `spec/models/loan/returning_spec.rb`, `spec/models/loan/repoint_spec.rb`

**Interfaces:**
- Consumes: T1's `Loan`, `Location#loan_name=`, `Lot.borrowed`; `Lot::MoveIntoZone::Refused` (reasons `:cap`, `:count`, `:not_free`, `:not_saveable`); `Lot.key_for`.
- Produces:
  - `Loan::Borrowing#call! -> Integer`. Raises `ArgumentError` unless `zone.zone?`, the zone's account is the borrower's own and `household.shared?` (it makes the one key across accounts, as `Lot::MoveIntoZone` guards its own). In one transaction (joins the caller's): reads each picked lot again among `household.lots.free`; refuses `:not_free`, `:count`, `:not_saveable`; refuses `:cap` when the household's borrowed copies of one identity (entry, finish, condition, price), whoever has them, would pass `Lot::MAX_QUANTITY` (spec decision 16). For each pick, finds the oldest loan of (borrower, zone, the lot's place) or opens one (location of kind loan + row), adds the copies to the household lot of that identity there (a new row or the one there), shrinks or removes the source.
  - `Loan::Returning#call! -> Integer`. Reads each pick again among `household.lots.borrowed`; refuses `:not_free` (gone), `:count`; adds to the household lot of that identity at the loan's `from_location` (none when nil) **without validating finish or condition** (`save!(validate: false)` after the cap check, refusing `:cap`; that skips the callback that builds `lot_key`, so it sets `lot_key` with `Lot.key_for` itself); shrinks or removes the borrowed lot; destroys a loan location (and so its loan) that holds no lot.
  - `Loan::Returning.all!(household:, loans:) -> Integer`: every copy in those loans, by `call!`.
  - `Loan::Repoint.new(household:, loans:, to_zone:).call! -> Integer` (copies): each loan takes `to_zone`; where a loan of the same borrower and source already has `to_zone`, the copies join its lots by identity and the emptied location goes. No cap refusal (decision 16 holds the sum) and, as a return, no judging of finish or condition.

**Test cases:**
- `takes into a loan from a place and from no place` — two picks from two sources make two loans, each with its `from_location`.
- `adds to the matching loan` — same borrower, zone, card, finish, condition, price, source: one borrowed lot with the sum (AC-1.5); an unlinked loan is not matched; with two matches the oldest takes it.
- `refuses past 9,999 borrowed of one identity across borrowers and sources` — `:cap`, nothing written (AC-1.6).
- `refuses a lot no longer free, a count over the lot, a lot the vocabulary no longer saves` — nothing written; a refusal on the second pick undoes the first.
- `returns to its source, merging`; `returns to no location when the source was removed` (AC-5.2); `refuses a source lot past 9,999` (AC-5.4); `the last copy removes the location and the loan` (AC-5.7); `returns a finish the catalog no longer offers` (AC-5.8).
- `repoint moves a loan's zone`; `repoint joins the lot of a loan already there and removes the emptied one` (AC-5.6).
- T0's contract spec passes.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.5, AC-1.6, AC-5.2, AC-5.4, AC-5.7, AC-5.8
**Depends on:** T1
**Wave:** 2

## Wave 3: The household sees it

### Task T3: Card page, table, grid, filter

**Files:**
- Modify: `app/models/catalog/card_overview.rb`, `app/views/catalog/entries/_stats.html.erb`, `app/views/catalog/entries/_copies.html.erb`, `app/models/collection_filter.rb`, `app/models/collection_filter/place.rb`, `app/models/collection_grid.rb`, `app/views/collections/_filter_bar.html.erb`, `app/views/collections/_location_select.html.erb`, `app/views/collections/_bulk.html.erb` (the filter's gate only), `app/views/collections/_no_match.html.erb`, `docs/design-system/README.md` (an "App additions" line per new pattern; later tasks add theirs), `app/assets/stylesheets/wyrms_hoard/additions.css`, design-system docs `components/ItemPage.md`, `FilterSelect.md`, `CollectionTable.md`, `ItemTile.md`
- Create: `docs/design-system/components/BorrowedCopies.md`, `spec/requests/borrowed_household_views_spec.rb`, additions to `spec/models/catalog/card_overview_spec.rb`, `spec/models/collection_grid_spec.rb`, `spec/models/collection_filter/` specs

**Interfaces:**
- Consumes: T1.
- Produces: `CollectionFilter::Place::BORROWED = "borrowed"` (parsed and applied: lots in loan locations of the lot's own account); `CollectionFilter#borrowed? -> Boolean` (`account.shared? && account.loans.exists?`: no query for one's own collection, whose statement counts are pinned); `resolved_location` gates on `filter?` instead of `choices?` and accepts `BORROWED` while `borrowed?`; `chosen_location` is nil for it; `#place_column?` is `choices? || borrowed?`; `#filter? -> Boolean` the same, the gate of the select (`choices?` stays the gate of Move to…). The select offers "Borrowed" after "No location" while `borrowed?`. `Catalog::CardOverview#deck_lots` is the lots in deck zones; `#borrowed_count -> Integer` the lots in loan locations.

**Test cases:**
- `household table and card page read "Borrowed by <name>"` and name no deck or zone (AC-4.1); card page rows order it as that text among places.
- `household stats add up` — Owned = In decks + Free + a "Borrowed" stat; the stat is absent at 0 and the three-column layout is unchanged then (AC-4.2). Four stats use a new `c-stats--four` rule.
- `the grid tile counts two loans of one borrower as one place` and counts borrowed places by label.
- `a household with no place and no deck shows the place column and the Borrowed filter` (AC-4.7); `Borrowed shows exactly the borrowed lots` (AC-4.5); `the choice is absent with no loan and in an own collection`.
- `"Borrowed" with a search that matches nothing reads 'No borrowed cards in the household collection match "<q>".'` and draws the page (a wording the spec does not give).
- `a loan's id as the filter is not a choice` — the page shows all, and bulk selects nothing of the borrowed (T4 pins the bulk side).
- `the Locations page and every picker hold no loan` (AC-4.5).

**Implements:** FR-3, FR-5 | **Satisfies:** AC-4.1, AC-4.2, AC-4.5, AC-4.7
**Depends on:** T2
**Wave:** 3

## Wave 4: A borrowed lot is closed

### Task T4: A borrowed lot is closed, and Mark returned

**Files:**
- Modify: `app/controllers/lots_controller.rb`, `app/controllers/lots/removals_controller.rb`, `app/controllers/lots/moves_controller.rb`, `app/controllers/lots/crossings_controller.rb`, `app/models/lot/crossing.rb`, `app/models/bulk_selection.rb`, `app/models/collection_table.rb`, `app/models/collection_table/selection_state.rb`, `app/views/collections/_table.html.erb`, `app/views/collections/_bulk.html.erb`, `app/views/catalog/entries/_copies.html.erb`, `app/controllers/concerns/collection_landing.rb`, `config/routes.rb`, `spec/support/collection_pages.rb`, `spec/requests/household_result_lines_spec.rb`, `spec/requests/drawn_for_forms_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/deck_core_spec.rb` (patterns `app/models/lot/return.rb`, `app/controllers/lots/returns_controller.rb`, `app/views/lots/returns/*.erb`), design docs `BulkForm.md`, `CollectionTable.md`, `BorrowedCopies.md`
- Create: `app/models/lot/return.rb`, `app/controllers/lots/returns_controller.rb`, `app/views/lots/returns/new.html.erb`, `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/lot_returns_spec.rb`, `spec/models/lot/return_spec.rb`

**Interfaces:**
- Consumes: T1's scopes, T2's `Loan::Returning`.
- Produces: `GET /lots/:lot_id/return/new`, `POST /lots/:lot_id/return` (`resource :return, only: %i[new create], as: :marked_return` under lots, so `new_lot_marked_return_path`: `lot_return_path` is already `CardContext`'s helper); `Lot::Return.new(account:, lot_id:, copies:)#call! -> self` with `count`, errors under `copies` ("Choose from 1 to N copies.", `Lot::FULL_MESSAGE`); `ActiveRecord::RecordNotFound` for a lot not borrowed of that account. `BulkSelection#lots` is `not_borrowed`. `CollectionTable#borrowed_quantity -> Integer` (matching borrowed copies) and `#selectable_quantity`.
- The FR-2 spec holds a table of **every** write route (`CollectionPagesHelpers#write_routes`) with what it does with a borrowed lot, fails on a route missing from or extra in the table, and runs an example for each route that names a lot (`lots#update`, `lots#destroy`, `lots/moves#create`, `lots/crossings#create`, `lots/returns#create`) and each writer of many lots (bulk move, condition change, bulk removal and its Undo; import apply and format change are pinned in T12 and T9 and named in the table).

**Test cases:**
- `a borrowed row offers only "Mark returned…"` on the household card page and table (AC-4.3).
- `the household's "Add to deck" free count holds no borrowed copy` (AC-4.2).
- `edit, update, remove, move and the move between collections of a borrowed lot are 404 by hand and change nothing` (AC-4.3), including `Lot::Crossing` in the model.
- `bulk mode draws no checkbox for a borrowed lot, "Select all" and every bulk action leave it, the bar says "1 borrowed copy can't be selected." / "N borrowed copies can't be selected."` and the selected count counts selectable copies only (AC-4.4); under a loan's id as the filter nothing is selected.
- `Mark returned asks how many, all prefilled, returns, and lands on the card with "Returned N × <name> (<set · number>) to the household collection."` (AC-5.3).
- `out of range is 422 "Choose from 1 to N copies."`; `a source lot past 9,999 is 422 with the cap sentence` (AC-5.4); `an own lot, another household's lot and a lot not borrowed are 404` (AC-8.1); `a page drawn for another collection is refused` (AC-8.3).

**Implements:** FR-2, FR-5 | **Satisfies:** AC-4.3, AC-4.4, AC-5.3, AC-5.4, AC-8.1, AC-8.3
**Depends on:** T3
**Wave:** 4

## Wave 5: Borrow

### Task T5: Borrow from Add to deck

**Files:**
- Modify: `app/models/deck/addition.rb`, `app/controllers/deck_additions_controller.rb`, `app/views/deck_additions/new.html.erb`, `app/helpers/deck_additions_helper.rb`, `spec/support/collection_pages.rb`, `spec/requests/deck_additions_spec.rb`, `spec/models/deck/addition_spec.rb`, design doc `AddToDeck.md`
- Create: `app/helpers/crossing_fields_helper.rb` (named in `spec/deck_core_spec.rb`, which this task also edits), `spec/requests/borrow_spec.rb`

**Interfaces:**
- Consumes: T2's `Loan::Borrowing`, `Lot::FreeCopies.new(account:, entry:)`, `Household::Crossing`.
- Produces:
  - `Deck::Addition.new(account:, entry:, user: nil, stamp: nil, **fields)`; `#household_free -> Lot::FreeCopies, nil` (nil unless `account.personal?` and `user` has a household collection); `#uses` adds `Use("household", :household, nil)` after "copies" while `household_free.total.positive?`; `USE_SHAPE` accepts `household`; `#save` for it borrows inside the crossing (zone found again through the own account, free copies read through the household account).
  - `CrossingFieldsHelper#crossing_fields -> String, nil`: hidden `direction=shared` and `household_stamp` in an own-collection session while households show; nil else. Used here and by T9.
  - `DeckAdditionsController` answers `Household::Crossing::Refused` by the drawn-for landing with `DrawnForCollection::RELOAD`.

**Test cases:**
- `the choice reads "Borrow from the household collection (3 free: …)"` with places as "My copies" lists them (AC-1.1); `absent with no free household copy, households not showing, or in a household session` (AC-1.2).
- `borrowing 2 takes in take order and says "Borrowed 2 × <name> (<set · number>) for <deck> › Main."` (AC-1.3).
- `0, 4 and "x" are 422 "Enter a number from 1 to 3."`; `none left is 422 "The household collection has no free copy of <name> to use."`; nothing changes (AC-1.4).
- `past 9,999 is 422 "One lot can hold at most 9,999 copies."` (AC-1.6).
- `a zone of another account is 404` (AC-8.1); `a departed member's borrow writes nothing` (AC-8.2); `a borrow drawn for the other collection is refused` (AC-8.3); `a stale stamp reads "Nothing was changed. Reload the page and try again."` (AC-8.6); `a failure part way changes neither collection` (AC-8.5); `the second borrow of the last copy gets the refusal`.
- `the form carries direction and household_stamp while households show` (all three mixed forms are pinned: this one here, the two of T9 there).

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.6, AC-8.1, AC-8.2, AC-8.3, AC-8.5, AC-8.6
**Depends on:** T4
**Wave:** 5

## Wave 6: Borrow for a proxy

### Task T6: Use a household copy

**Files:**
- Modify: `app/models/deck/proxy/use_copies.rb`, `app/models/deck/page.rb` (`household_free?` only), `app/views/decks/_proxy_menu.html.erb`, `app/views/decks/_card_row.html.erb` (only if the menu needs a local), `config/routes.rb`, `app/controllers/concerns/collection_landing.rb`, `spec/support/collection_pages.rb`, `spec/requests/household_result_lines_spec.rb`, `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/drawn_for_forms_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/deck_core_spec.rb` (3 more files), design docs `DeckPage.md`, `BorrowedCopies.md`
- Create: `app/models/deck/proxy/borrow_copies.rb`, `app/controllers/decks/proxies/borrowings_controller.rb`, `app/views/decks/proxies/borrowings/new.html.erb`, `spec/requests/deck_proxy_borrowings_spec.rb`, `spec/models/deck/proxy/borrow_copies_spec.rb`

**Interfaces:**
- Consumes: `Deck::Proxy::UseCopies` (spec 070), T2's `Loan::Borrowing`, `CrossesCollections`, `FindsDeck`.
- Produces:
  - `UseCopies` gains private hooks `source` (the proxy's account), `write(&)` (`Lot.transaction`), `reread` (`proxy.reload`) and `move!(picks)`; its behaviour is unchanged (spec 070's specs stay green).
  - `Deck::Proxy::BorrowCopies < Deck::Proxy::UseCopies`, `.new(proxy:, user:, stamp:, typed: {}, shown: {})`: `source` is the household account the crossing yields (never read again through the user), `write` is the crossing, `reread` finds the proxy again through the own account, `move!` borrows into the proxy's zone.
  - `GET /decks/:deck_id/proxies/:proxy_id/borrowing/new`, `POST /decks/:deck_id/proxies/:proxy_id/borrowing`; the controller includes `CrossesCollections` and `FindsDeck` (whose reads before the action only decide the 404; the write trusts none of them and reads again inside the crossing), and is 404 in a household session.
  - `Deck::Page#household_free?(entry) -> Boolean`: whether the owner's household holds a free copy of the card; one statement for all rows of the page, asked only when the view asks.
- The new page is an own-collection one: it joins `loan_pages` and the own kind's `pages` (Global Constraints); `crossing_pages` keeps the lot crossing alone.

**Test cases:**
- `"Use a household copy" follows spec 070's items`; absent with no free household copy, households not showing, or in a household session (AC-2.1).
- `the page lists household free lots under "This printing" and "Other printings"` (AC-2.2).
- `using 1 of a proxy of 2 lowers it and shows 1 borrowed; using 2 removes it; a failure does neither` (AC-2.3).
- `over the proxy's count, a changed lot and a lot no longer free are 422 with spec 070's sentences` (AC-2.4).
- `another account's deck or proxy is 404`; `direction other than shared is 404`; `a stale stamp lands with the reload line`; `a page drawn for the other collection is refused` (AC-8.3).
- `the page's query count does not grow with rows`.

**Implements:** FR-1, FR-5 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-8.1, AC-8.3, AC-8.6
**Depends on:** T5
**Wave:** 6

## Wave 7: The borrower's deck

### Task T7: Borrowed counts in the deck, the Decks page, the checks, the panel and the card page

**Files:**
- Modify: `app/models/deck/page.rb`, `app/models/deck/listing.rb`, `app/models/catalog/deck_checks.rb`, `app/models/mtg/deck_shape.rb`, `app/views/mtg/deck_shapes/_parts.html.erb`, `app/models/deck/card_uses.rb`, `app/models/catalog/card_overview.rb`, `app/views/catalog/entries/_decks.html.erb`, `app/helpers/decks_helper.rb`, `app/views/decks/_zone.html.erb`, `app/views/decks/_card_row.html.erb`, `app/views/decks/index.html.erb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, design docs `DeckPage.md`, `DecksIndex.md`, `DeckCheck.md`, `DeckShape.md`, `ItemPage.md`, `ProxyTag.md`
- Tests: `spec/models/deck/page_spec.rb`, `listing_spec.rb`, `card_uses_spec.rb`, `spec/models/catalog/deck_checks_spec.rb`, `spec/models/mtg/deck_shape_spec.rb`, `spec/requests/deck_pages_spec.rb`, `decks_spec.rb`, `spec/requests/borrowed_deck_views_spec.rb` (create)

**Interfaces:**
- Consumes: `Loan.linked(owner:, zones:)`.
- Produces: `Deck::Page::Row` gains `borrowed` (keyword, default 0), `Row#total` = owned + borrowed + proxy; `Group`, `Zone`, `Deck::Page` gain `#borrowed`. `Deck::Listing::Row` gains `borrowed`, `cards` includes it. `Deck::CardUses::Row` gains `borrowed`. `MTG::DeckShape::Type` and `Column` gain `borrowed`; `#curve_borrowed`. `decks_helper`: `deck_counts_line(owned, proxy = 0, borrowed = 0)` adds "· N borrowed" after owned only when positive; `borrowed_tag(count)` ("Borrowed N", a new `c-borrowed` tag in the ProxyTag's shape, solid outline).
- The Borrowed columns (zone table, Decks page, card page "In decks") are drawn only while there is a borrowed copy to show.

**Test cases:**
- `a row with 1 owned, 2 borrowed and 1 proxy shows the three apart; zone and deck totals 4; Owned totals 1` (AC-3.1); a printing that is only borrowed has a row.
- `the Decks page counts borrowed in Cards and apart from Owned` (AC-3.2); no Borrowed column with none.
- `size and copy limits count borrowed` (AC-3.3); `the curve, types and legend say "borrowed" only while there are any`.
- `"<name> in <zone>: 2 borrowed, 1 proxy." with status "Copies and proxy"`; `"1 owned, 2 borrowed, 1 proxy."`; in a deck with borrowed copies the pass line is "No card has both copies and proxies in one zone."; a card with no borrowed copy in that deck keeps "Owned and proxy"; a deck with none reads exactly as before (AC-3.4).
- `the own card page's Owned, In decks and Free count none; "In decks" lists the deck with a Borrowed column` (AC-3.5).
- `the borrower's table, grid, bulk mode and export hold none` (AC-3.6).
- `loans read in a fixed number of statements` — the deck page's statement count (spec 068 AC-2.10's examples, updated once for the loan statement) and the Decks page's and card page's do not grow with loans.
- `another member sees no borrowed copy of mine in any deck` (FR-3, AC-8.4's reading side).

**Implements:** FR-3, FR-4, FR-5 | **Satisfies:** AC-3.1, AC-3.2, AC-3.3, AC-3.4, AC-3.5, AC-3.6
**Depends on:** T6
**Wave:** 7

## Wave 8: Give it back

### Task T8: Return from a deck

**Files:**
- Modify: `app/views/decks/_proxy_menu.html.erb` (the menu shows for a row with proxies or borrowed copies), `config/routes.rb`, `app/controllers/concerns/collection_landing.rb`, `spec/support/collection_pages.rb`, `spec/requests/household_result_lines_spec.rb`, `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/drawn_for_forms_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/deck_core_spec.rb` (3 more files), design docs `DeckPage.md`, `BorrowedCopies.md`
- Create: `app/models/deck/return.rb`, `app/controllers/decks/returns_controller.rb`, `app/views/decks/returns/new.html.erb`, `spec/requests/deck_returns_spec.rb`, `spec/models/deck/return_spec.rb`

**Interfaces:**
- Consumes: T2's `Loan::Returning`, `Loan.linked`, `CrossesCollections`, `FindsDeck`.
- Produces: `GET /decks/:deck_id/zones/:zone/returns/new?entry=<external_key>`, `POST /decks/:deck_id/zones/:zone/returns`; `Deck::Return.new(user:, stamp:, deck_id:, zone:, entry_key:, typed: {})` with `#rows` (the borrowed lots of that printing in that zone, each with `lot`, `typed` prefilled with its quantity, `errors`), `#save -> Boolean`, `#count`. `typed` is `lots[<lot id>]`; each from 0 to the lot's quantity, their sum at least 1.

**Test cases:**
- `"Return to the household…" is on a row with borrowed copies; the page lists its lots prefilled, button "Return to the household"` (AC-5.1).
- `returning 1 of 2 puts 1 back in "Binder", merged, and says "Returned 1 × <name> (<set · number>) to the household collection."`; to no location when "Binder" is gone (AC-5.2).
- `over the lot's quantity or all zero is 422 "Choose from 1 to N copies."`; cap 422 (AC-5.4); nothing changes.
- `after a household's "Mark returned" the borrower's deck shows the copies no more` (AC-5.3).
- `no borrowed lot left is 404`; `another member's deck, another zone key and a household deck are 404` (AC-8.1, AC-8.4); `a return drawn in the old household writes nothing` (AC-8.2, AC-8.6); `drawn for the other collection is refused` (AC-8.3); `a failure part way changes neither` (AC-8.5).

**Implements:** FR-1, FR-3 | **Satisfies:** AC-5.1, AC-5.2, AC-5.3, AC-5.4, AC-8.1, AC-8.2, AC-8.4, AC-8.5
**Depends on:** T7
**Wave:** 8

## Wave 9: Removal and format change

### Task T9: Removing a deck or changing its format while it holds borrowed copies

**Files:**
- Modify: `app/controllers/decks_controller.rb`, `app/controllers/decks/removals_controller.rb`, `app/views/decks/removals/new.html.erb`, `app/controllers/decks/formats_controller.rb`, `app/views/decks/formats/edit.html.erb`, `app/models/deck/format_change.rb`, `app/helpers/decks_helper.rb`, `spec/support/collection_pages.rb`, `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/decks_spec.rb`, `deck_formats_spec.rb`, `spec/models/deck/format_change_spec.rb`, `spec/deck_core_spec.rb` (1 more file), design docs `ConfirmPage.md`, `DecksIndex.md`
- Create: `app/models/deck/removal.rb`, `spec/models/deck/removal_spec.rb`, `spec/requests/borrowed_deck_removal_spec.rb`

**Interfaces:**
- Consumes: `Loan::Returning.all!`, `Loan::Repoint`, `Loan.linked`, `crossing_fields` (T5).
- Produces:
  - The stamp alone cannot tell a page drawn before a borrow from one drawn after (a borrow needs a free household copy, so households already showed when the page was drawn). So both forms also carry a hidden `borrowed_shown`: the borrowed copies the deck held when the page was drawn, 0 included. Each write counts `Loan.copies_of(Loan.linked(...))` again inside its own transaction and raises `Household::Crossing::Refused` when the deck holds more than the page showed (AC-8.7).
  - `Deck::Removal.new(deck:, user:, shown:, stamp: nil)#call! -> Integer` (copies returned). With a stamp: inside the crossing, finds the deck again through the own account, judges `shown`, returns every loan linked to its zones, then removes it (a deck that still holds lots raises `ActiveRecord::InvalidForeignKey`, rolling the returns back). Without one: in one transaction, judges `shown` (and refuses any linked loan, which it could not return), then removes.
  - `Deck::FormatChange.new(deck:, format:, user: nil, stamp: nil, shown: 0)`; it judges `shown` the same way (deck-wide); with a stamp it runs inside the crossing and re-points the loans of dropped zones to Considering before the zones are removed, adding the copies to `#moved`; without one it raises `Household::Crossing::Refused` when a dropped zone holds a loan.
  - Both controllers answer `Refused` with the drawn-for landing and `DrawnForCollection::RELOAD`; they pass `params[:household_stamp]` and `params[:borrowed_shown]`. `DecksController#destroy` also rescues `Lot::MoveIntoZone::Refused` (outside the crossing, so everything has rolled back) and re-renders the removal page at 422 with `Lot::FULL_MESSAGE`.

**Test cases:**
- `the confirmation says "3 borrowed copies go back to the household collection."` ("1 borrowed copy goes back …"), with the proxies sentence kept (AC-5.5).
- `a removal returns before it removes` — copies back at their source, deck gone, no loan row (AC-5.5).
- `a deck that holds owned copies is refused as today, its borrowed copies untouched`; a lot put in between check and delete rolls the returns back.
- `a format change re-points before the zones go` — still borrowed, in Considering, joined to a loan already there; the notice's count includes them (AC-5.6).
- `a removal or format page drawn before any borrow, sent after one, changes nothing and reads the reload line` (AC-8.7), with the valid stamp such a page carries; a stale stamp likewise (AC-8.6).
- `a removal that would push a household lot past 9,999 is 422 "One lot can hold at most 9,999 copies."; deck and loans unchanged`.
- `both forms carry direction and household_stamp while households show`, and neither does when they don't; a deck of the household collection is removed and changed as before.
- `a failure part way changes neither collection` (AC-8.5).

**Implements:** FR-1 | **Satisfies:** AC-5.5, AC-5.6, AC-8.5, AC-8.6, AC-8.7
**Depends on:** T8
**Wave:** 9

## Wave 10: Departure, rename, confirmations

### Task T10: What happens to a loan when people change

**Files:**
- Modify: `app/models/household/leaving.rb`, `app/models/loan.rb`, `app/controllers/admin/users_controller.rb`, `app/controllers/households/memberships/removals_controller.rb`, `app/controllers/households/members/removals_controller.rb`, `app/views/households/memberships/removals/new.html.erb`, `app/views/households/members/removals/new.html.erb`, `app/helpers/households_helper.rb`, design doc `HouseholdPage.md`
- Create: `spec/requests/borrowed_departures_spec.rb`; additions to `spec/models/household/leaving_spec.rb`

**Interfaces:**
- Consumes: T1's `Loan`.
- Produces: `Loan.unlink!(household:, user:)` (nulls `borrower_id` and `zone_id` of the user's loans in that shared account; called in `Household::Leaving#leave_household_collection`); `Loan.relabel!(user)` (every loan location linked to the user takes `loan_name = user.name`; called inside the admin update's transaction when the name changed); `Loan.copies_borrowed_by(user) -> Integer`; `HouseholdsHelper#borrowed_on_leave_sentence(copies)` and `#borrowed_on_removal_sentence(name, copies)`, each nil at 0.

**Test cases:**
- `leaving says "You've borrowed 3 copies from the household collection. They stay marked as borrowed by you until someone marks them returned."`; removing says "<name> has borrowed 3 copies. They stay marked as borrowed until someone marks them returned."; one copy reads "1 copy … It stays …"; nothing is added at 0 (AC-6.1).
- `after leaving and after removal the copies stay "Borrowed by <name>", not free, unlinked, and the deck shows none` (AC-6.2).
- `an admin's delete leaves "Borrowed by <the name they had>"` until marked returned (AC-6.3).
- `an admin's rename renames linked loans and not unlinked ones; the admin is shown nothing of them` (AC-6.4).
- `rejoining leaves old loans unlinked, and any member can mark them returned` (AC-6.5).
- `the admin users page and "household collection isn't empty" count borrowed copies and name none` (AC-4.6).

**Implements:** FR-1, FR-3 | **Satisfies:** AC-4.6, AC-6.1, AC-6.2, AC-6.3, AC-6.4, AC-6.5
**Depends on:** T9
**Wave:** 10

## Wave 11: Export

### Task T11: The file form and the household export

**Files:**
- Modify: `app/models/location/placement.rb`, `app/models/lot.rb` (`PLACE_JOIN`, `PLACE_COLUMNS`: append the source place's name and comparison key at the end), `app/models/collection_export.rb`, `app/models/export_format/rules.rb`, `app/models/export_format/v5.schema.json`, `docs/export-format/v5.schema.json` (kept identical), `docs/export-format/README.md`, `docs/export-format/examples/**`, `spec/export_format_document_spec.rb`
- Tests: `spec/models/location/placement_spec.rb`, `spec/models/export_format/rules_spec.rb`, `spec/models/collection_export_spec.rb`

**Interfaces:**
- Consumes: T1.
- Produces: `Location::Placement::Borrowed = Data.define(:by, :from)` (comparison keys; `from` may be nil); `Placement.written(kind:, name:, zone:, deck_name:, from: nil)` answers `{ "borrowed_by" => name, "from" => from }` for a loan; `.key(kind:, name_key:, zone:, deck_key:, borrowed_by: nil, from_key: nil)` and `.file_key(value)` answer `Borrowed` for it; `.resolve` is unchanged and is never given a `Borrowed` (T12 places borrowed rows itself).
  - Coverage: `loans` becomes "Exported"; `loans.from_location_id` maps to the location object's `from`; `loans.id`, `account_id`, `location_id`, `borrower_id`, `zone_id`, `created_at` and `updated_at` are left out, and join the document spec's list; the mapped fields appear in a valid example.
- The schema's `lot_location` keeps its string rules and takes one of two object forms with `if`/`then`/`else` on `borrowed_by`; the top level keeps `properties` for every key, so long strings are still bounded before the patterns run.
- The rules: identity fields gain `location/borrowed_by` and `location/from`; `unknown_location` covers a `from` not among the file's locations.

**Test cases:**
- `a household with a borrowed lot exports` with `{"borrowed_by" => name, "from" => "Binder"}` and `from` null for no source; validates against v5 (AC-7.1).
- `lots of one identity, one comparison key of name and one source fold` — summed quantity, earliest `added_at`, latest `changed_at`, the oldest's spelling (AC-7.1).
- `the borrower's own export holds none` (AC-7.2).
- `schema`: a blank or 101-character `borrowed_by`, a missing `from`, an extra key and a `deck` beside `borrowed_by` are not well-formed; a user name of 100 characters is.
- `identity`: a borrowed place equals no location and no zone; two files are the same collection when `borrowed_by` and `from` agree as written.
- the new valid and invalid examples are judged as `examples/problems.json` says.

**Implements:** FR-2, FR-4 | **Satisfies:** AC-7.1, AC-7.2
**Depends on:** T10
**Wave:** 11

## Wave 12: Import

### Task T12: Preview and apply

**Files:**
- Modify: `app/models/collection_import.rb`, `app/models/collection_import/apply.rb`, `app/models/collection_import/plan.rb` (only if a count needs it), `app/views/collections/import_previews/*` (only if a refusal needs it), `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/household_export_import_spec.rb`
- Modify also: `spec/deck_core_spec.rb` (pattern `app/models/collection_import/loan_changes.rb`)
- Create: `app/models/collection_import/loan_changes.rb`, `spec/models/collection_import/borrowed_spec.rb`, `spec/requests/borrowed_import_spec.rb`

**Interfaces:**
- Consumes: T11's `Placement`, T1's `Loan`.
- Produces:
  - Refusals, in `read` after the existing ones, and again in `replan` (inside the apply's write): a file with a borrowed lot in an own collection: "This file has borrowed copies, which only a household collection can hold."; a household collection with borrowed copies, whatever the file: "3 copies are borrowed. Mark them returned before applying a file." ("1 copy is borrowed. Mark it returned before applying a file."). In `replan` only, for an own collection: a removed deck, or a zone a format change drops, that holds linked loans: "The deck “<name>” holds borrowed copies. Return them to the household before applying this file."
  - `CollectionImport::LoanChanges.write!(account, rows, places) -> Hash{[String, String] => Integer}`: one loan location and unlinked loan per (`borrowed_by` as written, source key), returning the ids by that pair; for a borrowed row, `Apply#lot_attributes` carries the written `borrowed_by` and the source key (not the folded identity), and `placed` looks `location_id` up by that pair, after places and decks are written.
  - A borrowed row's page label is "Borrowed by <name>"; an `unknown_location` of a `from` reads "Its source “<from>” isn't one of the file's locations."

**Test cases:**
- `an own preview and an own apply of a file with a borrowed lot are refused and change nothing` (AC-7.4).
- `a household preview, and an apply of one previewed before a borrow, are refused with the count` (AC-7.5); no upload is kept by the refused preview.
- `a household file applied to an empty household collection exports as the same collection; the copies read "Borrowed by <name>", are not free, and their loans have no borrower and no zone` (AC-7.3), two spellings of one name on two cards staying as written.
- `an apply that would remove a deck with borrowed copies is refused` naming it; a format change that drops the zone likewise; any other file applies and leaves loans as they were (AC-7.6, AC-7.2).
- `a version 1 to 4 file is judged as before`.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-7.2, AC-7.3, AC-7.4, AC-7.5, AC-7.6
**Depends on:** T11
**Wave:** 12

## Wave 13: Rules and verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 13

- Add to `.claude/rules/multi-tenancy.md`: `loans.zone_id` is the one key from one account's row into another's; read a loan from a deck only through `Loan.linked`; a borrowed lot is changed only by a return; Add to deck and the deck page read the household's free copies from an own-collection page outside `CrossesCollections`, through the user's household collection only.
- Area docs and `CLAUDE.md`'s status sentence are `distill-feature`'s, at the session's end.
- After `origin/main` is merged, before the push: for each of specs 140 and 141 that has merged, add its loan guard with a test (140: a bulk move between collections takes no borrowed lot; 141: moving a deck that holds borrowed copies is refused with "Return the borrowed copies first.") and its row in the FR-2 table.
- Run `bin/ci checks` and `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and confirm they pass; the full `bin/ci` runs in the push hook in a slot.
- Check every acceptance criterion against a named example and record it in `verification.md`.
