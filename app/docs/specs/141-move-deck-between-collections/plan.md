# Implementation Plan: Move a deck between my collection and the household's

**Goal:** A member moves a whole deck, with its zones, copies and proxies, to the other collection from the deck's page.
**Spec:** docs/specs/141-move-deck-between-collections/spec.md (v1.0.2)
**Decisions:** docs/adr/0038-one-write-may-cross-between-two-collections.md, docs/adr/0028-decks-are-locations-with-zones.md
**Created:** 2026-12-25

## Global Constraints

- No schema change and no migration.
- Every write of both collections goes through `Household::Crossing.write` (ADR 0038). No account, household or user id is read from a request.
- "A move writes its lots and proxies in batches, so its statements never grow one per lot or proxy; none grows with a lot's quantity. The confirmation page's queries do not grow with the deck."
- Words are spec 113's and the spec's. Never "transfer", "share" or "give" for a move.
- Deck files (`spec/deck_core_spec.rb`'s list) name no collectible, source, format or zone key but `considering`, comments included, and the spec's file count is kept right.
- Pages and writes pass spec 127's two standing checks and spec 123's drawn-for crawl.
- UI follows `docs/design-system/` (invoke the `wyrms-hoard-design-system` skill before a view or copy): `c-*` classes and tokens only, no new CSS, works without JavaScript.
- Public classes and methods under `app/models`, `app/helpers` and concerns have a comment saying why (`.claude/rules/code-documentation.md`).
- Suite: `bin/rspec <files>` per task, expected 0 failures; at the end `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and `bin/ci checks`, each 0 failures. Never run two test runs at once. Never run a full `bin/ci` or all of `spec/system/`.
- One commit per task, per `docs/git-convention.md`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; write the message to a file and run `git commit -F <file>` alone.
- Commands that would prompt and are not to be run: `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with production, `bundle update`/`add`, `bin/importmap pin`, `sqlite3`, `curl` with a body or method, `kamal deploy|rollback|setup`. Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, any `*.sqlite3*` file or `../deploy/`.

## Review Focus

1. **A write that read the deck before the move.** A missed case is a 500 or a row across two collections. Pinned in T3: test cases "a proxy add racing a move answers 404", "a number entry add racing a move says the location is gone", "a scanner Set racing a move is refused", "ticking rows as their deck moves is no error".
2. **A failure after the destination's rows are written.** The deck must not end up in both or neither. Pinned in T1: test case "rolls everything back when removing the source fails".
3. **A request naming someone else's deck.** Pinned in T2: test case "404 for a deck that isn't the working collection's".
4. **A deck no save would accept today.** Validations must not stop it (spec decision 1). Pinned in T1: test case "moves a deck no save would accept".
5. **Another member's working state.** Nothing may point across. Pinned in T4: test case "another member's sitting, list and selection let go".

## Wave 0: Contracts and Stubs

### Task T0: The mover's contract

**Implements:** FR-1, FR-2
**Files:**
- Create: `app/models/deck/crossing.rb`, `spec/models/deck/crossing_spec.rb`
- Modify: `spec/deck_core_spec.rb` (the file count of "covers every file of the feature" rises by 1; extend its comment)

**Interfaces:**
- Consumes: `Household::Crossing.write(user:, to:, stamp:) { |source, destination| }`, `Household::Crossing.stamp(household_collection)`.
- Produces: `Deck::Crossing.new(user: User, to: String, stamp: String|nil, deck_id: String|Integer)`; `#call! -> self`; `#name -> String|nil`; `Deck::Crossing::Blocked#reason -> :name_taken|:full`, `#name -> String`, `#deck_id -> String`.

**Test cases:**
- `moves a deck whole` — Given a member's own deck with a lot and a proxy, when `call!` with `to: "shared"`, then the household collection has a deck of that name with them and the own collection has none.
- `refuses a taken name and writes nothing` — Given a place of the same name in the household collection, when `call!`, then `Blocked` with `reason` `:name_taken` and no row changes.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/deck/crossing.rb
# Moves a whole deck, its zones, their copies and their proxies, between a member's own collection and their household's
# (spec 141), inside {Household::Crossing.write}. The destination's rows are new and the source's are deleted in the same
# write (spec 141 decision 8), so nothing that held an id of the deck can write across the two afterwards.
# Collectible-agnostic.
#
# @see file:collection-and-lots.md
class Deck::Crossing
  # The destination can't take the deck: its name or its limit. Nothing was written.
  class Blocked < StandardError
    # @return [Symbol] `:name_taken` or `:full`
    attr_reader :reason
    # @return [String] the deck's name, and its location id in the source, for the refusal page
    attr_reader :name, :deck_id

    # @param reason [Symbol]
    # @param name [String]
    # @param deck_id [String]
    def initialize(reason, name, deck_id)
      @reason, @name, @deck_id = reason, name, deck_id
      super("the destination can't take the deck: #{reason}")
    end
  end

  # @return [String, nil] the moved deck's name, nil until {#call!} has succeeded
  attr_reader :name

  # A move not yet made. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {Household::Crossing.stamp} gave the page
  # @param deck_id [String, Integer] the deck's location id in the source
  def initialize(user:, to:, stamp:, deck_id:)
    @user, @to, @stamp, @deck_id = user, to, stamp, deck_id.to_s
  end

  # Moves the deck. It reads every row itself inside the write. Call it once; it joins a caller's transaction under
  # {Household::Crossing}'s rule.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordNotFound] when the id is no deck of the source
  # @raise [Deck::Crossing::Blocked] when the destination has the name or is full
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    raise NotImplementedError
  end
end
```

```ruby
# spec/models/deck/crossing_spec.rb
require "rails_helper"

# Spec 141 FR-1, FR-2: a whole deck moved between a member's own collection and the household's.
RSpec.describe Deck::Crossing, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def own = member.account

  def deck_of(account, name: "Goblins") = create(:deck, account:, name:)

  def furnished(account)
    deck = deck_of(account)
    create(:lot, account:, entry:, finish: "nonfoil", quantity: 2, location: deck.zone("main"))
    create(:deck_proxy, account:, zone: deck.zone("main"), entry:, quantity: 3)
    deck
  end

  def crossing(deck, to: "shared", stamp: Household::Crossing.stamp(shared))
    described_class.new(user: member, to:, stamp:, deck_id: deck.location_id)
  end

  def state = [ Location, Deck, Lot, Deck::Proxy ].map { it.order(:id).map(&:attributes) }

  it "moves a deck whole", :aggregate_failures do
    deck = furnished(own)

    moved = crossing(deck).call!

    expect(moved.name).to eq("Goblins")
    expect([ own.locations.count, own.decks.count, own.lots.count, own.deck_proxies.count ]).to eq([ 0, 0, 0, 0 ])
    arrived = shared.decks.sole
    expect(arrived.name).to eq("Goblins")
    expect(shared.lots.sole).to have_attributes(location: arrived.zone("main"), quantity: 2)
    expect(shared.deck_proxies.sole).to have_attributes(zone: arrived.zone("main"), quantity: 3)
  end

  it "refuses a taken name and writes nothing", :aggregate_failures do
    deck = furnished(own)
    create(:location, account: shared, name: "goblins")
    before = state

    expect { crossing(deck).call! }.to raise_error(described_class::Blocked) { expect(it.reason).to eq(:name_taken) }
    expect(state).to eq(before)
  end
end
```

Run `bin/rspec spec/models/deck/crossing_spec.rb` and confirm both examples FAIL with `NotImplementedError`; `bin/rspec spec/deck_core_spec.rb` passes. Commit: `test(141): add the deck crossing's contract`.

## Wave 1: The mover

### Task T1: `Deck::Crossing`

**Files:**
- Modify: `app/models/deck/crossing.rb`, `spec/models/deck/crossing_spec.rb`

**Interfaces:**
- Consumes: T0's signatures; `Lot.key_for(finish, condition, price_paid_cents, location_id)`; `Location::MAX_PER_ACCOUNT`; `Location.top_level`; `Location::ID_TEXT`; `Deck#remove!`.
- Produces: `#call!` as T0 states it.

**How** (contract, in this order, all inside the block of `Household::Crossing.write`):
1. A `deck_id` that doesn't match `Location::ID_TEXT` raises `ActiveRecord::RecordNotFound`; then `source.decks.includes(:location).find_by!(location_id:)`.
2. `Blocked(:name_taken)` when a top-level location of the destination has the location's `name_key`; then `Blocked(:full)` when the destination's top-level count is `>= Location::MAX_PER_ACCOUNT`.
3. Make the destination's rows with `insert!`/`insert_all!` (no validations, spec decision 1; say why in a comment), every row with `account_id` of the destination and one `Time.current` as `created_at` and `updated_at`: the deck location (name and `name_key` copied), the `decks` row, the zones in the source's id order (`returning: %w[id name_key]`, and map old zone to new by `name_key`, which is unique within a deck; the order of returned rows is not relied on), then lots and proxies in the source's id order, in slices of `BATCH = 500`, each lot's `lot_key` from `Lot.key_for` with its new zone's id. An empty set inserts nothing (guard the zones too).
4. Delete the source's lots by id in slices (`delete_all`, with the comment `models.md` asks for), then `deck.remove!` (the foreign keys take the zones, the `decks` row and the proxies, and null a sitting's place).
5. Set `name`.

**Test cases:**

Beyond T0's two.
- `keeps everything a deck is made of` — Given a Commander deck with lots in two zones (finishes, conditions, a price paid, none) and proxies in two zones, when moved, then the destination's deck has the same collectible type and format, zones by key and name in the same order, each lot's printing, finish, condition, price, quantity and each proxy's printing, finish, quantity in the same zone and order, every row added and changed at the frozen time of the move, and each lot's `lot_key` equals `Lot.key_for` with its new zone id. (AC-1.5, decision 1)
- `gives every row a new id` — Given a moved deck, then no id of its old location, `decks` row, zones, lots or proxies is in the database. (decision 8)
- `moves a deck to the member's own collection and back` — Given a household deck moved to own then to shared, then it has the name, format, zones, lots and proxies it had, and another member's own collection is unchanged. (AC-2.3, AC-2.4)
- `moves a deck no save would accept` — Given in turn an unregistered format, a zone key the format no longer lists, a lot with a finish and a condition the printing no longer offers, a proxy with a finish its printing no longer offers, a retired printing and a proxy of another collectible type (make each with `update_columns`), when moved, then each arrives unchanged. (AC-1.7)
- `moves an empty deck` — Given a deck with no lot and no proxy, then its location, `decks` row and zones arrive.
- `changes nothing else` — Given other decks, places and unplaced and placed lots in both collections, then none changes. (AC-1.8)
- `refuses a full destination` — Given 500 top-level locations in the destination, then `Blocked(:full)`, nothing written; given 499 and zones beyond, then it moves; given a destination full and holding the name, then `:name_taken`. (AC-3.2 to AC-3.4)
- `takes a name a zone has` — Given a destination zone named as the deck, then it moves. (decision 2)
- `is 404 for what isn't the source's deck` — Given another account's deck id, a place's id, a zone's id, "12abc", a removed deck and a deck already moved, then `RecordNotFound`, nothing written. (AC-3.7, AC-3.10)
- `is refused without the household's stamp` — Given no stamp, an altered one, or another household's, then `Household::Crossing::Refused` before any lookup of the deck (a stamp refusal with a missing deck id raises `Refused`), nothing written. (AC-3.8a)
- `rolls everything back when removing the source fails` — Given a temp trigger made in the test (`CREATE TEMP TRIGGER fail_deck_removal BEFORE DELETE ON locations BEGIN SELECT RAISE(ABORT, 'fail_deck_removal'); END`, through `ActiveRecord::Base.lease_connection.execute`; dropped in an `ensure`) and a scanner sitting whose place is a zone of the deck, when `call!`, then `ActiveRecord::StatementInvalid`, and locations, decks, lots, proxies and the sitting are as before. The trigger stops the location's delete before anything cascades, so also give one of the deck's lots a number-entry line, a sitting entry, a bulk mark and a Got it record, which the lot delete changes first, and assert each is as before. (AC-3.11)
- `writes in statements that don't grow with the deck` — Given decks of 2 and of 20 lots and 2 and 20 proxies, when each is moved, then `count_queries` is the same. (Performance)

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.5, AC-1.7, AC-1.8, AC-2.3, AC-2.4, AC-3.2, AC-3.3, AC-3.4, AC-3.10, AC-3.11
**Depends on:** T0
**Wave:** 1

## Wave 2: The pages and the send

### Task T2: The menu item, the confirmation, the move and its refusals

**Files:**
- Create: `app/controllers/decks/crossings_controller.rb`, `app/views/decks/crossings/new.html.erb`, `app/views/decks/crossings/refused.html.erb`, `spec/requests/deck_crossings_spec.rb`
- Modify: `config/routes.rb` (inside `resources :decks`: `resource :crossing, only: %i[new create], module: :decks`), `app/views/decks/show.html.erb`, `app/helpers/decks_helper.rb`, `spec/deck_core_spec.rb` (count +3), `spec/support/collection_pages.rb`, `spec/requests/household_result_lines_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/requests/household_privacy_spec.rb`

**Interfaces:**
- Consumes: `Deck::Crossing` (T0); `CrossesCollections` (`other_kind`, `other_collection`, `household_stamp`, its 404s and its `Refused` rescue); `FindsDeck#set_deck(param = :deck_id)`; `by_collection(own, household)`.
- Produces: `new_deck_crossing_path(deck)`, `deck_crossing_path(deck)`; `DecksHelper#deck_move_sentence(copies, proxies) -> String`, `#deck_move_refusal(blocked) -> String`.

**How:**
- The controller includes `CrossesCollections` and `FindsDeck`, with `before_action :set_deck, only: :new` declared after the include, so households-show answers first. `new` reads the copies (`@deck.holdings.copies`), the proxies (`@deck.proxies.sum(:quantity)`), and whether a price paid moves to another currency (`Current.account.currency != other_collection.currency` and `exists?` on the deck's zones' lots with a price). `create` reads nothing before `Deck::Crossing.new(user: Current.user, to: params[:direction], stamp: params[:household_stamp], deck_id: params[:deck_id]).call!`, then redirects to `decks_path` with 303 and "Moved <name> to the household collection." or "Moved <name> to your collection."; it rescues `Deck::Crossing::Blocked` by rendering `refused` with `:conflict`.
- Views follow `MoveBetweenCollections.md`'s deck section: `main.c-main.c-page.c-decks.c-household` > `section.c-confirm`; appbar `section: :decks, detail: true, back_path: deck_path(...)`; tabbar. `new`: `h1.c-pagehead__title` "Move <name> to the household collection?" / "Move <name> to your collection?"; one `p` with `deck_move_sentence` then "Everyone in the household can see and change it there." / "Only you can see it there."; when prices change, a second `p` "Prices paid stay as written and are read in <CODE> there."; `button_to "Move deck"` (primary) with `params: { direction: other_kind, household_stamp: }`, and a "Cancel" secondary link to the deck. Title `Move deck · Wyrm's Hoard`.
- `refused`: `h1` "<name> can't move yet", `p` `deck_move_refusal`, one secondary link "Back to <name>" to `deck_path(blocked.deck_id)`.
- `deck_move_refusal`: "<The household collection|Your collection> already has a place or a deck named “<name>”. Rename one of them, then move the deck." or "… already has 500 places and decks. Remove one, then move the deck." (the number from `Location::MAX_PER_ACCOUNT`). The holder is the destination: the household collection when the request works in the own one.
- Menu: in `decks/show`, between "Change format" and the separator, when `Current.households_show?`: "Move to household collection…" / "Move to my collection…" to `new_deck_crossing_path(@deck)`.
- Standing checks: `crossing_pages` gains `new_deck_crossing_path(records[:deck])`. The refusal page is drawn by a POST, so `pages_after_a_write`, inside its `crossings_show?` branch, also makes a place named "Empty deck" in the other collection unless it has a location of that name, posts `deck_crossing_path(records[:empty_deck])` with `kind`, `direction` and the stamp, and yields "a deck crossing's refusal" (use `empty_deck`: nothing moves, so no later page loses rows). After the yield it destroys the place, only when it made one: a second pass of the drawn-for crawl fills the other collection with a deck of that name. The wording sweep also gains `\AYour collection already has (a place or a deck named “.+”|500 places and decks)\.\z` with its reason. The result-lines table gains `"decks/crossings#create"` in `writes` (direction "personal", the stamp of `shared`, the `deck` record) and in `lines` ("Moved Izzet Tempo to your collection."); add `def self.names(route)` returning `/to your collection\.\z/` for that route and `names_the_household` otherwise, with a comment saying why, and use it in the example. The wording sweep gains two patterns, each with its reason: `\AMove .+ to your collection\?\z` and `\AOnly you can see it there\.\z`. The privacy spec's `requests_naming` gains `[ :get, new_deck_crossing_path(deck) ]` and `[ :post, deck_crossing_path(deck), crossing_fields(kind) ]`.

**Test cases:**

In `spec/requests/deck_crossings_spec.rb`.
- `offers the move in the deck's menu` — Given households show, then the menu links are "Change format", the move item for the working collection, "Remove deck", in that order, with the separator before "Remove deck"; the Decks list has no move link. (AC-1.1, AC-2.1)
- `offers nothing where households don't show` — Given a member alone, then no move item, and both addresses (the POST with a `kind` the drawn-for rule accepts) answer 404, nothing changes. (AC-1.2, AC-3.8)
- `draws the confirmation` — Given 74 copies and 2 proxies, then the heading, sentence, fields `kind`, `direction`, `household_stamp`, "Move deck" and "Cancel", and no write; from the household, "to your collection?" and "Only you can see it there." (AC-1.3, AC-2.2)
- `words the contents` — Given 1 and 1; copies only; proxies only; neither; 1,200 copies, then the sentences of AC-1.4. (AC-1.4)
- `names the currency when prices paid change meaning` — Given USD to GBP with a priced lot, then the sentence with GBP; with one currency, or no price, none. (AC-5.2)
- `asks no more queries for a larger deck` — Given decks of 2 and 20 lots and proxies, then `count_queries` of the page is the same. (Performance)
- `moves and says so` — Given each direction, when posted, then 303 to Decks with the line, the deck gone from the source's list and, after switching, listed in the destination's with the same counts; a member who is not a manager can. (AC-1.6, AC-2.1, AC-2.3)
- `the other member uses the moved deck` — Given a deck moved to the household collection, when the other member, working there, opens Decks, renames it, moves copies of a zone lot to "No location" with Move copies and then removes the emptied deck, then each succeeds. (AC-1.10)
- `shows the refusal` — Given the name taken, and 500, in each direction, also when added after the page was drawn, then 409 with the heading, sentence, one "Back to <name>" link, nothing changed. (AC-3.1, AC-3.2, AC-3.5)
- `lands a stale page` — Given a session switched since the page was drawn, then the drawn-for alert; given a member who left and joined another household, or no stamp, then no change and the reload alert on Decks. (AC-3.6, AC-3.8a)
- `404 for a wrong direction` — Given none, the source's kind, "other", then 404, nothing changes. (AC-3.9)
- `404 for a deck that isn't the working collection's` — Given another account's deck, a place, a zone, "12abc", on both addresses, then 404; a second press after a move is 404. (AC-3.7, AC-3.10)
- `sends a visitor to sign in` — both addresses. (AC-3.12)
- `leaves the deck's old addresses answering 404` — Given a moved deck, when its show, edit, format, removal, check, new proxy, proxy edit, selection and crossing addresses are requested in either collection, then each 404. (AC-1.9)
- `lets a household of one take its deck` — Given a household of one with a household collection, then the move to own works; where that empties the household collection, the own collection's deck page then has no move item and `new_deck_crossing_path` is 404. (AC-2.5)

Run: `bin/rspec spec/requests/deck_crossings_spec.rb spec/requests/drawn_for_forms_spec.rb spec/requests/household_result_lines_spec.rb spec/requests/household_wording_spec.rb spec/requests/household_privacy_spec.rb spec/requests/households_reads_spec.rb spec/requests/household_wording_pages_spec.rb spec/requests/decks_spec.rb spec/requests/deck_pages_spec.rb spec/deck_core_spec.rb`. Then run `bin/rspec spec/requests/drawn_for_forms_spec.rb` again: it passes twice in a row (the coordinator's condition at Gate B), and both results go in the report.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.1 to AC-1.4, AC-1.6, AC-1.9, AC-1.10, AC-2.1, AC-2.2, AC-2.3, AC-2.5, AC-3.1, AC-3.2, AC-3.5 to AC-3.10, AC-3.12, AC-5.2
**Depends on:** T1
**Wave:** 2

## Wave 3: What races a move, and what it leaves behind

### Task T3: The writes that lose what they read mid-request

**Files:**
- Modify: `app/controllers/decks/proxies_controller.rb`, `app/controllers/collections/number_entries/lines_controller.rb`, `app/controllers/scanner/sittings_controller.rb`, `app/models/bulk_selection.rb`
- Create: `spec/requests/deck_crossing_racing_writes_spec.rb`

**Interfaces:**
- Consumes: `Deck::Crossing` (T1).
- Produces: nothing.

**Two commits** (the coordinator's condition at Gate B): first the bulk ticks' fix alone, with its test, since spec 140 also works around `BulkSelection` and merges before this; then the three controllers.

**The bulk ticks' fix, test first:** reproduce the error as it happens on `main` today after a lot removal, with no deck move: a request that ticks a lot which is removed between the read of the shown rows and the write fails with `ActiveRecord::InvalidForeignKey` (a 500). See the test fail that way before changing `mark!`. Its cases go in `spec/models/bulk_selection_spec.rb` and a request spec of the bulk selection; the deck move's case stays in the racing spec.

**How:** A spec makes the race with `allow(<collaborator>).to receive(<method>).and_wrap_original`, which runs the real move after the controller's read and before its write: `Deck::Proxy::Addition.new`, `NumberEntry.add!`, `Scanner::Sitting.choose!`. Move from the household collection into the own one or back with `Deck::Crossing`, not by deleting rows by hand.
- Proxies: `rescue_from(ActiveRecord::InvalidForeignKey) { raise ActiveRecord::RecordNotFound }`, as `LotsController` does. If the add returns false instead because the zone's deck read found nothing, answer 404 there too.
- Number entry: rescue `ActiveRecord::InvalidForeignKey` in `create`: build the `LineForm` again from the same params (extract a private method), call `valid?`, which puts `Location.gone_message` on the field, and `render_page(status: :unprocessable_content)`; if the rebuilt form is valid, the foreign key failed for another reason, so re-raise.
- Scanner Set: rescue `ActiveRecord::InvalidForeignKey` in `update` with `refuse(Location.gone_message(Current.account))`.
- Bulk ticks: `record!` reads the shown lots before its transaction and `include!` runs after its caller's write, so `mark!` can insert a mark for a lot that has gone (a foreign key, a 500). Make `mark!` open a transaction and keep only `account.lots.where(id: lot_ids).ids` before inserting, with a comment saying why. This fixes `record!`, `include!` and `after_move!`; run `spec/requests/bulk_*_spec.rb` with the task. The case below is model-level: `allow(selection).to receive(:transaction).and_wrap_original` runs the move first, on its first call only (`mark!` calls `transaction` too). Keep `mark!`'s `if lot_ids.any?` guard ahead of the new transaction and read; also run `spec/models/bulk_selection_spec.rb` and `spec/requests/query_counts_spec.rb`.

**Test cases:**
- `a proxy add racing a move answers 404` — Given a move between the zone's read and the add, then 404, no proxy added in either collection. (AC-4.8)
- `a number entry add racing a move says the location is gone` — Given a move after the location is judged, then 422 with the gone message on Location, the select no longer offers the zone, no lot and no line. (AC-4.8)
- `a scanner Set racing a move is refused` — Given a move after the zone is read, then 422 with the gone message, the picker doesn't offer the zone, the sitting keeps what it had. (AC-4.8)
- `the other writes of a lot and a zone answer as for one that is gone` — Pins, a move made after the page was drawn and before the send: lot edit and removal (404), Move copies into a zone (404), bulk Move to… a zone (404), Add to deck (404), Got it into a zone (404), format change and Use my copy (404), a proxy count change (nothing changes, no 500). Each: no lot or proxy of one collection in a location of the other. (AC-4.7, AC-4.8)
- `ticking rows as their deck moves is no error` — Given a selection ticking a lot of the deck, when the deck moves between the read of the shown rows and the write, then nothing raises and no mark names a moved lot. (AC-4.8)
- `the addresses that name the zone behave as for a removed location` — Pins: the collection filter with `location=<zone id>` and `deck:<id>` shows all, a new lot naming the zone is 404, number entry naming it says the location is gone, and scanner Set naming it is refused. (AC-4.7)

**Implements:** FR-1 | **Satisfies:** AC-4.7, AC-4.8
**Depends on:** T1
**Wave:** 3

### Task T4: What is left behind, the walk, and the documents

**Files:**
- Create: `spec/requests/deck_crossing_working_state_spec.rb`, `spec/system/deck_crossings_spec.rb`
- Modify: `docs/design-system/components/MoveBetweenCollections.md`, `docs/specs/README.md` (rows 123 and 127 only)

**Interfaces:**
- Consumes: T2's routes and pages.
- Produces: nothing.

**Test cases:**

The request cases are pins of what the foreign keys already do; a failure is a finding, to be fixed in the file at fault with the case as its test.
- `another member's sitting, list and selection let go` — Given, for the mover and for another member working in the household collection, a sitting whose place is a zone and with entries in the deck, number-entry lines on its copies and a wish line, and a bulk selection ticked and one "Select all" under the deck's filter, when the deck moves, then the sitting has no place and keeps its condition and entries, its next card goes to no location, a sitting left with no entry, place or condition is dropped at the next scanner page, entries and lines read as changed with no place and no Undo, wish lines are unchanged, and each bulk action changes no moved lot and answers as for lots that are gone. (AC-4.1, AC-4.2, AC-4.3, AC-4.5)
- `Got it's Undo is refused` — then neither wish nor lot changes. (AC-4.4)
- `a bulk removal's Undo brings the copies back in no location` — with the message that counts them. (AC-4.6)
- `an import preview made before the move is judged against the collection after it` — applying it writes nothing of the other collection. (AC-4.9)
- `wishes are unchanged and You own follows` — (AC-5.1)
- `prices read in the destination's currency` — the same stored number, shown in GBP. (AC-5.3)
- `each export holds what its collection holds` — the deck, copies and proxies in the destination's file only, the version unchanged. (AC-5.4)
- `the card page follows` — Owned, In decks, Free to use and "In decks" in each collection. (AC-5.5)
- system `moves a deck to the household collection from its page at 360px` — keyboard to the menu item, "Move deck", the status line, the deck in the household collection's Decks page, nothing scrolls sideways; as `spec/system/lot_crossings_spec.rb` does.

**Documents:** `MoveBetweenCollections.md`'s deck section gets the built form (hidden `kind`, `direction`, `household_stamp`), the empty and proxies-only sentences and the currency paragraph. `docs/specs/README.md`: row 123's "Superseded by" gains "141 (AC-8.2, for a deck move's words)", row 127's "141 (AC-4.1 and decision 4, for a deck move's words)". The area docs and `CLAUDE.md`'s status are the distillation step's, after the implementation review.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-4.1 to AC-4.6, AC-4.9, AC-5.1, AC-5.3, AC-5.4, AC-5.5
**Depends on:** T2
**Wave:** 3

## Wave 4: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 4

- Run `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, `bin/ci checks` and `bin/rspec spec/system/deck_crossings_spec.rb`, one at a time; 0 failures.
- Check every acceptance criterion of the spec against evidence, in `verification.md`.
