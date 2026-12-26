# Implementation Plan: Move Many Lots Between Collections from Bulk Mode

**Goal:** bulk mode moves the selected lots, or every matching lot, to the member's other collection in one all-or-nothing crossing.
**Spec:** docs/specs/140-bulk-move-between-collections/spec.md (1.1.0)
**Decisions:** docs/adr/0038-one-write-may-cross-between-two-collections.md, docs/adr/0025 (lot_key)
**Created:** 2026-12-25

## Global Constraints

- Every command runs from `app/`. Test-first; one commit per task, message `feat(140): …` / `test(140): …`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; write the message to a file and `git commit -F <file>` as its own call.
- Targeted runs only while building: `bin/rspec <files>` → `0 failures`. Never two test runs at once; no full `bin/ci` and no push without the coordinator's slot; long runs in the background with at most `PARALLEL_TEST_PROCESSORS=2`.
- At most 5,000 lots in one move, held in one constant, `Lot::BulkCrossing::LIMIT` (decision 9).
- Both accounts are read and written only inside `Household::Crossing.write`; no request names an account, household or user (spec FR-1, FR-2).
- No Undo, no schema change, no export change (spec Non-Goals).
- The move's files name no collectible or catalog source (FR-3): they join `spec/import_apply_core_spec.rb`'s list.
- UI uses the design system's classes only, no new CSS; copy is the spec's, word for word.
- New and changed public code carries a YARD summary comment with the why (`.claude/rules/code-documentation.md`).
- Reuse, don't copy: `Lot.key_for`, `Lot::BulkMove::NoLotsLeft`, `Lot::CapExceeded`, `over_cap_message`, `items_count`, `by_collection`, `location_options`, `Location::Choices`, `CrossesCollections`, `BulkSelected`.

## Review Focus

1. **Copies lost or doubled.** Destination and source are written in one transaction, in that order. Pinned in T2: test case "rolls both collections back when the source delete fails".
2. **Moving what the page didn't count.** The counted digest is recomputed inside the lock. Pinned in T2: test case "refuses a selection that changed since it was counted".
3. **Drift from the one-lot move.** The set-based writer skips models. Pinned in T1: test case "arrives as the one-lot move would".
4. **A validation the writer skips.** A lot with a retired finish or unknown condition must not cross. Pinned in T2: test case "refuses a lot that can no longer be saved".
5. **The write lock held too long.** Pinned in T1: test case "writes in a fixed number of statements per 1,000 lots" (gating), and measured in T6: "moves 5,000 ticked lots in under 2 s".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-2
**Files:**
- Create: `app/models/lot/bulk_crossing.rb`
- Create: `spec/models/lot/bulk_crossing_spec.rb`

**Interfaces:**
- Consumes: `Household::Crossing.write(user:, to:, stamp:) { |source, destination| }`, `Household::Crossing.stamp(account)`, `BulkSelection.of(session, account)`.
- Produces:
  - `Lot::BulkCrossing::LIMIT` = 5_000
  - `Lot::BulkCrossing::Counted = Data.define(:lots, :copies, :digest, :priced, :placed)` (Integer, Integer, String or nil, Boolean, Boolean; over `LIMIT`, `digest` is nil and `priced` and `placed` are false)
  - `Lot::BulkCrossing::Result = Data.define(:moved, :place)` (Integer copies; Location or nil)
  - `Lot::BulkCrossing.count(relation)` → `Counted` (over `LIMIT`, `digest` is nil and the lots are not plucked)
  - `Lot::BulkCrossing.too_many(count)` → `TooMany`
  - `Lot::BulkCrossing.new(user:, session:, to:, stamp:, location_id:, counted:)`; `#call!` → `Result`
  - Errors: `Lot::BulkCrossing::TooMany` (message), `::Changed` (message), `::Unsaveable` (`#lot`), `Lot::CapExceeded` (`#lot`), `Lot::BulkMove::NoLotsLeft`, `ActiveRecord::RecordNotFound`, `Household::Crossing::Refused`

**Test cases:**
- `moves the selected lots into the destination place` — Given two own lots selected and a household place, when `call!`, then the household holds their copies there, the own collection none, and `moved` is their sum.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/lot/bulk_crossing.rb
# Moves every copy of a bulk selection from the member's working collection to the other one of their pair, into one place
# there or none (spec 140). It is set-based: moving lots one at a time through {Lot::Crossing} would hold the write lock
# past its timeout at a few thousand lots. All or nothing, inside {Household::Crossing.write}. Collectible-agnostic.
#
# @see file:tenancy-and-accounts.md
class Lot::BulkCrossing
  LIMIT = 5_000

  Counted = Data.define(:lots, :copies, :digest, :priced, :placed)
  Result = Data.define(:moved, :place)

  def self.count(relation) = raise(NotImplementedError)

  def initialize(user:, session:, to:, stamp:, location_id:, counted:)
    @user, @session, @to, @stamp, @location_id, @counted = user, session, to, stamp, location_id, counted
  end

  def call! = raise(NotImplementedError)
end
```

```ruby
# spec/models/lot/bulk_crossing_spec.rb
require "rails_helper"

# Spec 140 decisions 3 to 7: the set-based move of a bulk selection into the other collection.
RSpec.describe Lot::BulkCrossing, type: :model do
  let(:member) { household_of_two.last }
  let(:own) { member.account }
  let(:shared) { household_collection_of(member) }
  let(:session) { member.sessions.create! }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:shelf) { create(:location, account: shared, name: "Shelf box") }

  def select_all(account = own)
    BulkSelection.for(session, account).restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil), all: true)
  end

  def counted(account = own) = described_class.count(BulkSelection.of(session, account)&.lots || Lot.none)

  def move(to: "shared", location_id: shelf.id.to_s, from: own, digest: counted(from).digest)
    described_class.new(user: member, session:, to:, stamp: Household::Crossing.stamp(shared), location_id:, counted: digest).call!
  end

  it "moves the selected lots into the destination place", :aggregate_failures do
    create(:lot, account: own, entry:, finish: "nonfoil", quantity: 2)
    create(:lot, account: own, entry:, finish: "foil", quantity: 5)
    select_all

    result = move

    expect(result.moved).to eq(7)
    expect(shared.lots.where(location: shelf).pluck(:finish, :quantity)).to contain_exactly([ "nonfoil", 2 ], [ "foil", 5 ])
    expect(own.lots).to be_empty
  end
end
```

Run `bin/rspec spec/models/lot/bulk_crossing_spec.rb` and confirm it FAILS with `NotImplementedError`. Commit with T1 (the pre-commit hook must pass, and a failing stub commit adds nothing).

## Wave 1: The mover

### Task T1: Count and move

**Files:**
- Modify: `app/models/lot/bulk_crossing.rb`
- Modify: `spec/models/lot/bulk_crossing_spec.rb`
- Modify: `spec/import_apply_core_spec.rb` (add the model)

**Interfaces:**
- Consumes: T0's stubs; `CollectionTable::Sort#apply`, `BulkSelection#lots`, `#sort`, `Lot.key_for`, `Location.find_placeable!` on `destination.locations`.
- Produces: `count` and `call!` for the successful path, as T0 declares. `count` reads the number of lots and copies, and only at or under `LIMIT` plucks the lots: `digest` is SHA-256 hex of the selected lots' `id:quantity` pairs joined in id order; `priced` is whether any has a price paid; `placed` whether any has a location.

Behaviour, inside the block, in this order so that the lock is held no longer than it must be: `BulkSelection.of(@session, source)` and whether it has a lot (`exists?`); the destination place; its lots' count (over `LIMIT` refuses before any lot is loaded); then the lots, unordered. The bulk table's order (`sort.apply(lots.joins(entry: :set))`) is asked only of the ids a refusal must name, as `Lot::BulkMove#check_cap!` does. Group by `[catalog_entry_id, Lot.key_for(finish, condition, price_paid_cents, place&.id)]`; read the destination's lots of those entries in that place once. Insert new rows with `insert_all!` (the bang: without it SQLite skips a conflicting row and the source delete would then lose its copies; slices of 1,000; `created_at`/`updated_at` = one `Time.current`), add to existing rows with one `update_all` for each 1,000, a `CASE` on the id giving each its total (quantity and `updated_at` only), then `delete_all` the source rows by id in slices of 1,000. Each `update_all`/`delete_all` goes through `destination.lots` / `source.lots` and carries a `# Safe:` comment, as `Lot::BulkMove` does.

**Test cases:**
- `moves the selected lots into the destination place` (T0).
- `adds to the destination lot of the same identity, keeping its id and added time` — Given a household lot of 3 and a selected own lot of 2 of that identity in the chosen place, when moved (after `travel 1.day`), then that lot holds 5 with its id and `created_at`, `updated_at` is the move's.
- `makes one lot of selected lots that differed only in their place` — Given own lots of 2 and 4 in two places, when moved, then one household lot of 6.
- `keeps lots apart that differ in finish, condition or price paid` — three lots, three rows.
- `moves to no location when none is chosen` — `location_id: ""` → rows with `location_id` nil and `lot_key` equal to `Lot.key_for` of them.
- `moves from the household collection into the member's own` — `to: "personal"`, selection in `shared`; lands in the member's place.
- `takes lots out of deck zones and leaves the deck's proxies` — Given a selected lot in a zone and a proxy there, when moved, then the deck stays with its proxy and no lot.
- `moves exactly the matching lots under a name and a place filter, exceptions left` — every matching selection with one mark.
- `arrives as the one-lot move would` — Given two equal households' worth of lots (merging, placed, priced), when one set moves by `Lot::Crossing` per lot and the other by `BulkCrossing`, then source and destination hold equal `[catalog_entry_id, finish, condition, price_paid_cents, place name, quantity, lot_key without place id]` and each destination row's `created_at` is the same kind (the move's or kept), with time travelled between seeding and moving.
- `writes in a fixed number of statements per 1,000 lots` — with `write_statements_to("lots")`: N and 2N lots that merge with nothing take the same number; the destination lots that gain copies add one for each 1,000 (`gives each destination lot its own total in one statement`).
- `counts a selection over the limit without reading its lots` — `LIMIT` stubbed: `lots` and `copies` answered, `digest` nil, no statement that reads what a lot holds.
- `counts the selection's lots, copies, price and place` — `count` answers each field; the digest changes when a quantity changes or a lot is added, and not when only a condition changes.
- `leaves borrowed copies behind when everything is selected` — Given a household lot partly lent to a member and everything selected in the household collection, when counted and moved to the member's own, then `count` holds no borrowed copy, and the borrowed lot, its loan location and its `loans` row are unchanged while the rest moves. Show it failing once by taking the lots from `CollectionFilter` without `not_borrowed`.

**Implements:** FR-2 | **Satisfies:** AC-3.1, AC-3.2, AC-3.3, AC-3.4, AC-3.5, AC-3.6, AC-3.10, AC-5.10
**Depends on:** T0
**Wave:** 1

## Wave 2: Refusals

### Task T2: Everything the move refuses

**Files:**
- Modify: `app/models/lot/bulk_crossing.rb`
- Modify: `spec/models/lot/bulk_crossing_spec.rb`
- Modify: `spec/models/lot/racing_writes_spec.rb`

**Interfaces:**
- Consumes: T1.
- Produces: the errors T0 declares. `TooMany#message` = "This selection has <n> lots. At most 5,000 can move at once. Filter the collection and move it in parts." (both numbers delimited; `.too_many(count)` builds it, so the page can show it on a GET). `Changed::MESSAGE` = "The selection changed since this page opened. Check the count and move again.". `Unsaveable#lot` and `Lot::CapExceeded#lot` have `entry` and its `set` loaded.

Order inside the block (decision 12, 6 to 8): no selection or no lot (`Lot::BulkMove::NoLotsLeft.new(source)`), the place (404), the limit (before the lots are loaded), the digest, the unsaveable check, the 9,999 cap. The unsaveable check asks the vocabulary of each entry's collectible type once: `finishes_by_entry(entry_ids)` and `conditions`; a lot is refused when `finish` is set and not in its entry's list (no list means none) or `condition` is set and not a key of `conditions`. The lot named by either refusal is the first in the table's order, found by ordering only the offending ids.

**Test cases:**
- `refuses a selection of no lot` — no selection, a selection whose lots are gone, and a selection made in the destination's account (spec 123 AC-3.5) → `NoLotsLeft`, message by the source, nothing changed.
- `answers the first refusal in the spec's order` — no lot with a foreign place → `NoLotsLeft`; a foreign place over the limit → `RecordNotFound`; over the limit and changed → `TooMany`; changed with an unsaveable lot → `Changed`; unsaveable and over 9,999 → `Unsaveable`.
- `refuses a place that is not the destination's` — the source's place, another account's, a deck's own row, `"none"`, `"12abc"` → `RecordNotFound`, nothing changed.
- `refuses more than the limit and allows exactly it` — `stub_const("Lot::BulkCrossing::LIMIT", 2)`: 3 lots → `TooMany`; 2 → moved.
- `refuses a selection that changed since it was counted` — a lot added under the filter, a counted lot removed, a quantity changed: each → `Changed`, nothing moved.
- `refuses a lot that can no longer be saved` — a finish the printing no longer lists; a condition unknown to the vocabulary (written with `update_column`) → `Unsaveable` naming that lot; nothing moved; and each such lot is one `Lot#valid?` refuses.
- `refuses past 9,999, counting selected lots that merge` — destination 9,998 plus 2; and two selected lots summing past the cap → `Lot::CapExceeded` naming the first selected.
- `is refused for a departed member or a stale stamp` — `Household::Crossing::Refused`, nothing changed.
- `rolls both collections back when the source delete fails` — a `CREATE TEMP TRIGGER … BEFORE DELETE ON lots … RAISE(ABORT, 'no')` for the source account → `ActiveRecord::StatementInvalid`, an `INSERT` into `lots` ran before the failing delete, and both collections are as before.
- `leaves a page drawn before the move unable to put a moved lot back` — a standalone example in `spec/models/lot/racing_writes_spec.rb`, modelled on "finds no lot to edit or remove once all have moved" (neither table there fits: a bulk move takes whole lots and deletes the row): read the lot, move it with `Lot::BulkCrossing`, then `revise!` and `remove!` on the stale read raise `RecordNotFound` and nothing changes.
- `refuses when copies of a counted lot were borrowed since` — count a household selection, lend some of a selected lot, then move → `Changed`; counted again, what is left moves and the borrowed copies stay.
- `ignores the other accounts' lot ids among the marks` — a mark for another account's lot and for a destination lot: neither moves or changes.

**Implements:** FR-2 | **Satisfies:** AC-3.7, AC-3.8, AC-3.9, AC-5.3, AC-5.5, AC-5.9, AC-5.11
**Depends on:** T1
**Wave:** 2

## Wave 3: The page and the send

### Task T3: Controller, page, routes and the standing checks

**Files:**
- Create: `app/controllers/collections/crossings_controller.rb`
- Create: `app/views/collections/crossings/new.html.erb`
- Create: `spec/requests/bulk_crossings_spec.rb`
- Modify: `config/routes.rb` (`resource :crossing, only: %i[new create]` in the `collections` scope)
- Modify: `app/controllers/concerns/collection_landing.rb` (`collections/crossings` with the bulk pages)
- Modify: `app/helpers/collections_helper.rb` (the line and the unsaveable sentence)
- Modify: `spec/support/collection_pages.rb` (`crossing_pages` gains the page)
- Modify: `spec/requests/household_wording_spec.rb`, `spec/requests/household_result_lines_spec.rb`, `spec/requests/household_privacy_spec.rb`
- Modify: `spec/import_apply_core_spec.rb` (controller and view)
- Modify: `spec/requests/drawn_for_spec.rb` (its landing table of bulk pages gains the move page)
- Modify: `spec/requests/collection_switch_spec.rb` (a landing from the move page to the collection table, under "where the switch lands"; it has no table of bulk pages)
- Modify: `spec/requests/collection_session_records_spec.rb` (the move page and send get their own expectation per context, not a row of the shared lists: 303 and 422 after the switch by hand, 404 and 404 after the move out of the household, the held records unchanged in both)
- Modify: `spec/requests/household_departures_spec.rb` (a separate assertion, not a row of the list the loop follows: for the removed member the GET and the POST are 404 and nothing is written)

**Interfaces:**
- Consumes: T1, T2; `CrossesCollections` (`other_kind`, `other_collection`, `household_stamp`), `BulkSelected` (`@selection`, `@bulk_path`).
- Produces: `new_collection_crossing_path(page:)`, `collection_crossing_path(page:)`; `CollectionsHelper#crossed_message(result)` → String, `#unsaveable_message(lot)` → String.

Controller: `include CrossesCollections` before `include BulkSelected`. `new` draws the page. `create` reads `params.expect(move: %i[location_id])` and `params[:counted].to_s`, calls `Lot::BulkCrossing` with `Current.user`, `Current.session`, `params[:direction]`, `params[:household_stamp]`; on success `@selection.restart!` under its own query, sort and location, then 303 to `@bulk_path` with `crossed_message`. It rescues `NoLotsLeft` (page shows 0 items), `TooMany`, `Changed`, `Unsaveable`, `Lot::CapExceeded` (`over_cap_message("Nothing moved.", lot)`): each `flash.now[:alert]`, 422, a fresh `Lot::BulkCrossing.count(@selection&.lots || Lot.none)`. `new` sets the same alert from `Lot::BulkCrossing.too_many` when the count is over the limit, so the sentence shows once, in one place, on the GET and the 422. No read of a lot through `Current.account` happens before the crossing on a write other than for a redraw.

View (`MoveBetweenCollections.md`, the bulk page): `<title>` "Move items · Wyrm's Hoard"; `main.c-main.c-page.c-household`; h1 "Move <items_count> to the household collection|your collection"; the app bar with `back_path: @bulk_path` and the tab bar, as `collections/moves/new.html.erb` has; over the limit, a "Cancel" link only (the sentence is the alert); else the form with hidden `direction`, `household_stamp`, `counted` (`id: nil`), the select `move[location_id]` labelled by `by_collection`, "No location" (`""`) leading, then, as separate `p.c-field__hint`: the who-sees-it hint; "They leave their places and decks here." when `placed`; "Prices paid stay as written and are read in <CUR> there." when `priced` and the currencies differ; the button "Move to household|Move to my collection" and "Cancel" to `@bulk_path`.

Result line: "Moved <items> to the household collection|your collection[, <place label>]."

Standing checks: the sweep's list gains `/\AMove [\d,]+ items? to your collection\z/` with its reason; `collections/crossings#create` joins the result-line check's list of routes with a reason ("a move made in the household collection goes to the reader's own, so its line names that one; pinned below"), with an example pinning "Moved 2 items to your collection, <place>."; the privacy spec's `writes_naming` gains a bulk crossing naming another account's place (count of statuses goes up by one). Its `furnish` leaves the requester's selection with no lot, which would answer 422 before the place is looked up: tick `mine.lot` before that example's `before` snapshot, and keep the expectation at 404.

**Test cases:**
- `shows the page for the household collection` / `for the member's own` — heading, document title ("Move items · Wyrm's Hoard", with "Household" in it from the household collection), label, picker options (destination's only), hint, button, hidden `kind`, `direction`, `household_stamp`, `counted`, the collection bar.
- `leads Back and Cancel to the bulk table it came from` — filters, sort and page kept, on the 200 and on a 422.
- `asks the same number of queries whatever the selection holds` — the page, one lot and twenty (`bulk_move_spec.rb`'s pattern).
- `offers No location alone for a destination with no place`, and the move works.
- `says what becomes of prices paid only when currencies differ and a price is paid`.
- `says places and decks are left only when a selected lot has one`.
- `is 404 where households do not show` (GET and POST with `kind` absent or `personal`), `sends a GET with nothing selected to the bulk table`.
- `answers a selection over the limit with the sentence and no button` (200, `stub_const`), and 422 on POST.
- `moves and returns to the bulk table with nothing selected and the line` — both directions, zone label "Deck › Zone", "No location", "1 item", filters and sort kept, a page past the end.
- `moves everything but the borrowed copies` — from the household collection with everything selected and a lot partly lent: the page counts no borrowed copy, and the borrower's deck page shows its borrowed card as before.
- `redraws each refusal with 422, the selection kept and a fresh count` — gone lots (sent twice), changed selection (then succeeds resubmitted), cap, unsaveable.
- `answers 404 for a wrong or missing direction and for a place not of the destination`.
- `is refused when the session switched` (drawn-for alert, bulk table), `with a stale, missing or altered stamp` and `after joining another household` (reload alert, also with nothing selected, never 422).
- `answers a departed member by where the page was drawn` — drawn in the household collection: spec 123's alert; drawn in their own: 404; removed during the request (the stub `lot_crossings_spec.rb` uses): reload alert; nothing written each time.
- `ignores account, household and user params`; `changes nothing on a prefetch`.
- `leaves lines, sitting entries and Got it Undos as changed` — another member's number-entry line and sitting entry too; they read "Changed in your collection", or "Changed in the household collection" after a move out of it; a Got it Undo answers that the copies changed, none points at a destination row.
- `takes moved lots out of another session's selection, marks included` (ticked and every-matching).
- `keeps a pending bulk removal's Undo`; `refuses an import preview drawn before the move` (409 or nothing to change).
- `keeps the household switch for a household of one that moved its last things out`.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-2.6, AC-2.7, AC-3.11, AC-3.12, AC-4.1, AC-4.2, AC-4.3, AC-4.4, AC-4.5, AC-5.1, AC-5.2, AC-5.4, AC-5.6, AC-5.7, AC-5.8, AC-5.10, AC-6.3
**Depends on:** T2
**Wave:** 3

## Wave 4: The bulk bar

### Task T4: The action in bulk mode

**Files:**
- Modify: `app/views/collections/_bulk.html.erb`
- Modify: `app/controllers/collections/selections_controller.rb`
- Modify: `spec/requests/bulk_crossings_spec.rb`
- Modify: `spec/requests/households_reads_spec.rb` (a household's bulk table now offers the action)
- Modify: `docs/design-system/components/BulkForm.md`, `docs/design-system/components/MoveBetweenCollections.md` (built; the fields `household_stamp`, `counted`, `move[location_id]`; the added line; no Undo)

**Interfaces:**
- Consumes: T3's `new_collection_crossing_path`; `Current.households_show?`.
- Produces: bulk action value `go=move_collection`.

The button "Move to household…|Move to my collection…" (`by_collection`), in the bar and in the menu, after "Move to…" and before "Remove", only when `Current.households_show?`. `ACTIONS` gains `move_collection`; `offered?` answers `Current.households_show?` for it; `act` redirects to `new_collection_crossing_path(page:)`.

**Test cases:**
- `offers the action after Move to…, before Remove, in the bar and the menu` — both collections, their labels.
- `offers it after Set condition… when the collection has no place`.
- `offers nothing where households do not show, and treats the value as navigation` — a person alone; a household of one with an empty household collection: ticks recorded, 303 to the bulk table, nothing moved.
- `records the ticks and opens the move page`.
- `answers nothing selected when only borrowed copies match` — "Select all" over borrowed copies alone: "Select at least one item.", nothing moved.
- `answers nothing selected, and a selection all gone, with 422 on the bulk table` — the sentence of each collection.
- `asks no added query for a person alone` — the statements that read `memberships` on `collection_path(bulk: 1)` number the same as on `collection_path(view: "table")`; `asks the same number whatever is selected` — the bulk table of a household member.
- `moves from ticks to line with plain form posts` — PATCH selection, GET page, POST, follow (AC-6.1).

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.5, AC-1.6, AC-6.1
**Depends on:** T3
**Wave:** 4

## Wave 5: Widths and timing

### Task T5: Widths in a browser

**Files:**
- Create: `spec/system/bulk_crossing_spec.rb`
- Modify: `spec/system/small_controls_touch_floor_spec.rb` (row 7's wide controls gain the new button; run the file)

**Interfaces:**
- Consumes: T3, T4; `open_in_narrow_frame(path, width:, ready:)`, `within_narrow_frame`, `narrow_frame_fits?` (`spec/support/narrow_frame.rb`).
- Produces: nothing.

**Test cases:**
- `moves ticked lots to the household collection with scripting` — tick, press the action, pick a place, press the button; the line shows.
- `fits bulk mode and the move page at 360, 640, 800 and 1280px in both collections` — `narrow_frame_fits?` for each, and the action reachable: in `.c-bulkbar__extra` from 640px, in the "More bulk actions" menu at 360px.

**Implements:** FR-1 | **Satisfies:** AC-6.2, AC-6.1
**Depends on:** T4
**Wave:** 5

### Task T6: Timing

**Files:**
- Create: `spec/requests/bulk_crossing_timing_spec.rb`

**Interfaces:**
- Consumes: T3; the seed pattern of `spec/requests/bulk_move_timing_spec.rb`.
- Produces: the figures for `verification.md`.

**Test cases:**
- `moves 5,000 ticked lots in under 2 s` (`:timing`, `:backup, :committed` so that the move really commits, as `spec/models/household/crossing_spec.rb`'s committed examples do) — Given 5,000 lots over 300 places, every one ticked one by one (marks), 500 number-entry lines and 500 sitting entries pointing at them, a quarter merging into destination lots, when the move is posted, then no copy is lost, the request takes under 2 s, and the run reports the request's time, the lock's time (first statement of the crossing to its commit, from `sql.active_record`) and the statement count. Run once with `SCANNER_TIMING=1`.

**Implements:** FR-2 | **Satisfies:** AC-3.9 (at the real limit; the spec's Performance bar)
**Depends on:** T3
**Wave:** 5

## Wave 6: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 6

- `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` in the background: 0 failures. The new and changed system specs by file. The full `bin/ci` runs in the push hook, with a slot.
- Check every acceptance criterion against a test and record it in `verification.md`, with the timing figures and the machine.
- Final review (Opus, read-only), recorded under `## Implementation review`.
- Then session-wrap and `distill-feature` (the area docs `collection-and-lots.md` and `tenancy-and-accounts.md`, `CLAUDE.md`'s status, the specs index, the roadmap), per the brief's finishing order.
