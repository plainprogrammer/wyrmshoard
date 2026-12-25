# Implementation Plan: Move Copies Between My Collection and the Household's

**Goal:** A member moves some or all of one lot's copies between their own collection and the household's, through one crossing service, and no write of a lot puts moved copies back.
**Spec:** docs/specs/139-move-copies-between-collections/spec.md (0.3.2)
**Decisions:** docs/adr/0038-one-write-may-cross-between-two-collections.md
**Created:** 2026-12-25

## Global Constraints

- Every command runs from `app/`. Ruby 4.0.10, Rails 8.1.4, SQLite, RSpec. No new gem, no migration, no new CSS, no JavaScript, no export-format change.
- Test first: a failing example before the code, seen to fail for the right reason. One commit per task, per `docs/git-convention.md` (`feat(139): …`, `fix(139): …`, `test(139): …`), message written to a file and committed with `git commit -F <file>` as its own call, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. Never `--no-verify`, never push.
- "**Must:** every write that touches both collections goes through one object that opens the write, reads the membership and both accounts inside it and refuses anyone else." "**Must not:** take an account, household or user id from a request; write a source or destination row, or judge a write by one, through anything but the two accounts that object hands over; read `Current` inside a model."
- "**Must not:** name a collectible, a finish or a zone key in the crossing, the move or its page." (Comments too.)
- "**Must:** use spec 113's markup, words and `c-household`, with no new CSS." Before touching a view or copy, use the `wyrms-hoard-design-system` skill and read `docs/design-system/components/MoveBetweenCollections.md`.
- New and changed public classes and methods have a YARD summary (`.claude/rules/code-documentation.md`); `bin/yard doc` builds without warnings.
- Checks per task: `bin/rspec <the task's spec files>` and `bin/rubocop <files>`. Never two test runs at once; no full suite, no `spec/system/` as a whole. `bin/ci checks` needs no slot.
- Commands that stall on a prompt, never run: `bin/rails console`/`c`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or method, `kamal deploy|rollback|setup`, edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**`, `.claude/settings*.json`.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, or anything under the repository's `deploy/`.

## The writes a move races (audit, spec decision 10)

A move can change or delete a lot under any other request. Each write of a lot, and how it is closed:

| Write | Reads before its own transaction? | Closed by |
|---|---|---|
| `Lot#revise!` (edit a copy) | Yes: the controller's lot, and the form's quantity | **Task T3:** re-read inside the write; refuse a stale shown quantity |
| `LotsController#destroy` | Yes: the controller's lot | **Task T3:** `Lot#remove!` re-reads inside its write |
| `BulkRemoval#undo!` | Yes: its own `lots_data` (two requests restore twice; no move needed) | **Task T3:** `lock!` inside the write |
| `Lot::Move#call!` | No | `lot.reload` inside its transaction |
| `Lot::MoveIntoZone#call!`, `Deck::Addition#take` | No | lots read by id inside the transaction; no earlier query of them in the request |
| `Deck::Proxy::UseCopies`, `AddCopy` | No | `proxy.reload` inside (clears the query cache); shown counts compared |
| `Wish::GotIt#save`, `Wish::Acquisition#undo!` | No | `lock!` inside; lot read inside |
| `NumberEntry::Line#undo!`, `Scanner::SittingEntry#undo!` | No | `reload` inside; lot read through the account inside |
| `Lot.add!` (add, quick add, number entry, scanner, restore) | No | find-or-initialize inside its transaction |
| `Lot::ConditionChange`, `Lot::BulkMove`, `BulkRemoval.remove!`, `Deck::FormatChange` | No | the selection or zone's lots are loaded inside the transaction |
| `CollectionImport::Apply` | No lot | `replan` reloads the account (clears the query cache) and reads lots inside; fingerprint holds each lot's quantity |

Not ours (spec 141's): proxy add, number-entry add and scanner Set racing a deleted zone.

## Review Focus

1. **A transaction that does not hold the write lock.** A non-joinable outer transaction is deferred. Pinned in T1: "holds the write lock inside a transaction begun deferred".
2. **A cached or pre-read row judged.** Pinned in T2: "judges the lot as it is, not as the caller's query cache has it".
3. **A stale page putting copies back.** Pinned in T3: "refuses an edit drawn before the copies moved, and merges nothing".
4. **A private card landing in another household.** Pinned in T1 (stamp refusals) and T4: "moves nothing for a page drawn in the household since left".
5. **Standing crawls passing because a crossing page was left out.** Pinned in T6: the wording spec's route guard and the drawn-for crawl's `household_stamp` expectation.

## Wave 0: Contracts and Stubs

### Task T0: Crossing contracts

**Implements:** FR-1
**Files:** `app/models/household/crossing.rb`, `app/models/lot/crossing.rb`, `spec/models/household/crossing_spec.rb`
**Interfaces:**
- Consumes: `User#household_collection`, `HouseholdHelpers` (`household_of_two`, `household_collection_of`).
- Produces: `Household::Crossing.stamp(household_collection) -> String`; `Household::Crossing.write(user:, to:, stamp:) { |source, destination| } -> block value`; `Household::Crossing::Refused`; `Lot::Crossing.new(user:, to:, stamp:, lot_id:, location_id: nil, copies: nil)#call! -> self` with readers `count`, `remaining`, `lot`, `place`, `location_id` (String, "" for none), `copies`, `to`.

**Test cases:**
- `yields the own account and the household's in the order of the destination` — Given a household of two, when written with `to: "shared"` then `"personal"`, then the block gets (own, shared) then (shared, own).
- `gives one opaque stamp per collection` — the same text twice, different for another collection, never containing the id as its whole value.
- `refuses and writes nothing` — a user with no household collection; another household's stamp; nil and altered stamp; `to: "other"`; a user removed from the household.
- `rolls both back when the block raises after writing` — AC-3.9.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/household/crossing.rb
class Household::Crossing
  Refused = Class.new(StandardError)

  def self.stamp(household_collection) = raise(NotImplementedError)

  def self.write(user:, to:, stamp:) = raise(NotImplementedError)
end

# app/models/lot/crossing.rb
class Lot::Crossing
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :copies, :string
  attr_reader :user, :to, :stamp, :lot_id, :count, :remaining, :lot, :place

  def initialize(user:, to:, stamp:, lot_id:, location_id: nil, copies: nil)
    super(copies:)
    @user, @to, @stamp, @lot_id, @location_id = user, to, stamp, lot_id, location_id
  end

  def location_id = @location_id.to_s

  def call! = raise(NotImplementedError)
end

# spec/models/household/crossing_spec.rb
require "rails_helper"

# Spec 139 FR-1, decisions 3 to 5: the one way across the two collections (ADR 0038).
RSpec.describe Household::Crossing, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:stamp) { described_class.stamp(shared) }

  def write(to: "shared", stamp: self.stamp, &block) = described_class.write(user: member, to:, stamp:, &block)

  it "yields the own account and the household's in the order of the destination", :aggregate_failures do
    expect(write { |source, destination| [ source, destination ] }).to eq([ member.account, shared ])
    expect(write(to: "personal") { |source, destination| [ source, destination ] }).to eq([ shared, member.account ])
  end

  it "gives one opaque stamp per collection", :aggregate_failures do
    other = household_collection_of(household_of_two(name: "Kit").last)
    expect(described_class.stamp(shared)).to eq(stamp)
    expect(described_class.stamp(other)).not_to eq(stamp)
    expect(stamp).to match(/\A\h{64}\z/)
  end

  it "refuses another household's stamp, none, an altered one and a destination that is neither", :aggregate_failures do
    other = household_collection_of(household_of_two(name: "Kit").last)
    [ { stamp: described_class.stamp(other) }, { stamp: nil }, { stamp: "#{stamp}0" }, { to: "other" } ].each do |wrong|
      expect { write(**wrong) { raise "ran" } }.to raise_error(described_class::Refused)
    end
  end

  it "refuses a user with no household collection" do
    alone = create(:user)
    expect { described_class.write(user: alone, to: "shared", stamp:) { raise "ran" } }.to raise_error(described_class::Refused)
  end

  it "rolls both back when the block raises after writing", :aggregate_failures do
    expect do
      write do |source, destination|
        create(:location, account: destination, name: "Shelf box")
        create(:location, account: source, name: "Blue binder")
        raise "stop"
      end
    end.to raise_error("stop")
    expect([ shared.locations.count, member.account.locations.count ]).to eq([ 0, 0 ])
  end
end
```

Run `bin/rspec spec/models/household/crossing_spec.rb` and confirm it FAILS with `NotImplementedError`. Commit: `test(139): add the crossing's contract`.

## Wave 1: The crossing

### Task T1: `Household::Crossing`

**Files:**
- Modify: `app/models/household/crossing.rb`, `spec/models/household/crossing_spec.rb`

**Interfaces:**
- Consumes: T0.
- Produces: the implementation of T0's contract.

Behaviour: `stamp` is the hex HMAC-SHA256 of the account's id under `Rails.application.key_generator.generate_key("household/crossing")`. `write` runs `ActiveRecord::Base.uncached { ActiveRecord::Base.transaction { … } }` (joining a caller's); its first statement is a write that touches no row (`Account.where(id: nil).update_all("id = id")`, with a comment why); then it reads the user's own personal account by the user's id and `user.household_collection`; raises `Refused` unless both exist, `Account.kinds.value?(to)` and the stamp matches by `ActiveSupport::SecurityUtils.secure_compare`; yields `(the other, to)`. The class comment states the contract of the spec's "What specs 140 to 142 build on" row, `@see file:tenancy-and-accounts.md`.

**Test cases:**
- T0's cases pass.
- `reads past the query cache inside the block` — Given a `ActiveRecord::Base.cache` block that has read a lot, and a raw `ActiveRecord::Base.lease_connection.raw_connection.execute` UPDATE of its quantity, when the block of `write` reads it, then it sees the new quantity.
- `holds the write lock inside a transaction begun deferred` — tags `:backup, :committed` (check `clear_instance!` in `spec/support/backup_helpers.rb`): Given `ActiveRecord::Base.transaction(joinable: false)`, when inside `write`'s block a second `SQLite3::Database.new(ActiveRecord::Base.connection_db_config.database)` with `busy_timeout = 0` runs `BEGIN IMMEDIATE`, then it raises `SQLite3::BusyException`. Must FAIL before the no-row write is added (prove that: add the lock write last).
- `fails, writing nothing, when the caller's snapshot is stale` — tags `:backup, :committed`: Given an outer `transaction(joinable: false)` that has read a row, when a second connection commits a change and `write` is called, then `ActiveRecord::StatementInvalid` (or a subclass) is raised and the block does not run.
- `refuses a member removed from the household` — Given `stamp` taken, when the member leaves (`Household::Leaving`, as `spec/models/household/leaving_spec.rb` does) and `write` is called, then `Refused`.

**Implements:** FR-1 | **Satisfies:** AC-3.8, AC-3.9
**Depends on:** T0
**Wave:** 1

## Wave 2: The move

### Task T2: `Lot::Crossing`

**Files:**
- Modify: `app/models/lot/crossing.rb`
- Create: `spec/models/lot/crossing_spec.rb`
- Modify: `spec/import_apply_core_spec.rb` (add `app/models/household/crossing.rb`, `app/models/lot/crossing.rb` to `files`)

**Interfaces:**
- Consumes: `Household::Crossing.write` / `.stamp`; `Lot::Move::CHOOSE`; `Lot.key_for`; `Lot::FULL_MESSAGE`; `Location.find_placeable!`.
- Produces: `Lot::Crossing#call!` as T0, raising `ActiveRecord::RecordInvalid` (self, message on `copies`), `ActiveRecord::RecordNotFound`, `Household::Crossing::Refused`; after success `count` (Integer moved), `remaining` (Integer left in the source), `lot` (the destination lot, entry loaded), `place` (Location or nil).

Behaviour, all inside `Household::Crossing.write`: `source.lots.find(lot_id)`; `destination.locations.find_placeable!(location_id)` unless blank; `count` = `copies.nil? ? lot.quantity : Integer(copies.strip, 10, exception: false)`, refused unless `1..lot.quantity` with `format(Lot::Move::CHOOSE, lot.quantity)`; the destination's lot of `Lot.key_for(finish, condition, price_paid_cents, place&.id)` and the same entry, else a new one in `destination.lots`, gains `count` and is saved **first**; then the source lot is `destroy!`ed when emptied or `update!`d. A `RecordInvalid` of a lot becomes a `RecordInvalid` of the form: `Lot::FULL_MESSAGE` for `quantity, :too_many`, else each of the lot's `full_messages`, on `copies`.

**Test cases:**

Build with `household_of_two`, `stamp = Household::Crossing.stamp(shared)`, entries `create(:mtg_printing, finishes: %w[nonfoil foil]).entry`.

- `moves all to no location, removing the source` (AC-1.4) — count 3, remaining 0.
- `moves some to a place and merges into the twin there` (AC-1.3, 1.5) — twin keeps `created_at`; twin and a partial source have `updated_at` of now; a new destination lot has `created_at` now (AC-5.5; set old times with `update_columns` first).
- `moves into a deck zone and leaves both decks' proxies alone` (AC-1.6, 1.8) — source lot in a zone too.
- `takes a household lot back` (AC-2.2) — `to: "personal"`.
- `refuses copies out of range and changes neither` (AC-3.1) — "0", "4", "", "-1", "2.5", "x" each give "Choose from 1 to 3 copies."; `copies: nil` moves all.
- `refuses past the cap` (AC-3.2) — twin at 9998, copies 2.
- `finds no place of another collection` (AC-3.3) — source place, another account's, a deck's own row, a removed one, "12abc": `RecordNotFound`, nothing changed.
- `finds no lot of another collection` (AC-3.4) — another member's own, another account's, a lot of the destination, a removed one.
- `refuses a lot the catalog no longer offers` (AC-3.10) — `update_columns(finish: "etched")` then "Finish isn't available for this printing"; `update_columns(condition: "worn")` then "Condition isn't a known condition".
- `carries the price paid as a number and merges only with the same` (AC-4.2) — own USD, household GBP, 400.
- `leaves the source's lists saying changed` (AC-5.1, 5.2, 5.3) — a number-entry line and scanner entry read `changed`/not undoable and point at no lot; a Got it's `undo!` raises `Wish::Acquisition::CopiesChanged`; wishes unchanged.
- `leaves a bulk removal's Undo, which restores into the source` (AC-5.4).
- `judges the lot as it is, not as the caller's query cache has it` — in `ActiveRecord::Base.cache`, read `source.lots.find(id)`, raw-connection UPDATE quantity to 1, then inside `ActiveRecord::Base.transaction` call with copies "3": refused "Choose from 1 to 1 copies."; with `copies: nil` moves 1.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.3 to 1.6, 1.8, 2.2, 3.1 to 3.4, 3.10, 4.2, 5.1 to 5.5
**Depends on:** T1
**Wave:** 2

### Task T3: No write puts moved copies back

**Files:**
- Modify: `app/models/lot.rb`, `app/controllers/lots_controller.rb`, `app/views/lots/edit.html.erb`, `app/models/bulk_removal.rb`
- Create: `spec/models/lot/racing_writes_spec.rb`, `spec/requests/lot_racing_writes_spec.rb`

**Interfaces:**
- Consumes: `Lot::Move.new(lot:, to:, copies:).call!`, `Lot::Crossing` (T2).
- Produces: `Lot::CHANGED = "This lot changed. Check the quantity and try again."`; `Lot#revise!(attributes, shown_quantity: nil) -> Lot`; `Lot#remove! -> Integer` (the copies removed; raises `RecordNotFound` when gone).

Behaviour: `revise!` calls `lock!` first inside its transaction (reload; SQLite already holds the write lock), then refuses with `Lot::CHANGED` on `quantity` when `shown_quantity.present?` and it is not the stored quantity, then assigns. `LotsController#update` passes `shown_quantity: params[:shown_quantity]`, passes `location:` only when the request has the key, and on the stale refusal redraws with the current quantity in the field; `edit.html.erb` passes `shown_quantity:` to `lots/form` (the partial already has the local): the submitted value on an ordinary 422, `@lot.quantity_in_database` otherwise. `remove!` is `with_lock { quantity.tap { destroy! } }`. `LotsController#destroy` loads the entry first, calls `remove!`, and says the number it returns. `BulkRemoval#undo!` does `lock!` then `raise NotUndoable unless undoable?` inside its transaction.

**Test cases:**
- Model, each as "read the lot, cross or move, then write the stale object", once with `Lot::Move` and once with `Lot::Crossing`:
  - `refuses an edit drawn before the copies moved, and merges nothing` (AC-6.1) — lot of 3 NM, a twin with another condition; move 2; `stale.revise!(attrs_with_quantity_3_and_twin_condition, shown_quantity: "3")` raises with `Lot::CHANGED`; every quantity unchanged.
  - `merges only what is left when no quantity is shown` — the same without `shown_quantity` and without a quantity attribute: the twin gains 1.
  - `finds no lot to edit or remove once all have moved` (AC-6.2) — `revise!` and `remove!` raise `RecordNotFound`, nothing changes (crossing; and a whole `Lot::Move` that merged into a twin).
  - `removes what is left` (AC-6.3) — returns 1.
  - `restores a bulk removal once for two that read it` (AC-6.4) — two `BulkRemoval.find`s; second `undo!` raises `NotUndoable`; quantities restored once.
- Request (`PATCH lot_path`, `DELETE lot_path`):
  - `answers the old edit page with 422, the current quantity and the sentence` — GET edit, move, PATCH with `shown_quantity: "3"`; body has `Lot::CHANGED` and `value="1"` in quantity and `shown_quantity`; then a second PATCH as redrawn saves.
  - `keeps the shown quantity through another refusal` — a bad price with `shown_quantity: "3"` redraws the hidden field as 3.
  - `says the copies it removed` — DELETE after a partial move: "Removed 1 × …".
  - `answers 404 for a removal of a lot that has moved` — no notice.
- Existing `spec/requests/lots_spec.rb`, `spec/models/lot_spec.rb`, `spec/requests/lot_locations_spec.rb` and bulk removal specs still pass.

**Implements:** FR-1 | **Satisfies:** AC-6.1 to 6.4
**Depends on:** T2
**Wave:** 2

## Wave 3: The page

### Task T4: Controller, route, move page and landing

**Files:**
- Create: `app/controllers/concerns/crosses_collections.rb`, `app/controllers/lots/crossings_controller.rb`, `app/views/lots/crossings/new.html.erb`, `spec/requests/lot_crossings_spec.rb`
- Modify: `config/routes.rb` (`resource :crossing, only: %i[new create], module: :lots` under `resources :lots`), `app/controllers/concerns/collection_landing.rb` (add `"lots/crossings"` to the card list), `spec/import_apply_core_spec.rb` (the concern, controller and view)

**Interfaces:**
- Consumes: `Lot::Crossing`, `Household::Crossing.stamp`, `DrawnForCollection::RELOAD`, `collection_landing(address, account:)`, `Location::Choices`, `location_options`, `lot_line`, `lot_place`, `set_number`, `by_collection`.
- Produces: `CrossesCollections` with private `other_kind -> String`, `other_collection -> Account`, `household_stamp -> String` (all `helper_method`), `refuse_crossing`; routes `new_lot_crossing_path(lot)`, `lot_crossing_path(lot)`; controller `lots/crossings`.

`CrossesCollections`: `before_action` 404 (`raise ActiveRecord::RecordNotFound`) unless `Current.households_show?`; for a request that is not GET/HEAD, 404 unless `params[:direction] == other_kind`; `rescue_from Household::Crossing::Refused, with: :refuse_crossing`, which does `redirect_to collection_landing(request.fullpath, account: Current.account), status: :see_other, alert: DrawnForCollection::RELOAD`.

`Lots::CrossingsController`: `new` reads `Current.account.lots.includes({ location: :parent }, entry: :set).find(params[:lot_id])`; `create` reads **no** lot before `Lot::Crossing#call!` and passes `copies: params.expect(move: %i[copies location_id])[:copies].to_s` (absent is blank), `to: params[:direction]`, `stamp: params[:household_stamp]`; on success 303 to `catalog_entry_path(move.lot.entry, **card_params)`; on `RecordInvalid` reads the lot and redraws with 422. Line: `"Moved N × Name (SET · 1) to the household collection[, <place label>][, and R is|are still in your collection]."`, and for `to: "personal"` "to your collection" and "in the household collection"; numbers delimited.

View: exactly the design doc's "A lot: the move page" (in `lots/moves/new.html.erb`'s shape, `main.c-main.c-page.c-household`, appbar and tabbar): title "Move copies · Wyrm's Hoard"; heading, stats (`lot_line · lot_place · ×N · in your collection|in the household collection`), hidden `direction` and `household_stamp` (`kind` is added by `form_with`), Copies, the picker over `Location::Choices.new(other_collection)` with `[["No location", ""]]` leading and nothing left out (drawn even when the destination has no place), its hint, the price line only when the lot has a price and the currencies differ (`Price paid stays <%= @lot.price_paid %> and is read in <%= other_collection.currency %> there.`), "Move to household" / "Move to my collection", Cancel.

**Test cases:**

A request spec, with `sign_in_as`, `use_household_collection`, `drawn_for_own` and `drawn_for_household`.

- `draws the page both ways` (AC-1.2, 2.1) — heading, stats, label, options (only the destination's places and zones), hint, buttons, hidden fields, title.
- `draws the form for a destination with no place` (AC-1.7).
- `says what becomes of the price only when the currencies differ` (AC-4.1) — "4.00"/"1234.50", equal currencies, no price.
- `moves and says where` (AC-1.3, 1.4, 1.6, 2.2, 2.4) — each exact line, `from=collection` carried.
- `keeps a household of one in the household collection` (AC-2.3).
- `answers 422 with the field's error` (AC-3.1 including absent, 3.2, 3.10).
- `answers 404` (AC-3.3, 3.4, 3.6 with no kind and own kind, 3.7).
- `leaves kind=shared to the drawn-for rule when households do not show` (AC-3.6).
- `refuses a page drawn before the switch` (AC-3.5).
- `moves nothing for a page drawn in the household since left` (AC-3.8) — GET as household A's member, leave and join B as the household helpers and `Household::Leaving` do, POST with the old stamp: card page, `DrawnForCollection::RELOAD`, no collection changed; also no stamp and an altered one, with no Referer.
- `answers a household page sent after a change of household` (AC-3.8a) — in the own collection the drawn-for alert; switched into B's, the reload alert on the collection page.
- `lands the switch on the card's page` (AC-1.9) — POST `working_collection_path` with `return_to: new_lot_crossing_path(lot)`.
- `sends a visitor to sign in`.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.2 to 1.4, 1.7, 1.9, 2.1 to 2.4, 3.1 to 3.8a, 4.1
**Depends on:** T2
**Wave:** 3

## Wave 4: The way in and the standing checks

### Task T5: The row menu item

**Files:**
- Modify: `app/views/catalog/entries/_copies.html.erb`, `spec/requests/lot_crossings_spec.rb`

**Interfaces:**
- Consumes: `new_lot_crossing_path`, `Current.households_show?`, `by_collection`.
- Produces: the menu item.

After "Move copies", when `Current.households_show?`: `link_to by_collection("Move to household collection…", "Move to my collection…"), new_lot_crossing_path(lot, **card_params), class: "c-menu__item"`.

**Test cases:**
- `offers the move after Move copies when households show` (AC-1.1, 2.1) — both wordings, order of the menu's links.
- `offers nothing where households do not show` — person alone; a visitor on the open catalog (`:public_catalog`) sees no lot rows.

The spec's claim that the item costs no query is verified by reading (`households_show?` is memoised and the layout asks it) and recorded in `verification.md`.

**Implements:** FR-2 | **Satisfies:** AC-1.1
**Depends on:** T4
**Wave:** 4

### Task T6: The standing checks learn crossings

**Files:**
- Modify: `spec/support/collection_pages.rb`, `spec/requests/drawn_for_forms_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/requests/household_result_lines_spec.rb`

**Interfaces:**
- Consumes: T4's routes; `CrossesCollections`; `Household::Crossing.stamp`.
- Produces: `CollectionPagesHelpers#crossing_pages(records) -> Array<String>`, `#crossing_write_routes -> Array<String>`, `#crossings_show?(records) -> Boolean`.

`crossing_write_routes` = the `write_routes` whose controller includes `CrossesCollections`. `crossings_show?(records)` = `records[:account].shared? || records[:account].user.household_collection_shows?`, asked at each call. `pages(records)` appends `crossing_pages(records)` (`[ new_lot_crossing_path(records[:lot]) ]`) only then. The drawn-for crawl subtracts `crossing_write_routes` from its guard when they don't show, and expects one `input[name=household_stamp]` in every form posting to one. The wording spec's route guard adds `crossing_pages(records)` always; its `allowed_sentences` gains, each with the reason "the member's own collection, the destination, seen from the household's (spec 139)": the heading "Move copies of … to your collection", "Place in your collection", "Only you can see them there.", "Move to my collection" (button) and "Move to my collection…" (menu), and the line "Moved … to your collection…". The result-lines table gains `"lots/crossings#create"` (a partial move from the household collection: `post lot_crossing_path(owned)` with `direction: "personal"`, `household_stamp:`, `move: { copies: "1", location_id: "" }`), and one example pinning the whole-lot line "Moved 2 × House Card (…) to your collection." with the reason: a crossing names the collection the copies went to (spec 113).

**Test cases:**
- The three request specs and `spec/requests/drawn_for_spec.rb` pass, and each new expectation is seen to fail when the crossing page, its stamp field or its sentence is left out (try one by hand, then restore).

**Implements:** FR-2 | **Satisfies:** AC-2.4
**Depends on:** T4
**Wave:** 4

## Wave 5: The flow and the rules

### Task T7: A system example, and the tenancy rule

**Files:**
- Create: `spec/system/lot_crossings_spec.rb`
- Modify: `.claude/rules/multi-tenancy.md`

**Interfaces:**
- Consumes: everything above; `system_sign_in_as`, `open_in_narrow_frame` (as `spec/system/lot_moves_spec.rb`).
- Produces: nothing.

The rule gains one line: a write of two accounts goes only through `Household::Crossing` (ADR 0038), which reads both inside its write; every other request works in one collection; a write of a lot reads it again inside its own transaction.

**Test cases:**
- `gives copies to the household from a card's page at 360px` — Given a household of two and a lot of 3 in the own collection, when the page is opened at 360px it doesn't scroll sideways; the row menu's "Move to household collection…" is followed by keyboard, 2 copies go to "Shelf box", and the status says the line; then the switch shows them in the household collection.

**Implements:** FR-2 | **Satisfies:** AC-1.1 to 1.3
**Depends on:** T5, T6
**Wave:** 5

## Wave 6: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 6

- `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then `bin/rspec spec/system/lot_crossings_spec.rb spec/system/lot_moves_spec.rb spec/system/households_spec.rb`; all pass. The full suite runs in the pre-push hook, with a slot.
- Each acceptance criterion checked against an example and recorded in `verification.md`.
- Implementation review (`opus`, high, read-only), recorded under `## Implementation review`.
- Area docs and the spec index by `distill-feature`: `tenancy-and-accounts.md`, `collection-and-lots.md`, `MoveBetweenCollections.md` and `ItemPage.md` where they say what is not built, `CLAUDE.md`'s status line.
