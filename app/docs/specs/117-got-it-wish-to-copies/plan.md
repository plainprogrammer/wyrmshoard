# Implementation Plan: Got It, a Wish into Owned Copies

**Goal:** From a wish's row a collector adds the copies they got, the wish goes down by the same number in one write, and one Undo puts both back.
**Spec:** docs/specs/117-got-it-wish-to-copies/spec.md
**Decisions:** none (spec header: ADR none)
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/`. Targeted tests: `bin/rspec <files>`. Between batches: `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (expect 0 failures) and `bin/ci checks` (expect success). Never two test runs at once in this worktree. The full `bin/ci` and any run of all of `spec/system/` need a slot from the coordinator: implementers never run them.
- Test-first (RSpec, FactoryBot); tag spec types explicitly; multi-expectation examples use `:aggregate_failures`; no `sleep`, no `any_instance_of`, don't stub the object under test.
- Commits: `<type>(117): <message>` (docs/git-convention.md), ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call. Never `--no-verify`, never push.
- Never run: `bin/rails console`/`c`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, `sqlite3`, `curl` with a body or a method, `kamal deploy|rollback|setup`. Never edit `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**` or `.claude/settings*.json`. Use `bin/rails runner` for a one-off; prove a migration reverses with `bin/rails db:migrate:redo`.
- Never read: `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*`, anything under the repository's `deploy/`.
- Do not edit export, import or number-entry files, except exactly: in `app/models/collection_import/working_state.rb` the one added line with the comments it needs, the one Coverage row in `docs/export-format/README.md`, and the left-out list in `spec/export_format_document_spec.rb`. Do not fix `Lot#revise!` (#548).
- Core files name no collectible, source, format or zone key, comments included (`spec/wish_core_spec.rb`). Each task that adds a file under `app/models/wish/`, `app/controllers/wishes/` or `app/views/wishes/` bumps that spec's file count and keeps the comment above it true.
- Code comments name the spec and criterion, never a plan task.
- Every public class, module and method added has a YARD summary (`.claude/rules/code-documentation.md`); `bin/ci checks` fails otherwise.
- UI: only `c-*` classes and tokens from `app/assets/stylesheets/wyrms_hoard/`; follow `docs/design-system/components/GotIt.md`; works without JavaScript.
- Copy, verbatim: "Got it"; "Which printing did you get?"; "Got it: <card name>"; "Wanted: <the row's printing line>, want N."; "Enter a number from 1 to N."; "Choose a finish."; "Choose…"; "This wish changed. Check it and try again."; "Added Q × <name> (<SET · number>) to <place label>, and you still want R."; "Added Q × <name> (<SET · number>) to your collection, and the wish is done."; "Undid Q × <name> (<SET · number>), and you now want R."; "Those copies have changed in your collection, so this can't be undone."; "This can no longer be undone."; "No printing of this card can be added."; "No printing of this card can be added in <Finish>. Edit the wish to change its finish.". Counts of 1,000 or more are delimited. `<name>` is the added printing's `display_name`; `<card name>` is `Wish#card_name`.

## Review Focus

1. **One Undo acting twice.** Two records loaded before either runs must take the copies out once. Pinned in T5: "two loaded records of one Got it".
2. **A stale wish.** Two Got it calls built from one loaded wish must add once. Pinned in T4: "two writes from the wish both showed".
3. **A half write.** A lot over 9,999 or a location gone must leave copies, wish and record as they were. Pinned in T4: "a refused add leaves everything".
4. **The wrong Undo button.** A Got it's id must never post to the bulk removal's Undo. Pinned in T7: "the message's button posts to the Got it's Undo".
5. **An Undo surviving an import.** Pinned in T1: "an apply that writes lots ends it".

## Wave 0: Contracts and Stubs

Wave 0 is the only place fenced code is allowed.

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2
**Files:** Create `spec/models/wish/got_it_contract_spec.rb`, `app/models/wish/got_it.rb`, `app/models/wish/printing_choices.rb`; modify `spec/wish_core_spec.rb` (the model and controller globs become `app/models/wish/**/*.rb` and `app/controllers/wishes/**/*.rb`; the count rises by 2)
**Interfaces:**
- Consumes: nothing.
- Produces: the signatures below. `Wish::Acquisition` and its table come in T1.

**Test cases:**
- `adds the copies and lowers the wish, and Undo puts both back` — Given a wish for 3 of a printing in foil and a session, when Got it takes 2 and the record's `undo!` runs, then the lot of 2 is gone and the wish reads 3.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/wish/got_it.rb
# Turns a wish, or part of it, into owned copies in one write (spec 117 decision 7).
class Wish::GotIt
  # Sentence of a wish that differs from the one the form showed (spec 117 decision 6).
  CHANGED = "This wish changed. Check it and try again."

  # The wish as a form sends it back.
  #
  # @return [Hash{String => String}] "quantity", "printing" (external key or ""), "finish" (key or "")
  def self.shown_for(wish) = raise(NotImplementedError)

  # @param session [Session] whose Undo it will be
  # @param wish [Wish] found through the signed-in account
  # @param printing_key [String, nil] the printing named in the address, read for an any-printing wish only
  # @param fields [Hash{Symbol => String}] quantity, finish, condition, price_paid, location_id
  # @param shown [Hash{String => String}] what the form showed; anything else counts as changed
  # @param location [Location, nil] resolved by the caller through the account
  def initialize(session:, wish:, printing_key:, fields:, shown:, location:) = raise(NotImplementedError)

  # Adds the copies and lowers the wish, or says why not.
  #
  # @return [Symbol] :done, :changed, :invalid or :no_printing
  def save = raise(NotImplementedError)
end

# app/models/wish/printing_choices.rb
# The printings a collector may say they got for a wish for any printing (spec 117 decision 2).
class Wish::PrintingChoices
  PER_PAGE = 12

  # @param wish [Wish]
  # @param set_code [String, nil]
  # @param page [String, nil]
  def initialize(wish:, set_code: nil, page: nil) = raise(NotImplementedError)

  # The choice a request names.
  #
  # @param external_key [String, nil]
  # @return [Catalog::Entry, nil] the printing when it is one of the choices, whatever the set filter
  def find(external_key) = raise(NotImplementedError)
end

# spec/models/wish/got_it_contract_spec.rb
require "rails_helper"

RSpec.describe Wish::GotIt, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:session) { user.sessions.create! }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  it "adds the copies and lowers the wish, and Undo puts both back", :aggregate_failures do
    pending "Got it and its Undo are not built yet" # the task that lands the second of them removes this line
    wish = create(:wish, account:, entry:, finish: "foil", quantity: 3)
    got_it = described_class.new(session:, wish:, printing_key: nil, location: nil,
      fields: { quantity: "2" }, shown: described_class.shown_for(wish))

    expect(got_it.save).to eq(:done)
    expect(account.lots.sole.quantity).to eq(2)
    expect(wish.reload.quantity).to eq(1)

    account.wish_acquisitions.sole.undo!

    expect(account.lots).to be_empty
    expect(wish.reload.quantity).to eq(3)
  end
end
```

Run `bin/rspec spec/models/wish/got_it_contract_spec.rb spec/wish_core_spec.rb`: the contract example is pending (it fails inside `pending`), the guard passes. T4 removes the `pending` line. Commit: `test(117): add the Got it contract and stubs`.

## Wave 1: The record and the choices

### Task T1: The Got it record

**Files:**
- Create: `db/migrate/20261224140117_create_wish_acquisitions.rb`, `app/models/wish/acquisition.rb`, `spec/models/wish/acquisition_spec.rb`
- Modify: `db/schema.rb`, `app/models/account.rb`, `app/models/session.rb`, `app/models/collection_import/working_state.rb`, `script/upgrade/seeds/next.rb`, `docs/export-format/README.md` (Coverage row), `spec/export_format_document_spec.rb` (left-out list), `spec/models/account_spec.rb`, `script/upgrade/rules.rb`, `spec/script/upgrade/expected_changes_spec.rb`, `lib/wyrms_hoard/backup/snapshot.rb` (comment), `spec/wish_core_spec.rb` (count)

**Interfaces:**
- Consumes: nothing.
- Produces: `Wish::Acquisition` with `session`, `account`, `lot` (optional), `wish` (optional), `quantity`, `wish_data`; `scope :usable`; `#usable? -> Boolean`; `#spend! -> void` (sets `wish_data` to nil); `.end_for!(account) -> void`; `.supersede!(session) -> void`; `.snapshot(wish) -> Hash{String => Object}` with `catalog_identity_id`, `catalog_entry_id`, `finish`, `max_price_cents`, `note`, `created_at` (ISO 8601 with microseconds); `Account#wish_acquisitions`, `Session#wish_acquisitions`.

Table as spec "Data Model": `session_id` and `account_id` not null with cascading foreign keys; `lot_id` and `wish_id` nullable with `on_delete: :nullify`; `quantity` not null with check `quantity BETWEEN 1 AND 9999`; `wish_data` json; timestamps; indexes on all four ids; a partial unique index on `session_id` where `wish_data IS NOT NULL` (name it, and keep the plain `session_id` index under its default name). Guard the migration with `if_not_exists`, as `20261224110001_create_wishes.rb` does. After `bin/rails db:migrate`, keep only the `wish_acquisitions` changes and the version in `db/schema.rb` (revert any other dump change, `db/prices_structure.sql` included). `Wish::Acquisition` is nested in `Wish`, so its table is `wish_acquisitions` by convention. `Account` declares it `has_many :wish_acquisitions, class_name: "Wish::Acquisition", dependent: :delete_all`; `Session` declares it beside `bulk_removals` with the same `class_name`. `WorkingState.clear!` gains exactly `Wish::Acquisition.end_for!(account)`; its header comment names the Got it Undo and `clear!` gets a summary line (the comment ratchet judges a changed public method). The new table cascades from `sessions`, so a restore empties it: add `wish_acquisitions` to `Upgrade::ExpectedChanges::RESTORE_ENDS_SESSIONS` and to the list in `expected_changes_spec.rb`, and name it in the comments there, in `Backup::Snapshot#end_sessions!` and in `Session`. `end_for!` and `supersede!` update record by record, as `BulkRemoval.supersede!` does. The upgrade seed creates one record for Ada (the session, one of her lots, one of her wishes). Coverage row text: "| `wish_acquisitions` | Left out | A short-lived way to undo Got it. What it added is in the lots, and what it lowered is in the wishes. |".

**Test cases:**
- `allows one usable record per session` — Given a usable record, when a second usable one is inserted for the session, then the database raises `ActiveRecord::RecordNotUnique`; a spent one is allowed.
- `refuses a quantity outside 1 to 9,999 in the database`.
- `clears lot_id and wish_id when the lot or wish is deleted`.
- `goes with its session and with its account` — Given a record, when the session is deleted with `delete_all`, then it is gone; `spec/models/account_spec.rb` gets the account example.
- `end_for! spends this account's records and no other's`.
- `an apply that writes lots ends it` — Given a usable record, when `CollectionImport::WorkingState.clear!(account)` runs, then it is spent.
- `an applied import that writes lots ends it` — through a real preview and apply, as `spec/requests/wish_untouched_spec.rb` does it (in `spec/models/wish/acquisition_spec.rb`, which includes the import helpers; no import spec is edited).
- `spec/export_format_document_spec.rb` passes with `wish_acquisitions` in the left-out list.
- `spec/script/upgrade/expected_changes_spec.rb` and `spec/script/upgrade/seeds_spec.rb` pass (the latter proves the seed row).

**Implements:** FR-2, FR-3 | **Satisfies:** AC-3.8, AC-5.2, AC-5.3
**Depends on:** T0
**Wave:** 1

### Task T2: The vocabulary question

**Files:**
- Modify: `app/models/mtg/collecting.rb`, `app/models/catalog.rb` (the contract comment), `spec/support/other_collecting.rb`
- Test: the existing spec of `MTG::Collecting` under `spec/models/mtg/`

**Interfaces:**
- Consumes: nothing.
- Produces: `searchable_entries_with(identity, finish) -> ActiveRecord::Relation<Catalog::Entry>`: the card's searchable printings that come in that finish, composable with `in_set`, `newest_first`, `count`, `offset`. `OtherCollecting.searchable_entries_with(_identity, _finish)` returns `Catalog::Entry.none`.

Write the SQL as a correlated `EXISTS` over `mtg_printings` and `json_each(mtg_printings.finishes)` keyed on `mtg_printings.catalog_entry_id = catalog_entries.id` with a bound finish, so only the card's rows are visited.

**Test cases:**
- `lists only the card's searchable printings in the finish` — Given foil and nonfoil-only printings, a retired foil one, a token foil one and another card's foil one, then only the live foil card printings.
- `composes with set, order and count`.
- `is empty for a finish no printing has`.

**Implements:** FR-1 | **Satisfies:** AC-2.1
**Depends on:** nothing
**Wave:** 1

## Wave 2: The choices and the Undo

### Task T3: The printing choices

**Files:**
- Modify: `app/models/wish/printing_choices.rb`
- Create: `spec/models/wish/printing_choices_spec.rb`

**Interfaces:**
- Consumes: `searchable_entries_with` (T2).
- Produces: `#identity`, `#any? -> Boolean` (any choice at all), `#sets -> Array<Catalog::Set>` (of the choices, newest first), `#set_code -> String, nil` (only one of `sets`), `#total_count -> Integer` (set filter applied), `#pagination -> Catalog::Pagination` (of `PER_PAGE`), `#entries -> Array<Catalog::Entry>` (the page, newest first, `set` loaded), `#find(external_key)`.

The choices are `identity.entries.searchable` for a wish with no finish, else the vocabulary's `searchable_entries_with(identity, wish.finish)`. For any-printing wishes only; `identity` is `wish.identity`.

**Test cases:**
- `lists every searchable printing newest first for any finish`.
- `keeps to the wish's finish`.
- `pages by 12 and filters by set` — 13 printings over two sets; `set_code` of an unlisted set reads as nil.
- `find returns only a choice` — nil for another card's, a retired, a wrong-finish, an unknown and a blank key; a choice outside the set filter is found.

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2, AC-2.4, AC-2.5
**Depends on:** T2
**Wave:** 2

### Task T5: The Undo

**Files:**
- Modify: `app/models/wish/acquisition.rb`, `app/models/wish.rb`
- Create: `spec/models/wish/acquisition_undo_spec.rb`

**Interfaces:**
- Consumes: `Wish::Acquisition` (T1), `Wish#matching`.
- Produces: `Wish::Acquisition#undo! -> Undone`, `Undone = Data.define(:quantity, :entry, :wanted, :lot_removed)`; raises `Wish::Acquisition::NotUndoable` (spent), `Wish::Acquisition::CopiesChanged`, `ActiveRecord::RecordInvalid` (a wish over 9,999, or a lot that no longer saves). `Wish#put_back!(quantity, max_price_cents: nil, note: nil) -> Wish`: adds the quantity, keeps its own price and note and takes the given ones only where it has none (the same wish is put back on with neither; only a matching wish is given the old ones); refuses a sum over 9,999 with `combine!`'s sentence (share the check).

`undo!` in one transaction: `lock!` then `usable?`; `account.lots.find_by(id: lot_id)` with at least `quantity`; restore the wish in one private method `restore_wish!` (spec decision 8, the one place the maintainer's possible veto changes): the wish `wish_id` names (through `account.wishes`), else one `matching` an unsaved wish built from `wish_data`, else save that wish (with its `created_at`); then take the copies out (destroy the lot at zero); then `spend!`. `wanted` is the restored wish's quantity.

**Test cases:**
- `takes the added copies out and puts the quantity back` (lot removed, `lot_removed` true).
- `makes a wish gone at zero again` with printing, finish, price, note and `created_at`.
- `takes only the added copies from a merged lot`.
- `refuses when the lot is gone or holds fewer` — nothing changes, record stays usable.
- `refuses a spent record` (used, superseded, ended by `end_for!`).
- `two loaded records of one Got it` — `find` the record twice, run both: the second raises `NotUndoable`, copies out once, quantity back once.
- `adds to the same wish as edited` — quantity and finish edited since.
- `adds to a matching wish added since, keeping its price`, filling a blank note.
- `makes the wish again beside one it was merged into` (different printing).
- `refuses over 9,999` — copies stay, record usable.

**Implements:** FR-2 | **Satisfies:** AC-3.1, AC-3.2, AC-3.3, AC-3.4, AC-3.5, AC-3.6, AC-3.7, AC-3.9, AC-3.10, AC-3.11
**Depends on:** T1
**Wave:** 2

## Wave 3: The one write

### Task T4: The one write

**Files:**
- Modify: `app/models/wish/got_it.rb`
- Create: `app/models/wish/got_it/form.rb`, `spec/models/wish/got_it_spec.rb`
- Modify: `spec/wish_core_spec.rb` (count rises by 1), `spec/models/wish/got_it_contract_spec.rb` (remove the `pending` line)

**Interfaces:**
- Consumes: `Wish::Acquisition` and `#undo!` (T1, T5), `Wish::PrintingChoices#find` (T3), `Lot.add!`, `Lot::Form`.
- Produces: `Wish::GotIt#save -> :done | :changed | :invalid | :no_printing`; readers `entry` (the printing, nil when none), `form` (`Wish::GotIt::Form`), `acquisition`, `added` (Integer), `remaining` (Integer), `location`. `Wish::GotIt::Form < Lot::Form` with `attr_accessor :wish`; `.for(wish:, entry:, **fields)` (quantity defaults to the wish's); `#fixed_finish -> String, nil` (the wish's finish when the printing lists it); `#finish_required? -> Boolean` (no fixed finish and the printing lists finishes).

`save` runs one transaction, in this order: `wish.lock!` (RecordNotFound propagates); the printing is `wish.entry`, else `PrintingChoices.new(wish:).find(printing_key)`; compare `shown` with `shown_for(wish)` first and return `:changed`; then a nil printing raises `ActiveRecord::RecordNotFound` when `printing_key` is present, else `:no_printing`; then the form's validation (`:invalid`); then `Wish::Acquisition.supersede!(session)`, `Lot.add!` (with `location`), `wish_data = Wish::Acquisition.snapshot(wish)` taken before the wish changes, lower the wish (`destroy!` at zero, else `update!`), create the record (`wish` nil when destroyed). `ActiveRecord::RecordInvalid` is rescued outside the transaction: `form.absorb(error.record)`, `wish.reload`, `:invalid`. On `:changed` with a printing, `form` is rebuilt: quantity the wish's now, condition, price and location kept, finish kept when the printing offers it, and `CHANGED` the only error, on `quantity`.

The form's quantity rule replaces `Lot::Form`'s: a whole number from 1 to the wish's quantity, else exactly "Enter a number from 1 to N.". Its finish rule: with a fixed finish the sent finish is ignored and the fixed one used; else when the printing lists finishes a blank one is "Choose a finish."; `Lot::Form`'s "isn't available for this printing" stands.

**Test cases:**
- `adds 2 of 3 and leaves 1` — lot of 2 with finish, condition, price and place; wish 1; record holds quantity 2 and the snapshot.
- `removes the wish at zero` — record's `wish` nil, snapshot kept.
- `merges into a lot of the same identity`.
- `refuses a quantity over the wish, zero, blank and text` — one sentence each, nothing written.
- `a refused add leaves everything` — Given a matching lot of 9,999, then `:invalid` with "One lot can hold at most 9,999 copies.", wish, lot and earlier usable record unchanged; and given a location destroyed after it was built into the call, `ActiveRecord::InvalidForeignKey` with no lot, wish unchanged, no record.
- `two writes from the wish both showed` — two instances of one wish loaded first, both saved with the same `shown`: the second is `:changed`, copies added once; at zero the second raises `RecordNotFound`.
- `counts a changed or missing shown as changed` — lowered, printing edited, finish edited, `{}`; the redrawn form carries only `CHANGED` and the new quantity.
- `uses the wish's finish whatever is sent`; `asks for a finish when the printing has several`; `takes a printing with no finishes`; `offers finishes when the printing lost the wish's`.
- `works on a retired printing wish`.
- `takes a choice for an any-printing wish`, `raises for a printing that is not a choice`, `answers :no_printing with none`.
- `supersedes the session's earlier record`.
- the contract example passes with its `pending` line removed.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.4, AC-1.5, AC-1.6, AC-1.7, AC-1.8, AC-1.9, AC-2.3, AC-2.4, AC-4.2, AC-4.3, AC-4.5, AC-4.6
**Depends on:** T1, T3, T5
**Wave:** 3

## Wave 4: The pages

### Task T6: The Got it pages and the row's menu

**Files:**
- Create: `app/controllers/wishes/acquisitions_controller.rb`, `app/views/wishes/acquisitions/new.html.erb`, `app/views/wishes/acquisitions/choose.html.erb`, `spec/requests/wish_acquisitions_spec.rb`
- Modify: `config/routes.rb`, `app/views/lots/_form.html.erb`, `app/views/wishes/_row.html.erb`, `app/helpers/wishes_helper.rb`, `spec/wish_core_spec.rb`, `spec/requests/wishes_spec.rb` (menu items; replace the assertion that no link to "got" exists, which would now assert nothing), `spec/helpers/wishes_helper_spec.rb` if a helper is added, and any system spec that asserts the row menu's items

**Interfaces:**
- Consumes: `Wish::GotIt`, `Wish::GotIt::Form`, `Wish::PrintingChoices`, `Location.find_placeable!`, `safe_return_to`.
- Produces: routes `new_wish_acquisition_path(wish)`, `wish_acquisition_path(wish)` (`resource :acquisition, only: %i[new create], module: :wishes` inside the wishes resource); on success `flash[:got_it]` holds the record's id and `flash[:notice]` the sentence, 303 to the Wishlist address it came from. `lots/_form` new optional locals `printing_line: nil`, `finish_value: nil`, `finish_required: false`, `shown: nil` (hash posted as `shown[...]` hidden fields); every existing caller renders as before.

Pages exactly as `GotIt.md`: detail app bar (no section, back to the Wishlist), tab bar with none current, `main.c-main.c-page.c-wishes`. The form renders `lots/_form` with submit "Got it", `quantity_max` the wish's, `cancel_path` the Wishlist address, order Printing, Quantity, Finish, Condition, Price, Location. A read-only Printing value writes "SET · number" (" · LANG" when not English, as `deck_set_line`), with the "Retired" tag on a retired one. A required Finish select has "Choose…" first and `required` with several finishes, only the one option chosen with one. The chooser: heading, "Wanted:" line, `c-filterbar` GET form (Set select "All sets", submit "Filter", `return_to` kept), section titled by the card name with "N in <Finish>" or "N printings"/"1 printing", `c-list` rows with "Choose" (`c-sr` text: card name and line), `catalog/pagination`, "Cancel"; with no choice the sentence and "Cancel" only. `turbo-cache-control: no-cache` on the chooser. The collectible must be registered in `Catalog.collecting`, else 404. `create`: `lot` params by `params.expect`, `shown` by `params.permit(shown: %i[quantity printing finish])`; location through `Current.account.locations.find_placeable!` when given; `:done` redirect; `:no_printing` 303 to the chooser; `:changed` with a printing renders 422, without one 303 to the chooser with `CHANGED` as the alert; `:invalid` 422; `ActiveRecord::InvalidForeignKey` is 404. The row's menu: "Got it" first, then "Edit", separator, "Remove". Every "Choose" link, the form's action and both 303s back to the chooser carry `set`, `page` and `return_to`. The wish guard's count rises by 3 (the controller and the two views).

**Test cases:**
- `opens the form for a printing wish` — the page of AC-1.3, and the "Add a location" hint with none.
- `adds, lowers and says so` with a place and a zone ("to Deck › Zone"), and `says the wish is done`.
- `keeps the filter, sort and page` through Got it and Cancel; an off-instance `return_to` falls back.
- `shows the chooser, pages it and opens a chosen printing`; non-English row, accessible name and Printing value carry " · LANG".
- `says so when there is no printing`.
- `answers 404` — another account's wish on new and create, a printing that is not a choice, a foreign or missing location, a deck's own row; nothing written. `signed out goes to sign in`.
- `answers 422 with the sentences and keeps what was typed`; `changed wish: 422 with one sentence, or 303 to the chooser with the alert`; a second identical submission adds nothing.
- `the row menu holds Got it, Edit, Remove`.
- `a printing wish ignores printing=`; `an unchanged any-printing send with no printing goes to the chooser with no alert`.
- `keeps the set and page to the form and back`.
- `escapes a location and a card name in the message` — markup in both names reads as text.
- `runs the same number of queries for 1 and 30 choices` (the chooser and the form).
- Existing lot, proxy-copy specs still pass.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.10, AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-4.1, AC-4.2, AC-4.4
**Depends on:** T4
**Wave:** 4

## Wave 5: The Undo button

### Task T7: The Undo button

**Files:**
- Create: `app/controllers/wishes/acquisitions/undos_controller.rb`, `spec/requests/wish_acquisition_undos_spec.rb`
- Modify: `config/routes.rb`, `app/views/layouts/application.html.erb`, `app/views/shared/_status_message.html.erb`, `spec/wish_core_spec.rb` (count)

**Interfaces:**
- Consumes: `Wish::Acquisition#undo!` (T5), `flash[:got_it]` (T6).
- Produces: `wish_acquisition_undo_path(id)` = `POST /wishlist/acquisitions/:acquisition_id/undo`, routed outside the `:wishes` resource block (which would put `:wish_id` in the path): `scope "wishlist", as: :wish, module: :wishes do resources :acquisitions, only: [] do resource :undo, only: :create, module: :acquisitions end end`; `shared/status_message` gains optional local `got_it: nil`.

The controller finds the record through `Current.account.wish_acquisitions.where(session: Current.session)` (else 404). Success: `BulkRemoval.supersede!(Current.session)` when `lot_removed`, 303 with the "Undid …" notice. `NotUndoable`, `CopiesChanged` and `RecordInvalid` are 303 with the alert; for `RecordInvalid`, a refused wish gives `error.record.errors.first.message` (the cap's sentence, not `full_messages`), and a refused lot (one a refresh left unsaveable) gives the copies-changed sentence. It returns to `return_to` only when its path is `wishes_path` (as `Collections::BulkRemovals::UndosController#return_path` does), else `wishes_path`. The layout passes `got_it: (flash[:got_it] unless flash[:alert])`; the partial draws it as it draws the bulk removal's button, with `return_to: request.fullpath`. The scanner's own status region and `undo:` are unchanged.

**Test cases:**
- `the message's button posts to the Got it's Undo` with `return_to` the shown address, and a bulk removal's message still posts to its own Undo.
- `undoes and says so` on the same filtered page.
- `says the copies changed when the lot no longer saves`; `escapes a card name in the Undo message`.
- `says it can no longer be undone` when sent twice or after a later Got it; `says the copies changed`; `says the wish would pass 9,999`.
- `answers 404 for another session and another account`; signed out goes to sign in.
- `ends the bulk removal's Undo when it removes a lot`.

**Implements:** FR-2 | **Satisfies:** AC-3.1, AC-3.4, AC-3.5, AC-3.7, AC-3.12
**Depends on:** T5, T6
**Wave:** 5

## Wave 6: Browser and documents

### Task T8: Browser specs and touch audits

**Files:**
- Create: `spec/system/got_it_spec.rb`
- Modify: `spec/system/small_controls_touch_floor_spec.rb`, `spec/system/select_touch_floor_spec.rb`; `app/assets/stylesheets/wyrms_hoard/additions.css` only if a measurement fails

**Interfaces:**
- Consumes: T6, T7.
- Produces: nothing.

Follow `spec/system/wishlist_spec.rb` (narrow frame, `system_sign_in_as`). Add the chooser and the form to both audits' page lists.

**Test cases:**
- `gets a card from the row menu and undoes it` — browser: menu, "Got it", chooser, "Choose", submit, message, "Undo", row back.
- `fits 360px` — chooser, form, and the message naming a 60-character location with no space: no sideways scroll.
- the two audits pass with the new pages (controls at least 44px on a coarse pointer).

**Implements:** FR-3 | **Satisfies:** AC-5.1
**Depends on:** T7
**Wave:** 6

### Task T9: Documents

**Files:**
- Modify: `docs/design-system/components/GotIt.md`, `WishRow.md`, `WishlistPage.md`, `StatusAction.md`; `docs/architecture/collection-and-lots.md`, `tenancy-and-accounts.md`, `data-portability.md`, `release-and-deploy.md`; `README.md`; `docs/specs/README.md`; `CLAUDE.md` (the status paragraph only)

**Interfaces:**
- Consumes: the built behaviour.
- Produces: nothing.

`GotIt.md`: the real routes, the `shown` hidden fields (replacing "no hidden field" for them), "This wish changed", the finish fallback, the empty chooser, the Undo sentences. `WishRow.md` and `WishlistPage.md`: "as built" now has Got it. `StatusAction.md`: the Got it's button. `collection-and-lots.md`: a Got it part of the wish list section, with sources per statement (spec 117 decisions, #492), Covers, Glossary, Sources. `tenancy-and-accounts.md`: `wish_acquisitions` among the tenant-owned tables. `data-portability.md`: only the sentence listing what an apply ends, plus that the table is left out. `release-and-deploy.md`: wherever the tables a restore empties are listed or counted (four becomes five). `README.md`: both sentences, the restore's and the new `SECRET_KEY_BASE`'s, also name the Got it Undo (a session holds it as it does a bulk removal's). Specs index: the row for 117, and "Superseded by" for 028, 030, 031, 094, 105 and 110 as the spec's Supersedes says. `CLAUDE.md`: one sentence on Got it after the wish list sentence. Edit only your own lines.

**Test cases:**
- `bin/ci checks` passes (old-name check and YARD included); `bin/rspec spec/design_system_files_spec.rb spec/export_format_document_spec.rb` passes; each statement checked against the code by reading.

**Implements:** FR-3 | **Satisfies:** AC-5.2
**Depends on:** T7
**Wave:** 6

## Wave 7: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 7

- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, `bin/ci checks`, `bin/rspec` of the system files that touch the wish list and the new one; then, with a slot, the full `bin/ci`.
- Check every acceptance criterion against evidence; AC-3.13 is owed to whichever of this pull request and #490's merges second.
- Commit: `docs(117): record the verification`.
