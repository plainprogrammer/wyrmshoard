# Implementation Plan: Build mode — whittle a deck on its page

**Goal:** A build page under each deck where every row can be cut, moved and stepped, with the count in view, one remembered cuts place and one Undo.
**Spec:** docs/specs/173-deck-build-mode/spec.md (approved, v1.1.0)
**Decisions:** no new ADR.
**Created:** 2026-12-27

## Global Constraints

- Work in `app/`. Test first: write the failing example, watch it fail, then code. One commit per task, `feat(173): …` / `test(173): …` / `docs(173): …`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call.
- One test run at a time in this worktree. Run targeted spec files, never `bin/ci` or `bin/ci rspec` (they need the coordinator's slot). Before a task's commit: its spec files, `spec/deck_core_spec.rb` when a listed file changed, `bin/rubocop` on changed Ruby.
- Core build-mode files name no format, zone key but `considering`, or collectible, **comments included** (`spec/deck_core_spec.rb`: the words casual, standard, pioneer, modern, legacy, vintage, pauper, commander, sideboard, mtg, magic, scryfall fail it, even as ordinary English). Each new core file gets its pattern and its term in the expected count.
- Every read and write goes through `Current.account` (another account's record is a 404). Every write form carries `kind` (added by `DrawnForHelper`). No build action reads or writes a lot in a `loan` location.
- Use only the design system's `c-*` classes and tokens; new CSS goes in `wyrms_hoard/additions.css`. Load the `wyrms-hoard-design-system` skill before a view or CSS change.
- Public methods and classes get a YARD summary (`.claude/rules/code-documentation.md`).
- These stop and wait for a person, so never run them: `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`; `bin/rails runner` against production; `bundle add`, `bundle update`; `bin/importmap pin|unpin`; `sqlite3`; `RAILS_ENV=production …`; `curl`/`wget` that sends data or sets a method; any `kamal` command; edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/`, `.claude/settings*.json`; anything that skips or moves git hooks or sets `core.hooksPath`. Never read `config/master.key`, `config/credentials/*.key`, `.kamal/secrets*`, `.env*`, `storage/`, `tmp/local_secret.txt`, `*.sqlite3`, `*.pem`, `*.key`, `deploy/`. `git grep` ends with `':!.kamal/secrets'`. Search `app/`, `lib/`, `spec/`, `script/` and `docs/` by name; never search recursively from `.` or over `config/` (read `config/routes.rb` by its path).
- Exact sentences: the spec's "The last-action sentences" table and Error Scenarios table.

## Review Focus

1. **Undo must take only what the action put there.** An unrelated add to the same place must survive it, and a short identity refuses the whole Undo. Pinned in T8: "gives back only the action's number".
2. **Borrowed copies are never written.** Pinned in T6: "leaves the borrowed lot and its loan as they were".
3. **A repeated or stale form does no harm.** Pinned in T6: "the same Cut sent twice acts once".
4. **The second press of a double tap never acts on the row that moved up.** Pinned in T9: "ignores a second press on the row that took its place".
5. **Copies and proxies move as stored**, without the finish or condition being judged again. Pinned in T3: "moves a lot whose finish is no longer offered".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2, FR-4
**Files:** Create `db/migrate/20261227173000_add_deck_build_sittings.rb` (and the regenerated `db/schema.rb`), `app/models/deck/build_sitting.rb`, `app/models/catalog/deck_build.rb`, `spec/models/catalog/deck_build_spec.rb`, `spec/models/deck/build_sitting_spec.rb`; modify `spec/deck_core_spec.rb` (two new patterns, count +2), `docs/export-format/README.md` (Coverage), `spec/export_format_document_spec.rb` (`deck_build_sittings` joins the fixed list of left-out tables), `script/upgrade/seeds/next.rb` (seed one build sitting with a cuts place and an action: `spec/script/upgrade/seeds_spec.rb` requires every table filled).
**Interfaces:**
- Consumes: nothing.
- Produces: the table; `Catalog::DeckBuild::Target(zone_key, count, bound)`, `Catalog::DeckBuild::Answer(counted, targets)`, `Catalog::DeckBuild.answer(deck_type, format_key, zone_counts)`; `Deck::BuildSitting.of/start!/choose!/finish!`, `#record!`, `#action`.

**Test cases:**
- `answers nil for an unregistered type` — Given no vocabulary, when `answer("none", "x", {})`, then nil.
- `keeps one sitting per account, member and deck` — Given a sitting, when `start!` again, then the same record; another member of the household or another deck gets its own.
- `goes with its deck` — Given a sitting, when the deck is removed, then no sitting.
- `keeps the sitting when its cuts place goes` — Given a cuts place, when the location is destroyed, then `cuts_location` is nil.
- `numbers each action` — Given a sitting, when `record!` twice, then `action_number` is 2 and `action` is the second hash.

**Depends on:** nothing
**Wave:** 0

```ruby
# db/migrate/20261227173000_add_deck_build_sittings.rb
class AddDeckBuildSittings < ActiveRecord::Migration[8.1]
  def change
    create_table :deck_build_sittings do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: true
      t.references :location, null: false, foreign_key: { on_delete: :cascade }   # the deck
      t.references :cuts_location, null: true, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.json :last_action
      t.integer :action_number, null: false, default: 0
      t.timestamps
    end
    add_index :deck_build_sittings, %i[account_id user_id location_id], unique: true, name: "index_deck_build_sittings_on_member_and_deck"
  end
end

# app/models/catalog/deck_build.rb  (the contract's comment is its one home: write it in full)
module Catalog::DeckBuild
  Target = Data.define(:zone_key, :count, :bound)   # bound: :exact, :min or :max; count nil shows the number alone
  Answer = Data.define(:counted, :targets)          # counted: the zone key the count is of

  # @return [Answer, nil] nil for an unregistered type or a vocabulary without `deck_build`
  def self.answer(deck_type, format_key, zone_counts)
    return unless Catalog.collecting.key?(deck_type)

    vocabulary = Catalog.collecting_for(deck_type)
    vocabulary.deck_build(format_key, zone_counts) if vocabulary.respond_to?(:deck_build)
  end
end

# app/models/deck/build_sitting.rb
class Deck::BuildSitting < ApplicationRecord
  self.table_name = "deck_build_sittings"
  include MemberWorkingState

  belongs_to :account
  belongs_to :deck_location, class_name: "Location", foreign_key: :location_id
  belongs_to :cuts_location, class_name: "Location", optional: true

  # Every public method below takes a YARD summary (the comment ratchet fails one without).
  def self.of(account:, user:, deck:) = find_by(account:, user:, location_id: deck.location_id)
  def self.start!(account:, user:, deck:) = transaction { of(account:, user:, deck:) || create!(account:, user:, location_id: deck.location_id) }
  def self.choose!(account:, user:, deck:, location:) = transaction { start!(account:, user:, deck:).tap { it.update!(cuts_location: location) } }
  def self.finish!(account:, user:, deck:) = of(account:, user:, deck:)&.destroy!

  def action = last_action
  def record!(action) = update!(last_action: action, action_number: action_number + 1)
end
```

```ruby
# spec/models/catalog/deck_build_spec.rb
require "rails_helper"

RSpec.describe Catalog::DeckBuild, type: :model do
  it "answers nil for an unregistered type" do
    expect(described_class.answer("none", "x", {})).to be_nil
  end
end

# spec/models/deck/build_sitting_spec.rb
require "rails_helper"

RSpec.describe Deck::BuildSitting, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:) }

  it "keeps one sitting per account, member and deck" do
    first = described_class.start!(account:, user:, deck:)
    expect(described_class.start!(account:, user:, deck:)).to eq(first)
  end

  it "gives another member and another deck their own" do
    first = described_class.start!(account:, user:, deck:)
    others = [ described_class.start!(account:, user: create(:user), deck:), described_class.start!(account:, user:, deck: create(:deck, account:, name: "Other")) ]
    expect(others).not_to include(first)
  end

  it "goes with its deck" do
    described_class.start!(account:, user:, deck:)
    expect { deck.remove! }.to change(described_class, :count).from(1).to(0)
  end

  it "keeps the sitting when its cuts place goes", :aggregate_failures do
    place = create(:location, account:)
    sitting = described_class.choose!(account:, user:, deck:, location: place)
    place.destroy!
    expect(sitting.reload.cuts_location).to be_nil
  end

  it "numbers each action", :aggregate_failures do
    sitting = described_class.start!(account:, user:, deck:)
    sitting.record!({ "kind" => "a" })
    sitting.record!({ "kind" => "b" })
    expect([ sitting.action_number, sitting.reload.action ]).to eq([ 2, { "kind" => "b" } ])
  end
end
```

Run `bin/rails db:migrate` then `git diff db/schema.rb` (only the new table). Confirm the specs fail before the classes exist and pass after. Add the export document's Coverage row (`deck_build_sittings`, "Left out", "Working state of one sitting in build mode.") and run `bin/rspec spec/export_format_document_spec.rb spec/script/upgrade/seeds_spec.rb spec/backup_guards_spec.rb`. Commit: `feat(173): add the build sitting and the build seam`.

## Wave 1: Sitting lifecycle, collectible answers, moving lots

### Task T1: The sitting ends with what it belongs to

**Files:** Modify `app/models/account.rb`, `app/models/user.rb`, `app/models/collection_import/working_state.rb`, `app/models/collection_import/apply.rb`, `app/models/collection_import/plan.rb`; test `spec/models/deck/build_sitting_lifecycle_spec.rb`.

**Interfaces:**
- Consumes: `Deck::BuildSitting` (T0).
- Produces: `Account#deck_build_sittings`; `CollectionImport::Plan#writes_proxies?`.

`Account has_many :deck_build_sittings, class_name: "Deck::BuildSitting", dependent: :delete_all`, declared before `lots` and `locations`. `User#discard_working_state`'s list gains `Deck::BuildSitting`. `WorkingState.clear!` destroys the account's build sittings; `Apply` also destroys them when the plan writes a proxy and no lot. Update the comments this makes stale: `apply.rb` ("A proxy-only change clears no working state") and `User#discard_working_state_in`.

**Test cases:**
- `ends when its member leaves the household` — Given a member's sitting on a household deck, when `discard_working_state_in(household)`, then it is gone and another member's stays.
- `ends when the member is deleted` and `when the account is deleted`.
- `ends on an import apply that writes a lot` — Given a sitting, when an apply writing a lot runs, then no sitting.
- `ends on an import apply that writes only a proxy`.
- `stays on an import apply that writes only a wish`.
- `ends when the deck moves to the other collection` — Given a sitting, when `Deck::Crossing` moves the deck, then no sitting.

**Implements:** FR-4 | **Satisfies:** FR-4
**Depends on:** T0
**Wave:** 1

### Task T2: What the collectible says

**Files:** Create `app/models/mtg/deck_build.rb`, `app/views/mtg/deck_shapes/_mini.html.erb`; modify `app/models/mtg/collecting.rb`, `app/models/catalog/deck_checks.rb`, `app/models/catalog/deck_shape.rb`; test `spec/models/mtg/deck_build_spec.rb`, `spec/models/catalog/copy_limits_spec.rb`, `spec/models/catalog/deck_shape_spec.rb` (extend).

**Interfaces:**
- Consumes: `Catalog::DeckBuild` (T0).
- Produces:
  - `MTG::DeckBuild.for(format_key, zone_counts) → Catalog::DeckBuild::Answer`; `MTG::Collecting.deck_build(format_key, zone_counts)`.
  - `Catalog::DeckChecks.copy_limits(deck_type, format_key, zones) → Catalog::DeckChecks::CopyLimits` with `#counts?(zone_key) → Boolean`, `#limit(entry) → Limit | nil` (lowest over the card's counted printings; the entry's own answer only when the card has no counted printing; nil with no copy rule), `#held(entry) → Integer` (copies of the card's identity in the counted zones). `copy_lines` is rewritten on it.
  - `Catalog::DeckShape::Answer` gains `mini` (partial name or nil) and `average` (String or nil), both defaulting to nil (`spec/models/catalog/deck_shape_spec.rb` builds an answer with four); its contract comment says what each is.

MTG targets: commander format: counted "main"; `Target("main", [100 - max(commanders, 1), 0].max, :exact)`, `Target("commander", commanders <= 1 ? 1 : nil, :exact)`. Constructed: `Target("main", 60, :min)`, `Target("sideboard", 15, :max)`. Else `targets: []`, counted "main". The mini partial draws `c-curve c-curve--mini` from `figures` as `previews/BuildModePhone.html` does (counts over columns, `figures.curve_label`, caption "solid owned, hatched not yet", with "outlined borrowed" when there are borrowed copies).

**Test cases:**
- `counts main against 99 with one commander` / `99 with none, commander line of 1` / `98 and no commander target with two` / `0 floor past 100 commanders`.
- `gives a minimum of 60 and a sideboard maximum of 15 for each constructed format` / `no target for casual or an unknown key`.
- `limits a card to four across main and sideboard, counting proxies` / `one for commander` / `never a basic land` / `restricted to 1 with its reason` / `no limit and no counted zone without rules` / `never counts considering`.
- the existing `deck_checks` specs stay green unchanged.
- `carries a mini partial and the average for the panel`.

**Implements:** FR-2 | **Satisfies:** AC-1.6–AC-1.10, AC-1.13, AC-3.8
**Depends on:** T0
**Wave:** 1

### Task T3: Moving lots as they are, and the next free copy

**Files:** Create `app/models/lot/transfer.rb`; modify `app/models/lot/free_copies.rb`, `spec/deck_core_spec.rb`; test `spec/models/lot/transfer_spec.rb`, `spec/models/lot/free_copies_spec.rb` (extend).

**Interfaces:**
- Consumes: `Lot.key_for`, `Lot::CapExceeded`.
- Produces:
  - `Lot::Transfer.new(account:, lot:, to:, count:).call! → Lot` — `lot` read in the caller's transaction; `to` a place or zone of the account or nil; merges into the twin, splits, or re-places the row; never validates finish or condition (builds the merged lot with `Loan.lot_gaining`, which already sets the key for callers that skip validation, lifted onto `Lot` if a `Loan` name reads wrong here); `raise Lot::CapExceeded` past 9,999; `ArgumentError` for a count outside 1..quantity, another account's lot or place, or the lot's own place.
  - `Lot::FreeCopies.by_printing(account:, entry_ids:) → Hash{Integer => Array<Lot>}` — each printing's free lots in take order, `location` preloaded, one statement plus the preload; the within-printing order is shared with `#lots`.

**Test cases:**
- `moves every copy to a place with no twin, keeping finish, condition and price`.
- `merges into the twin and removes the row` / `splits some copies off` / `moves to no location`.
- `moves a lot whose finish is no longer offered` — Given a lot with a finish removed from its printing, then it moves.
- `refuses past 9,999 and changes nothing`.
- `refuses another account's lot or place`.
- `orders a printing's free lots as Add to deck takes them` — same order as `#lots` for that printing; lots in a zone or a loan are left out.

Add `app/models/lot/transfer.rb` to `spec/deck_core_spec.rb` (count +1). T11 records the writer in the area doc.

**Implements:** FR-3 | **Satisfies:** AC-2.14
**Depends on:** T0
**Wave:** 1

## Wave 2: The read model

### Task T4: `Deck::Build`

**Files:** Create `app/models/deck/build.rb`; modify `spec/deck_core_spec.rb` (the `app/models/deck/*.rb` glob already covers it: count only); test `spec/models/deck/build_spec.rb`.

**Interfaces:**
- Consumes: `Deck::Page`, `Catalog::DeckBuild.answer`, `Catalog::DeckChecks.copy_limits`, `Lot::FreeCopies.by_printing`.
- Produces:
  ```
  Deck::Build.new(deck, account: deck.account)         # reads lazily
    #page → Deck::Page          #zones → page.zones
    #counted_zone → Deck::Page::Zone   # the answer's counted key, else the first zone
    #zone_on_screen(key) → Zone        # the zone of that key, else counted_zone
    #count → Count(name, total, target, bound, owned, borrowed, proxy)  # deck's own type only; target nil without one
      Count#to_go → Integer | nil (only :exact/:min and positive)   Count#over → Integer | nil (:exact/:max, positive)
    #others → [Other(name, total, target)]   # the non-counted targets whose zone the deck has; target nil = number alone
    #control(zone, row) → Control(targets, steps, fewer, more, reason, limit, free_place, free_count)
  ```
  `targets`: in `considering`, every other zone of the deck; else `[considering zone]` (empty if the deck has none). A row with `owned + proxy == 0`: `targets` empty, `steps` false, `movable?` false (Control#movable?). `steps`: the build answer exists, the row's collectible is the deck's, and (limit nil or limit.count > 1 or row.total > 1). `fewer`: steps. `more`: true when `reason` is nil. `reason`: `:limit` (zone counted by the copy rule and held ≥ limit), else `:no_copy`, else `:not_saveable` (the next lot's finish or condition no longer offered: finishes from one `finishes_by_entry(entry_ids)` call for the page, a printing absent from it offering none, and `conditions`; never `finishes_for(entry)`, which queries for a printing with no extension record), else nil. `free_place` (String name or nil for no location) and `free_count` (free copies of the printing in the next lot's place). The zone counts handed to `Catalog::DeckBuild.answer` count only the deck's own collectible (AC-1.15).

**Test cases:**
- `counts the counted zone against its target with its split` (owned, borrowed, proxy), and leaves another collectible's row out.
- `says to go under an exact or minimum target and over above an exact or maximum one`, nothing at the target or above a minimum.
- `falls back to the first zone with no target` without a build answer or when the counted zone is missing.
- `offers every other zone from considering and considering from elsewhere`.
- `offers nothing on a row of borrowed copies only`.
- `steps a several-copies card, not a one-copy card of one, but one holding two`.
- `disables more at the limit, never in considering` / `with no free copy of the printing` / `when the next copy can't be moved`.
- `names the next copy's place and its count`.
- `runs the same number of statements for 2 rows and 20` (`count_queries`, reading count, others and every control), with a printing that has no extension record among them.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.2, AC-1.11, AC-1.14, AC-1.15, AC-2.6–AC-2.8, AC-2.15, AC-3.1, AC-3.2, AC-3.7–AC-3.9, AC-3.12, AC-6.4
**Depends on:** T1, T2, T3
**Wave:** 2

## Wave 3: The page

### Task T5: The build page, its cuts place, Build and Done

**Files:** Create `app/controllers/decks/builds_controller.rb`, `app/controllers/decks/build/cuts_places_controller.rb`, `app/controllers/concerns/builds_deck.rb`, `app/helpers/deck_builds_helper.rb`, `app/views/decks/builds/show.html.erb`, `_summary.html.erb`, `_zone.html.erb`, `_row.html.erb`, `_bar.html.erb`, `app/views/decks/build/cuts_places/show.html.erb`, `spec/requests/deck_builds_spec.rb`; modify `config/routes.rb`, `app/views/decks/show.html.erb` (the Build link), `app/views/layouts/application.html.erb` (`c-shell--build` when `content_for?(:build)`), `app/views/layouts/_appbar.html.erb` (a `build:` local: `c-appbar--build`, title, sub, Done), `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/requests/borrowed_lot_closed_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/support/collection_pages.rb` (`pages` gains the build page and the cuts place page, which `drawn_for_forms_spec` crawls), `spec/deck_core_spec.rb` (patterns `app/controllers/decks/build/*.rb`, `app/controllers/concerns/builds_deck.rb`, `app/helpers/deck_builds_helper.rb`; count them with the views).

**Interfaces:**
- Consumes: `Deck::Build`, `Deck::BuildSitting`, `Catalog::DeckShape.answer`.
- Produces:
  - Routes: inside `resources :decks`, `resource :build, only: %i[show destroy], module: :decks`. **Outside** it (a scope inside a resources block yields the wrong prefix and names), as the zone proxy routes are declared: `scope "decks/:deck_id/build", module: "decks/build", as: :deck_build do resource :cuts_place, only: %i[show update] end`; T6–T8 add their routes inside this scope. Helpers: `deck_build_path(deck, zone:)`, `deck_build_cuts_place_path(deck)`.
  - `BuildsDeck` (includes `FindsDeck`): `set_deck`, `load_build(status)` → `@build`, `@sitting`, `@shape`; `render_build(alert: nil, status: :ok)`; `redirect_to_build(anchor: nil)` (303 to `deck_build_path(@deck, zone: params[:view].presence)`).
  - `DeckBuildsHelper`: `GUARD_MILLISECONDS = 500`, `build_sentence(text)` (inserts `in_household_collection` before the full stop), `cuts_place_words(location)`, `build_row_name(entry)` ("name, SET · n"), `build_reason(control)`, `build_free_line(control)`.
  - DOM ids: rows `build-row-<zone id>-<entry id>`; zone sections `build-zone-<zone id>`.

The page follows `BuildMode.md` and `BuildRow.md` markup (previews `BuildMode.html`, `BuildModePhone.html`). No view switch, find box, add field, pull list or "Still needed". `c-build--bare` without a shape. Done is `button_to` `method: :delete` (in the app bar and in `c-build__actions`), Change a link, Check deck a link with `turbo_prefetch: false`. Tabs are links with `data-turbo-action="replace"`. The page sets `turbo-cache-control: no-cache`. Forms wrapping a button take class `c-buildform` (`display: contents`, in a block of its own in additions.css before the reduced-motion block, which stays last) so the drawn flex rules hold. The template draws `<main>` and then the `c-buildbar`, so the layout's `yield` puts the bar between main and the footer. `params[:view]` is the zone on screen (on a card route `params[:zone]` is the card's zone); Change, Save and Cancel carry it. Partials also rendered by `decks/build/*` controllers are named in full (`decks/builds/row`). The row's action buttons are drawn here without forms wired to routes that don't exist yet: T6 and T7 add them; T5 draws rows with name, set, cost, tags, marker and free line only. The status bar (`c-buildbar` > `c-lastaction[role=status]`, empty when there is no action, and `c-buildbar__cuts`) is drawn here.

**Test cases:**
- `shows every zone with its rows and the empty sentence` (AC-1.2).
- `shows the counted zone by default and the zone the address names` (AC-1.3), with tab counts and `aria-current`.
- `shows the count, split, facts and the other target` for a commander deck and a constructed one (AC-1.6, AC-1.8, AC-1.9).
- `links Build from the deck page and the check page` (AC-1.1).
- `stores nothing on a read` — GET writes no row (`write_statements_to`).
- `saves a cuts place, names it, and offers places and none only` (AC-2.11, AC-2.13); a zone's or another account's id is a 404.
- `reads no location once the place is removed` (AC-2.12).
- `Done ends the sitting and opens the deck page` (AC-1.12).
- `is a 404 for another account's deck and asks a visitor to sign in` (AC-5.3, AC-5.6).
- `refuses a cuts place or Done drawn for the other collection` (AC-5.4); the household's places in the household collection (AC-5.5).
- `runs the same number of statements for 2 rows and 20` (AC-6.4).
- add `decks/builds#destroy` and `decks/build/cuts_places#update` to the borrowed-lot list ("writes no lot") and the two GET pages to the household wording sweep.

**Implements:** FR-1 | **Satisfies:** AC-1.1–AC-1.6, AC-1.8–AC-1.12, AC-2.11–AC-2.13, AC-5.3–AC-5.6, AC-6.4
**Depends on:** T4
**Wave:** 3

## Wave 4: Cut and move

### Task T6: Cut and move

**Files:** Create `app/models/deck/build/action.rb`, `cut.rb`, `move.rb`, `app/controllers/decks/build/cuts_controller.rb`, `moves_controller.rb`, `spec/requests/deck_build_actions_spec.rb`; modify `config/routes.rb`, `app/views/decks/builds/_row.html.erb`, `_bar.html.erb`, `builds_deck.rb` (set zone and entry), `spec/requests/borrowed_lot_closed_spec.rb`, `spec/models/lot_proxy_isolation_spec.rb` (its header names the new writer), `spec/deck_core_spec.rb` (pattern `app/models/deck/build/*.rb`; count the new files).

**Interfaces:**
- Consumes: `Lot::Transfer`, `Deck::BuildSitting#record!`.
- Produces:
  ```
  Deck::Build::Action.new(account:, user:, deck:, zone:, entry:, shown:)   # shown: owned, borrowed, proxy, cuts (Strings)
    #call! → Deck::BuildSitting      # one transaction; raises Deck::Build::Action::Refused(sentence)
    CHANGED, CUTS_CHANGED            # the spec's sentences
    # subclasses implement #perform(row, sitting) → {"kind", "entry_id", "name", "sentence", "lots": [...], "proxies": [...]}
    #   entry_id and name say which printing: a lot is unique by printing and lot_key, a proxy line by zone, printing and finish
    # lots entry: finish, condition, price_paid_cents, from (location id|nil), to, count
    # proxies entry: finish, from (zone id|nil), to (zone id|nil), count
  Deck::Build::Cut < Action      Deck::Build::Move < Action (extra to: zone Location)
  ```
  Routes: `scope "zones/:zone/cards/:entry_id", as: :card do resource :cut, only: :create; resource :move, only: :create end`, giving `deck_build_card_cut_path(deck, zone_key, entry_id)` and `deck_build_card_move_path`.

The row is read inside the transaction: owned = `account.lots.where(location_id: zone.id, catalog_entry_id:)`, borrowed = `Loan.deck_lots(owner: account.id, zones: [zone.id])` for the entry's borrowed quantities, proxies = `Deck::Proxy.where(account_id:, location_id: zone.id, catalog_entry_id:)`. Compare owned, borrowed, proxy to `shown` (a row with nothing left is CHANGED, not 404). Cut checks `shown[:cuts]` against the sitting's `cuts_location_id.to_s` (no sitting = ""). A move's `to` must be one of `control.targets` (a zone of this deck; unknown key 404, a disallowed pair 404). Proxies move by `update!(location_id:)` or merge into the target's line of that printing and finish (cap 9,999 → Refused with `Deck::Proxy::FULL_MESSAGE`); lots by `Lot::Transfer` (`Lot::CapExceeded` → `Lot::FULL_MESSAGE`). Success: `redirect_to_build(anchor:)` (the row's id if it survives, else the zone's). Refusal: 422 `render_build(alert:)`.

Every row, stepper, Undo and cuts form carries `data-turbo-action="replace"`: Turbo morphs and keeps the scroll only for a replace of the same path, and a redirect to `?zone=` from a page opened without it is otherwise an advance (full render, lost focus and guard). Row buttons per `BuildRow.md`: a `button_to` each with hidden `shown[owned]`, `shown[borrowed]`, `shown[proxy]`, `view` (and `cuts` on Cut), ids `<row id>-cut`, `<row id>-move-<zone key>`, `data-build-button="cut"|"move-<key>"`; the move button text `<span class="c-buildrow__long">Move to</span><span class="c-buildrow__short">To</span> Main<span class="c-sr">: …</span>` with no space between the spans. A borrowed-only row has the sentence "Borrowed copies leave by a return." in `c-buildrow__free` and no buttons.

**Test cases:**
- `cuts owned copies to the cuts place, merged, with finish, condition and price` + the sentence (AC-2.1, AC-2.2).
- `removes a proxy row and writes no lot` (AC-2.3); `both` (AC-2.4).
- `leaves the borrowed lot and its loan as they were`, and says they stay (AC-2.5, AC-5.7).
- `moves a whole row, merging lots and proxy lines` (AC-2.9); `considering to each other zone` (AC-2.7); 404 for a move the page doesn't offer.
- `moves a copy whose finish is no longer offered` (AC-2.14).
- `changes nothing past 9,999` for a lot and for a proxy line (AC-2.10).
- `the same Cut sent twice acts once` → 422 CHANGED (AC-5.1).
- `refuses a cut after the cuts place changed, but still moves` (AC-5.2).
- `404s another account's deck, an unknown zone key or printing id; 422 for a known printing not in the zone` (AC-5.3).
- `refuses a form drawn for the other collection`; household sentences end "in the household collection." (AC-5.4, AC-5.5).
- `runs the same number of statements on a small and a large deck` (AC-6.5).
- add `decks/build/cuts#create` and `moves#create` to the borrowed-lot list with an example: a zone whose only copies are borrowed answers 422 and the loan stands.

**Implements:** FR-3 | **Satisfies:** AC-2.1–AC-2.10, AC-2.14, AC-4.1, AC-5.1–AC-5.5, AC-5.7, AC-5.8, AC-6.5
**Depends on:** T5
**Wave:** 4

## Wave 5: The stepper

### Task T7: One more and one fewer

**Files:** Create `app/models/deck/build/more.rb`, `fewer.rb`, `app/controllers/decks/build/copies_controller.rb`; modify `app/models/deck/addition.rb`, `config/routes.rb`, `_row.html.erb`, `spec/requests/deck_build_actions_spec.rb`, `borrowed_lot_closed_spec.rb`, `spec/deck_core_spec.rb` (count).

**Interfaces:**
- Consumes: `Deck::Build::Action`, `Deck::Build#control`, `Lot::FreeCopies.by_printing`, `Lot::Transfer`.
- Produces: `Deck::Build::More < Action`, `Deck::Build::Fewer < Action`; `resource :copy, only: %i[create destroy]` → `deck_build_card_copy_path`.

`More` asks a freshly built `Deck::Build` (inside the transaction) for the row's control and refuses with its reason's sentence (`:limit`, `:no_copy`, `:not_saveable`: Add to deck's own sentence, "Nothing changed. <name> (SET · number) can't be moved until it is edited.", taken from `Deck::Addition`'s private `refuse` into a class method both call), else transfers one copy of the next lot into the zone. `Fewer` takes a proxy first (the line with the higher id), else one copy of the row's lot with the higher id to the cuts place (checks `shown[:cuts]`). A request for a row that doesn't step is a 404. The stepper is drawn per `BuildRow.md` (`c-stepper` group, `−`/`+` glyphs `aria-hidden`, c-sr "One fewer: …"/"One more: …"), "+" `disabled` with `aria-describedby` the row's reason line, and still inside its form (`drawn_for_forms_spec` fails a write route no crawled form posts to).

**Test cases:**
- `adds one copy of the printing from the next free place and names it` (AC-3.6), also from no location.
- `never takes another printing's copy, a copy in a deck or the household's` (AC-3.7, FR-3).
- `draws + disabled with the reason: at the limit, no free copy, not movable` (AC-3.8, AC-3.9, AC-3.12).
- `refuses a + the page would not offer` 422 with the reason (AC-3.10, AC-3.11).
- `takes a proxy first, then an owned copy to the cuts place` (AC-3.3); `the last one removes the row` (AC-3.4).
- `a + sent twice adds once` (AC-5.1); a − after the cuts place changed is refused (AC-5.2).
- add `copies#create` ("takes free lots only") and `copies#destroy` to the borrowed-lot list.

**Implements:** FR-3 | **Satisfies:** AC-3.1–AC-3.12, AC-5.1, AC-5.2
**Depends on:** T6
**Wave:** 5

## Wave 6: Undo

### Task T8: Undo

**Files:** Create `app/models/deck/build/undo.rb`, `app/controllers/decks/build/undos_controller.rb`, `spec/requests/deck_build_undo_spec.rb`; modify `config/routes.rb`, `_bar.html.erb`, `borrowed_lot_closed_spec.rb`, `spec/support/collection_pages.rb` (`pages_after_a_write` does a build action on the deck's proxy row and yields the build page, before the bulk removal, so the Undo form is drawn and crawled), `spec/deck_core_spec.rb` (count).

**Interfaces:**
- Consumes: `Deck::BuildSitting#action`, `#action_number`, `Lot::Transfer`.
- Produces: `Deck::Build::Undo.new(account:, user:, deck:, number:).call! → Deck::BuildSitting`, `NOTHING = "There's nothing to undo."`, `CHANGED = "That can't be undone: those copies have changed since. Nothing was changed."`; `resource :undo, only: :create` → `deck_build_undo_path`.

In one transaction: refuse `NOTHING` unless the sitting's action has `lots`/`proxies` to reverse and `number` is its `action_number`. The record's `entry_id` and `name` say which printing. Check first, then write: every lot entry needs `account.lots` of that identity at `to` (lot_key with `to`) holding ≥ count; every proxy entry with `to` needs that line ≥ count; a zone named by the record must still be a zone of this deck (else CHANGED). Lots go back by `Lot::Transfer` to `from` (a `from` place that is gone → nil); proxies are lowered at `to` (destroyed at zero) and added at `from`, merging, without re-judging finish or entry (`save!(validate: false)` for a new line; cap checked). Then `record!({"kind" => "undone", "sentence" => "Undone: <name> is back as it was."})`, which has nothing to reverse. The bar shows "Undo" only for an action with something to reverse, with hidden `action` = the number.

**Test cases:**
- `puts a cut row back: copies, proxies, finish, condition, price` (AC-4.2); same for a move, a + and a −.
- `gives back only the action's number` — Given another copy added to the cuts place and to the zone since, then only the action's count returns (AC-4.4, Review Focus 1).
- `changes nothing when a moved identity is short, or a proxy line` (AC-4.3).
- `changes nothing past 9,999` (AC-4.5).
- `sends a copy to no location when its place is gone` (AC-4.6).
- `a second Undo and an older page's Undo change nothing` 422 NOTHING (AC-4.7).
- `can't undo into a removed zone; a removed deck is 404` (AC-4.8).
- `offers only the latest action, and none after undoing` (AC-4.1).
- add `decks/build/undos#create` to the borrowed-lot list.

**Implements:** FR-3 | **Satisfies:** AC-4.1–AC-4.8
**Depends on:** T7
**Wave:** 6

## Wave 7: In the browser

### Task T9: Focus, the double-tap guard and scripting off

**Files:** Create `app/javascript/controllers/build_rows_controller.js`, `spec/system/deck_build_spec.rb`; modify `app/views/decks/builds/show.html.erb` (`data-controller="build-rows"` and `data-build-rows-guard-value="<%= DeckBuildsHelper::GUARD_MILLISECONDS %>"` on `<main>`), `_zone.html.erb` (the empty sentence `tabindex="-1"`), `spec/deck_core_spec.rb` (pattern for the controller).

**Interfaces:**
- Consumes: the page's `data-build-button`, row ids, zone section ids, the Undo button's `data-build-button="undo"`.
- Produces: Stimulus `build-rows` with value `guard` (ms).

On `turbo:submit-start` from a row or Undo form: remember the button's `data-build-button`, its row id and the ids of that zone's rows in order. On the following `turbo:render`: focus the same button of the same row if present and enabled; else the same button of the first following remembered row that has it enabled, else the nearest preceding; else the zone's empty sentence; else Undo; start the guard (`performance.now() + guardValue`) with the acted row id. The bar is outside `<main>` and `turbo:render` is dispatched on the document, so the controller listens on `document` (click in the capture phase) and removes every listener in `disconnect()`. The click listener: if `event.detail > 0` (pointer or touch), the guard runs, the target is a row action button or Undo, and it isn't in the acted row, `preventDefault()` and `stopPropagation()`. Keyboard clicks (`detail == 0`) always pass the guard. A capturing `keydown` listener `preventDefault()`s a key press with `event.repeat` on a row action button or Undo, so a held Enter or Space acts once (focus moves to the next row's button after an action, D11). After a 422 render, scroll `#status` into view. Disconnect removes every listener. The guard's length: long enough to cover a double tap (typically under 300ms), short enough that a deliberate next press isn't lost; write that where the constant is.

Specs run in Firefox with no `sleep`; set the guard with `stub_const("DeckBuildsHelper::GUARD_MILLISECONDS", …)`.

**Test cases:**
- `updates in place, keeps the scroll position, and announces the action` (AC-6.2): a marker property set on `window` survives, `scrollY` unchanged.
- `keeps focus on the pressed button, or moves to the next row's` (AC-6.2), previous when last, the empty sentence when none.
- `ignores a second press on the row that took its place` — guard 60000: Cut row 1, then a pointer click on the next row's Cut sends nothing; a keyboard Enter on it acts (AC-2.16).
- `lets the stepper be pressed again on the same row` — guard 60000 (AC-2.16).
- `lets every press act after the moment` — guard 0.
- `acts once for a held Enter, and at once for separate presses` — Given focus on row 1's Cut, when a `keydown` with `repeat: true` arrives (dispatched on the focused button; assert `defaultPrevented` and that nothing was sent), then nothing is cut; two separate Enter presses cut two rows (AC-2.17).
- `does not walk tabs on Back` (AC-1.4).
- `works with scripting off` — `driven_by :rack_test`: Build, Cut, Change and save, move, +, −, Undo, a tab, Done (AC-6.1).

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-2.16, AC-2.17, AC-6.1, AC-6.2
**Depends on:** T8
**Wave:** 7

## Wave 8: Layout evidence and documents

### Task T10: Widths, themes, targets and focus

**Files:** Create `spec/system/deck_build_layout_spec.rb`; modify `app/assets/stylesheets/wyrms_hoard/additions.css` as the specs show.

**Interfaces:**
- Consumes: the finished page; `DesignSystemProbe` (frames, themes, boxes) as the design-system specs use it.
- Produces: nothing later tasks call.

**Test cases:**
- `overflows nowhere at 360px and at a wide width, in both themes` with a 60-character deck name, place name and card name, a row with every button, and the foot bar's line (AC-6.3).
- `keeps every button at least 44px high and wide at 360px and fully worded` (move buttons to "Sideboard" and "Commander").
- `never leaves a focused control under the count block or the foot bar`.
- `shows columns with the panel from 992px and no tabs` (AC-1.5), and `c-build--bare` without a shape.
- `keeps the deck page's and the check page's four head actions inside 360px` (AC-1.1).

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.5, AC-6.3
**Depends on:** T9
**Wave:** 8

### Task T11: Documents

**Files:** Modify `docs/design-system/README.md` ("Build mode"), `docs/design-system/components/BuildMode.md`, `BuildRow.md`, `DeckPage.md` (the Build link), `DeckShape.md` (its "drawn, not built" line), `docs/architecture/collection-and-lots.md`, `docs/architecture/data-portability.md` (what an apply ends), `docs/specs/README.md` (row and both-direction notes).

**Interfaces:**
- Consumes: the shipped behaviour of T1–T10.
- Produces: nothing.

**Test cases:**
- `no document says build mode is drawn and not built` — read the files; verified by reading (no prose specs).
- `bin/ci checks` passes (design-system files spec included).

The area doc gains a "Build mode" section with its sources (spec 173 criteria), the new writers of proxies, the sitting per member, collection and deck, `Lot::Transfer` as another `lot_key` builder, and the Named constants row for the guard. `BuildMode.md`/`BuildRow.md` take what differs from the drawing: Done in a form, Change as a link, `c-buildform`, a stepper on a one-copy format's basic land, the borrowed-only sentence, the refusal in the page's alert region.

**Implements:** All FRs | **Satisfies:** documentation rules
**Depends on:** T10
**Wave:** 8
