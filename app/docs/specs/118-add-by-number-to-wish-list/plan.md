# Implementation Plan: Add by Number to the Wish List

**Goal:** A line of Add by number can go to the wish list, with a per-line Undo that takes back only what it added.
**Spec:** docs/specs/118-add-by-number-to-wish-list/spec.md
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/`. Ruby 4.0.10, Rails 8.1.4, SQLite.
- Tests: targeted `bin/rspec <files>` while working, `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (0 failures) and `bin/ci checks` (green) at the end of a task. Never run `bin/ci`, `bin/ci rspec` or all of `spec/system/` (full runs need a slot from the coordinator). Never two test runs at once. Never push.
- Never run `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or method, `kamal deploy|rollback|setup`; never edit `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**` or `.claude/settings*.json`. Use `bin/rails runner` or a spec instead. Never answer a permission prompt.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, or anything under the repository's `deploy/`.
- No change to `app/models/wish.rb`, `app/views/wishes/`, or any export or import file.
- Number entry's files name no collectible type, source or finish, comments included (`spec/number_entry_core_spec.rb`).
- New or changed public methods carry a comment saying why (`.claude/rules/code-documentation.md`). Views use only `c-*` classes and token variables; read the `wyrms-hoard-design-system` skill before touching a view or stylesheet.
- One commit per task, `<type>(118): …`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; one git operation per shell call; never `--no-verify`.
- Copy, verbatim: "Add to", "Collection", "Wishlist", "on your wishlist", "Changed in your wishlist", "That wish has changed, so this can't be undone here.", "<name> isn't a card, so it can't go on your wishlist.", "Added <n> × <name> (<SET> · <number>, <finish>) to your wishlist.", "You now want <n>.", "Undid <n> × <name> from your wishlist."

## Review Focus

1. **Undo touching more than the line added.** A wish edited, lowered or replaced since the line must be left alone. Pinned in T1: test case "a wish edited since the line can't be undone".
2. **Undoing a wish line ending the bulk Undo.** `UndosController` supersedes it when `undo!` returns true. Pinned in T3: test case "undoing a wish line keeps the bulk Undo".
3. **A removed location refusing a wish line** on a field that isn't drawn. Pinned in T2: test case "skips the location check for a wish line".
4. **A wish line writing a lot, or a collection line writing a wish.** Pinned in T1: test case "a wish line writes a wish and no lot".
5. **The migration rebuilding `number_entry_lines`** (SQLite) losing lines or their lot. Pinned in T1: test case "keeps every line and its lot going down and up".

## Wave 0: Contracts and Stubs

### Task T0: Migration, model contract and contract tests

**Implements:** FR-1, FR-2, FR-3
**Files:** `db/migrate/20261224120001_add_destination_to_number_entry_lines.rb`, `db/schema.rb`, `app/models/number_entry.rb`, `app/models/number_entry/line.rb`, `spec/models/number_entry_wishlist_spec.rb`
**Interfaces:**
- Consumes: `Wish.add!(account:, identity:, entry:, finish:, quantity:)`, `Lot.add!`.
- Produces: `NumberEntry::WISHLIST = "wishlist"`; `NumberEntry.destination(value) -> "wishlist" | "collection"`; `NumberEntry.add!(account:, entry:, quantity:, finish:, line_key:, location: nil, destination: "collection") -> NumberEntry::Added`; `NumberEntry::Line#to_wishlist?`, `#wish`, `#undoable?`, `#undo! -> Boolean` (true only when a lot was removed).

**Test cases:**
- `a wish line writes a wish and no lot` — Given an account with no wishes, when `add!` gets `destination: "wishlist"`, then one wish on that printing and finish exists, no lot, and the line points at the wish.
- `undoing it removes the wish` — Given that line, when `undo!`, then no wish, the line is undone and `undo!` returned false.

**Depends on:** nothing
**Wave:** 0

```ruby
# db/migrate/20261224120001_add_destination_to_number_entry_lines.rb
# A line of number entry goes to the collection or to the wish list (spec 118). The list is working state, so existing
# lines take the default and nothing is backfilled. SQLite copies the table for the foreign key and the check inside the
# migration's transaction, which is safe because nothing references number_entry_lines.
class AddDestinationToNumberEntryLines < ActiveRecord::Migration[8.1]
  def change
    add_column :number_entry_lines, :destination, :string, null: false, default: "collection"
    add_reference :number_entry_lines, :wish, foreign_key: { on_delete: :nullify }
    add_check_constraint :number_entry_lines, "destination IN ('collection', 'wishlist')", name: "number_entry_lines_destination_known"
  end
end

# app/models/number_entry.rb (additions; add! gains the keyword, its body is T1's)
WISHLIST = "wishlist"

# Where a request's `to` sends a line (spec 118 decision 2): only the wish list is named, anything else is the collection.
def self.destination(value) = value == WISHLIST ? WISHLIST : "collection"

# app/models/number_entry/line.rb (additions)
enum :destination, { collection: "collection", wishlist: "wishlist" }, prefix: :to, default: "collection", validate: true
belongs_to :wish, optional: true

# spec/models/number_entry_wishlist_spec.rb
require "rails_helper"

# Spec 118: a line that goes to the wish list, added and taken back.
RSpec.describe NumberEntry do
  let(:account) { create(:user).account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def add(quantity: 1, finish: "nonfoil", to: entry, line_key: SecureRandom.hex(16))
    described_class.add!(account:, entry: to, quantity:, finish:, line_key:, destination: "wishlist").line
  end

  it "a wish line writes a wish and no lot", :aggregate_failures do
    line = add(quantity: 2)
    expect(account.wishes.sole).to have_attributes(entry:, finish: "nonfoil", quantity: 2, max_price_cents: nil, note: nil)
    expect(account.lots).to be_empty
    expect(line).to have_attributes(wish: account.wishes.sole, lot: nil, to_wishlist?: true)
  end

  it "undoing it removes the wish", :aggregate_failures do
    line = add
    expect(line.undo!).to be(false)
    expect(account.wishes).to be_empty
    expect(line.reload.undone_at).to be_present
  end
end
```

Run `bin/rails db:migrate:primary`, commit only the `schema.rb` hunks of this migration, and confirm the two contract tests FAIL. Commit: `test(118): add contract tests for wish lines`.

## Wave 1: Model and form

### Task T1: Wish lines in the model

**Files:**
- Modify: `app/models/number_entry.rb`, `app/models/number_entry/line.rb`, `script/upgrade/seeds/next.rb`
- Test: `spec/models/number_entry_wishlist_spec.rb`, create `spec/migrations/add_destination_to_number_entry_lines_spec.rb`

**Interfaces:**
- Consumes: T0's.
- Produces: the behaviour of T0's signatures. `add!` reads `destination` through `NumberEntry.destination`; with `"wishlist"` it calls `Wish.add!(account:, identity: entry.identity, entry:, finish:, quantity:)` inside its transaction, ignores `location`, and records `destination` and `wish`; a line key already listed answers as before. `Line#undoable?` for a wish line: not undone, the wish exists, is the account's, has the line's `catalog_entry_id` and `finish`, and `quantity >= line.quantity` (spec decision 7). `Line#undo!` for a wish line reads the wish through `account.wishes`, destroys it at zero or lowers it, and returns false. `NumberEntry#kept_lines` preloads `:wish`. `Line` holds "a wish line has no lot, a collection line no wish" (`validates :lot, absence: true, if: :to_wishlist?` and `validates :wish, absence: true, if: :to_collection?`). The class comments of `NumberEntry` and `Line` are updated. `next.rb` gains one wish line beside its collection line.

**Test cases:**
- `a wish line ignores the location and takes only its own kind of target` — Given `location:` passed with a wish line, then no lot; a wish line given a lot, and a collection line given a wish, are invalid.
- `merges into the matching wish and keeps its price and note` — Given a wish of 2 with a price and a note, when a wish line adds 1, then one wish of 3 with both kept.
- `leaves an any-printing wish and another finish alone` — Given an any-printing wish of the card, one of the printing in another finish and one of the printing in any finish, when a wish line adds, then all three are unchanged and a fourth exists.
- `a printing with no finishes` — Given an entry listing none, when added with `finish: nil`, then the wish has no finish and the line is undoable; with an existing no-finish wish for the printing, one wish holds the sum.
- `records nothing past 9,999` — Given a wish of 9,998, when a line adds 2, then `ActiveRecord::RecordInvalid`, the wish is 9,998 and no line.
- `adds once per line key` — Given one key twice, then the wish rose once and `replayed` is true the second time.
- `undo takes back only the line` — Given a wish of 2 with price and note and a line that added 1, when undone, then 2 with both kept.
- `two lines in one wish undo in either order` — Given lines of 2 then 1, when undone oldest first (and, in a second example, newest first), then the wish is gone after both and the other line stayed undoable after the first.
- `a wish edited since the line can't be undone` — Given in turn: the wish removed, merged into another by `revise!`, revised to another finish, revised to any printing, lowered below the line's quantity; then `undoable?` is false and `undo!` raises `NotUndoable` leaving the wish as it is.
- `a raised or annotated wish still can` — Given the wish's quantity raised and a note added, when undone, then quantity falls by the line's and the note stays.
- `lists wish lines without a query per line` — Given 1 and then 5 wish lines, when `kept_lines` is loaded and each asked `undoable?`, then the query count is the same.
- `keeps every line, its lot and the table's rules going down and up` — Migration spec, after the transactional pattern of `spec/migrations/add_one_row_check_to_instance_settings_spec.rb`, read with SQL between down and up (the model's enum can't load without the column): a collection line keeps its `lot_id` and, after up, reads "collection" with no `wish_id` and can be undone; the foreign keys (list and account cascade, lot and wish nullify), the unique `[number_entry_id, line_key]` index, the quantity check and `number_entry_lines_destination_known` are there.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-2.1, AC-2.3, AC-2.4, AC-2.5, AC-2.9, AC-3.1 to AC-3.5, AC-3.9
**Depends on:** Wave 0
**Wave:** 1

### Task T2: The line form knows the destination

**Files:**
- Modify: `app/models/number_entry/line_form.rb`
- Test: `spec/models/number_entry/line_form_spec.rb` (its existing `add_attributes` example gains `destination: "collection"`)

**Interfaces:**
- Consumes: `NumberEntry::WISHLIST`, `Catalog::Entry#wishable?`.
- Produces: `LineForm` attribute `destination` (string, default `"collection"`); `#wishlist? -> Boolean`; `#add_attributes` includes `destination:`. For a wish line `location_known` is skipped, and an `entry` that is not `wishable?` adds to `:number` the sentence "<entry.name> isn't a card, so it can't go on your wishlist." The class comment says so.

**Test cases:**
- `refuses a printing that isn't a card for the wish list` — Given an entry of kind `token` and `destination: "wishlist"`, then invalid with that sentence on number; with "collection" it is valid.
- `refuses a picked match that isn't a card` — Given two matches, one a token, and its key picked with wishlist, then the same sentence.
- `skips the location check for a wish line` — Given `location` naming no location of the account, then valid for wishlist and invalid for collection.
- `passes the destination on` — `add_attributes[:destination]` is what was given, "collection" by default.
- `keeps the finish rule` — Given a finish the entry doesn't offer and wishlist, then "isn't available for this printing".

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.8, AC-2.6, AC-2.7, AC-2.10
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: Requests

### Task T3: Controllers and notices

**Files:**
- Modify: `app/helpers/number_entries_helper.rb`, `app/controllers/concerns/number_entry_page.rb`, `app/controllers/collections/number_entries/lines_controller.rb`, `app/controllers/collections/number_entries/lines/undos_controller.rb`
- Test: `spec/requests/number_entry_wishlist_spec.rb` (create)

**Interfaces:**
- Consumes: T1's and T2's.
- Produces: `NumberEntryPage#destination -> "wishlist" | "collection"` (from `params[:to]`), `@destination` set by `render_page`, and a helper `NumberEntriesHelper#number_entry_destination_params(destination) -> Hash` (`{ to: "wishlist" }` or `{}`), the one home of decision 2's address, used by `page_path` here and by T4's views. `render_page` and `LinesController` build the form with `destination:`; its notice comes from the stored line: a wish line reads "Added … to your wishlist.", then "You now want N." when the line's wish wants more than the line added (first answer and replay alike); a `RecordInvalid` whose record is a `Wish` shows `error.record.errors[:quantity].first` as the alert, else `Lot::FULL_MESSAGE`. `UndosController`: notice "Undid <n> × <name> from your wishlist." plus "You now want N." (both notices write N with `to_fs(:delimited)`) while the wish remains (`Current.account.wishes.find_by(id: line.wish_id)` after `undo!`); `WISH_CHANGED = "That wish has changed, so this can't be undone here."` for a wish line's `NotUndoable`.

**Test cases:**
- `adds three numbers as three wishes` — Given `to=wishlist` and three posts, then three wishes, no lot, each notice as AC-2.2 and each redirect carrying `to=wishlist`.
- `says what is now wanted on a merge, also on a replay` — Given a wish of 2, when a line of 1 is posted twice with one key, then both notices end "You now want 3." and the wish is 3.
- `shows the wish cap as the alert` — Given 9,998 wanted, then 422 with AC-2.8's sentence and no line.
- `refuses a card that isn't one` — Then 422, AC-2.6's sentence, the typed number kept, no lot, wish or line.
- `refuses what a collection line refuses` — Given `to=wishlist` with an unknown number, quantity 0 and an empty number, then 422 each and no wish, line or lot.
- `the chosen match becomes the wish` — Given two card matches and `to=wishlist`, when posted with `pick:`, then one wish on that printing, no lot, and the redirect carries `to=wishlist`.
- `runs the same queries for a list of 1 and of 20` — Count a wish line's post as `spec/requests/number_entries_spec.rb` counts its queries.
- `an import apply ends the list and keeps the wishes; a retired printing's line can still be undone`.
- `reads any other to as the collection` — Given `to=bogus`, then a lot and no wish, and no `to` in the redirect.
- `undo answers` — AC-3.1 and AC-3.2's notices; a changed wish gives 422 with `WISH_CHANGED`.
- `another account's wish line is 404` — Then "That line is no longer in your list." and the other account's wish unchanged.
- `undoing a wish line keeps the bulk Undo` — Given an undoable bulk removal of the session, when a wish line whose quantity equals its wish's is undone (so the wish goes), then the removal is still `undoable?`, and after a collection line's lot-removing Undo it is not. Set it up as `spec/requests/lots_spec.rb` does, with `BulkRemoval.create!(session: user.sessions.last, account:, copies: 1, lots_data: [])`.
- `Done keeps the wishes` — Given a list of both kinds, when Done, then redirect to the collection, no lines, wishes and lots kept.
- `the collection destination touches no wish` — Given a matching wish, when a collection line is added and undone, then the wish is unchanged.

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.6, AC-2.8, AC-2.9, AC-2.11, AC-3.1, AC-3.2, AC-3.6, AC-3.8, AC-3.10
**Depends on:** T1, T2
**Wave:** 2

## Wave 3: Page and documents

### Task T4: The control and the list

**Files:**
- Create: `app/views/collections/number_entries/_destination.html.erb`
- Modify: `app/views/collections/number_entries/{show,_chosen_set,_set_form,_line_form,_choice,_line,_list}.html.erb`, `app/helpers/number_entries_helper.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css` (inside the "Number entry (spec 026)" block; the reduced-motion block must stay last), `docs/design-system/components/NumberEntry.md`
- Test: `spec/requests/number_entry_wishlist_spec.rb`, `spec/system/number_entry_spec.rb`, `spec/system/small_controls_touch_floor_spec.rb`, `spec/number_entry_core_spec.rb` (18 files become 19)

**Interfaces:**
- Consumes: `@destination`, `number_entry_destination_params`, `NumberEntry::WISHLIST`, `Line#to_wishlist?`, `Line#undoable?`.
- Produces: `_destination` partial `(destination:, keep:)`: a GET form to `collection_number_entry_path` of class `c-numentry__destination`, hidden fields from `keep` (on the line form: type, set, language, finish, location; on the set form: none), a visible "Add to" label, and a `c-seg` `role="group"` named "Add to" with two `button_tag type: "submit"` buttons of plain text (no `c-seg__label`, hidden fields with `id: nil`, no `min-height` rule of its own) carrying `aria-pressed`: "Collection" with `name: nil`, "Wishlist" with `name: "to", value: "wishlist"`. It is the first child of `.c-numentry` whenever a form shows. The language form, line form, choice buttons, set form and Undo's `page_params` carry `to=wishlist` (nothing for the collection), and "Change set" links it. With the wish list the line form draws no Location select, and posts the chosen location as a hidden `line[location]` when there is one. A wish line's row adds " · on your wishlist", its Undo's `aria-label` ends " on your wishlist", and it reads "Changed in your wishlist" when not undoable. CSS: `.c-numentry__destination` is a wrapping flex row with `--space-2` gap. `NumberEntry.md` describes the control and the wish line.

**Test cases:**
- `offers Add to with Collection pressed` — Request, scoped to `.c-numentry__destination [role=group] button` (the header and tab bar already say "Collection" and "Wishlist"): both buttons and `aria-pressed` on the set form and the line form, also for `to=bogus` and `to[]=wishlist` (200, Collection pressed); the set field still autofocused.
- `the choice buttons keep the wish list` — Request: `to=wishlist` and two matches post to a 422 whose every `.c-numentry__choice form` has a hidden `to=wishlist`, with Wishlist pressed and the line form carrying `to`.
- `keeps the wish list through the page` — Request: with `to=wishlist`, every form and the "Change set" link carry it, no `#line_location` select, a hidden `line[location]` when chosen, and a set-form submit redirects with it.
- `marks wish lines and changed ones` — Request: both kinds in one list, "This list: 2 lines, …", "on your wishlist", the Undo names, and "Changed in your wishlist" after the wish is removed.
- `works without scripting` — Request (full page loads): choose Wishlist, choose a set, add, undo.
- `chooses Wishlist, adds from the keyboard and returns to Collection` — System: `click_button "Wishlist"` within `.c-numentry__destination` (number focused, no Location field), add three numbers, click "Collection" there and the earlier location shows.
- `fits 360px` — System: narrow frame as the existing 360px example, `to=wishlist`, ready on `.c-numentry__destination`, Wishlist pressed, no sideways scroll.
- Touch floor: the "number entry" row of the audit lists `[ ".c-numentry__destination .c-seg button", nil ]`, and a row for `to: "wishlist"` is added if the audit's table takes a second number entry path without changing other examples.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.1 to AC-1.7, AC-2.1, AC-3.4, AC-3.7
**Depends on:** T3
**Wave:** 3

### Task T5: Area doc and status

**Files:**
- Modify: `docs/architecture/collection-and-lots.md`, `CLAUDE.md` (the "Superseded by" entries in `docs/specs/README.md` are the distillation step's, not this task's)

**Interfaces:**
- Consumes: the behaviour of T1 to T3, as the spec states it.
- Produces: in Number entry, the destination, wish lines, their Undo states (source "spec 118 decision N / AC-N.M" inline, "[#494]" in the text) and the two new messages in Named constants; in The wish list, number entry as a third way to add; the sources and distillation log entries ("spec 118's pull request"); one sentence in `CLAUDE.md`'s status paragraph after Add by number's.

**Test cases:**
- `the documents say what the code does` — Read each changed statement against the spec and the code; `bin/ci checks` is green (YARD builds the area docs).

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-3.7
**Depends on:** T3
**Wave:** 3

## Wave 4: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 4

- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, `bin/ci checks` and the changed system specs pass; the full `bin/ci` runs at the push, under a slot.
- Check every acceptance criterion against evidence and record it in `verification.md`.
