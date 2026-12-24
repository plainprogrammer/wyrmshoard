# Implementation Plan: Keep a Wish List

**Goal:** A collector keeps a list of wanted cards: add, merge, edit, remove, read it, and see it on the card page.
**Spec:** docs/specs/110-keep-a-wish-list/spec.md
**Created:** 2026-12-24

## Pending rulings

Spec 110 was approved with four Open Questions pending the maintainer; this plan builds their recommendations. **No task runs, and nothing is pushed, before the maintainer has ruled.** Each answer is isolated:

| Question | Built here as | Isolated in | If ruled otherwise |
|---|---|---|---|
| Q1, the export | Split: `wishes` "Left out", releases held until #490, the exception recorded in the decision log | T1, "Part Q1" (with its decision-log entry and the spec 017 supersession) | (b) replaces the part with new tasks for format version 5, its ADR, preview and apply; (c) changes no task |
| Q2, wishlists in 1.0 | Recorded as ruling 48 | T9 | T9 is dropped |
| Q3, the printings page | A "More actions" menu, any printing only | T6 | T6 is rewritten or dropped, and with it its guard entry in T7, its words in T8 (`AddToWishlist.md`, `catalog-core.md`); `Catalog::Identity#wishable?` (T1) and the nil-entry case of `set_target` (T5) then have no caller and go |
| Q4, "You own" | Exact match | T3, "Part Q4" (`Wish::OwnedCounts`) | Only that class, its examples and T8's sentence on decision 6 (`WishRow.md`, the area doc) change |

## Global Constraints

- Every command runs from `app/`. Implementers share one test database: never run two test runs at once, and never `bin/rspec` beside `bin/ci`.
- Test-first. Per task: `bin/rspec <the task's files>` with 0 failures. At the end of a batch: `bin/ci fast` and `bin/ci checks`, both green. A full `bin/ci`, `bin/ci rspec` or all of `spec/system/` needs a slot from the coordinator.
- One commit per task, `<type>(wishlist): <message>` (`docs/git-convention.md`), ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call. Never `--no-verify`.
- A released migration is never edited; this one only adds a table.
- Core files name no collectible, source, format or zone key, comments included (spec FR-1, FR-4).
- Every query on wishes goes through `Current.account` (or an account passed in); another account's wish is 404.
- UI: use the `wyrms-hoard-design-system` skill; `c-*` classes and tokens only; no hard-coded colour, spacing or font; works without JavaScript; never crop, fade or overlay a card image.
- Public classes and methods under `app/models/`, `app/helpers/`, concerns, `lib/` and `spec/support/` have a summary comment (`.claude/rules/code-documentation.md`).
- Copy, verbatim: "That printing doesn't come in <Finish>."; "No printing of this card comes in <Finish>."; "Choose one of the listed finishes."; "Enter a number from 1 to 9,999."; "Price must be a non-negative amount with at most two decimal places."; "Price can be at most 99,999,999.99."; "Note must be at most 200 characters."; "A wish can hold at most 9,999. You already want N."; "Added <card name> to your wishlist."; "You now want N."; "Saved your wish for <card name>."; "Removed <card name> from your wishlist."

## Review Focus

1. **A refresh moves a wished printing.** A second wish for one printing, then an error page. Pinned in T1: "merges into a printing wish whose card has moved".
2. **Tenancy on every wish route.** Pinned in T4: "answers 404 for another account's wish on every route".
3. **The edit form's `printing=` address.** A crafted key must not attach a wish to another card. Pinned in T4: "answers 404 for a printing of another card".
4. **Queries grow with rows.** Pinned in T4: "renders in the same number of queries with one and ten of each kind" (and in T3 for the model).
5. **The card page's line overlaps the type line** (its negative margin inside a flex face section). Pinned in T7: "shows the card page line between the type line and the rules text without overlap".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2
**Files:** `app/models/wish.rb`, `spec/factories/wishes.rb`, `spec/models/wish_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces:
  - `Wish.add!(account:, identity:, entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil) -> Wish` (`previously_new_record?` false when it merged; raises `ActiveRecord::RecordInvalid`)
  - `Wish.wanted_quantity(account, identity) -> Integer` (0 for a nil account)
  - `Wish#revise!(entry:, finish:, quantity:, max_price_cents:, note:) -> Wish` (the survivor: not `self` when it merged; raises `ActiveRecord::RecordInvalid` with errors on `self`)
  - `Wish#identity`, `Wish#entry` (nil for any printing), `Wish::MAX_QUANTITY`, `Wish::MAX_PRICE_CENTS`, `Wish::NOTE_LIMIT`

**Test cases:**
- `merges a wish for the same card and finish` — Given an any-printing wish of 2 with a price and note, when the same is added with both blank, then one wish of 3 keeps them.
- `keeps a printing wish and an any-printing wish of one card apart` — Given an any-printing wish, when a printing of the card is added, then two wishes.
- `refuses a sum over 9,999` — Given 9,000, when 1,000 is added, then `RecordInvalid` with "A wish can hold at most 9,999. You already want 9,000." and 9,000 stays.
- `merges into a printing wish whose card has moved` — Given a wish on printing E (Foil, 1) and an any-printing Foil wish on card B, when E's card becomes B and E in Foil is added with 2, then E's wish holds 3 and names B, and the other holds its 1.
- `merges an edit into the matching wish` — Given "any" (1) and printing A (2), when A's wish is revised to any printing, then the "any" wish survives with 3 and A's is gone.
- `clears a blanked price and note when nothing merges` — Given a wish with both, when revised with nil for both, then both are nil.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/wish.rb
# One card a collector wants, with how many more they want (spec 110; spec 094 decision 7). A wish names a card
# (`identity`) and may name one of its printings (`entry`) and a finish. It is not a lot: nothing counts it as owned.
#
# @see file:collection-and-lots.md
class Wish < ApplicationRecord
  MAX_QUANTITY = 9_999
  MAX_PRICE_CENTS = 9_999_999_999 # 99,999,999.99 in the account's currency
  NOTE_LIMIT = 200

  belongs_to :account
  belongs_to :identity, class_name: "Catalog::Identity", foreign_key: :catalog_identity_id
  belongs_to :entry, class_name: "Catalog::Entry", foreign_key: :catalog_entry_id, optional: true

  # Adds a wish, or adds its quantity to the wish that matches it (spec 110 decision 1).
  #
  # @return [Wish] `previously_new_record?` is false when it merged
  # @raise [ActiveRecord::RecordInvalid] a broken rule, or a sum over 9,999
  def self.add!(account:, identity:, entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil) = raise(NotImplementedError)

  # How many more of a card an account wants, over all its wishes for it.
  #
  # @return [Integer] 0 with no account
  def self.wanted_quantity(account, identity) = raise(NotImplementedError)

  # Saves an edit, merging into the wish it now matches (spec 110 decision 2).
  #
  # @return [Wish] the survivor, not this wish when it merged
  # @raise [ActiveRecord::RecordInvalid] with the errors on this wish
  def revise!(entry:, finish:, quantity:, max_price_cents:, note:) = raise(NotImplementedError)
end
```

```ruby
# spec/factories/wishes.rb
FactoryBot.define do
  factory :wish do
    account { association(:user).account }
    entry { nil }
    identity { entry&.identity || association(:catalog_identity) }
    quantity { 1 }
  end
end
```

```ruby
# spec/models/wish_spec.rb
require "rails_helper"

RSpec.describe Wish, type: :model do
  let(:account) { create(:user).account }
  let(:printing) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:identity) { printing.identity }

  describe ".add!" do
    it "merges a wish for the same card and finish", :aggregate_failures do
      first = described_class.add!(account:, identity:, quantity: 2, max_price_cents: 400, note: "cube")
      merged = described_class.add!(account:, identity:, quantity: 1)

      expect(merged.id).to eq(first.id)
      expect([ merged.quantity, merged.max_price_cents, merged.note, merged.previously_new_record? ]).to eq([ 3, 400, "cube", false ])
    end

    it "keeps a printing wish and an any-printing wish of one card apart" do
      described_class.add!(account:, identity:)
      described_class.add!(account:, identity:, entry: printing)

      expect(account.wishes.count).to eq(2)
    end

    it "refuses a sum over 9,999", :aggregate_failures do
      wish = described_class.add!(account:, identity:, quantity: 9_000)

      expect { described_class.add!(account:, identity:, quantity: 1_000) }
        .to raise_error(ActiveRecord::RecordInvalid, /A wish can hold at most 9,999\. You already want 9,000\./)
      expect(wish.reload.quantity).to eq(9_000)
    end

    it "merges into a printing wish whose card has moved", :aggregate_failures do
      moved = described_class.add!(account:, identity:, entry: printing, finish: "foil")
      other_card = create(:catalog_identity, name: "Shock")
      any = described_class.add!(account:, identity: other_card, finish: "foil")
      printing.update!(identity: other_card)

      described_class.add!(account:, identity: other_card, entry: printing, finish: "foil", quantity: 2)

      expect(moved.reload.quantity).to eq(3)
      expect(moved.identity).to eq(other_card)
      expect(any.reload.quantity).to eq(1)
    end
  end

  describe "#revise!" do
    it "merges an edit into the matching wish", :aggregate_failures do
      any = described_class.add!(account:, identity:)
      named = described_class.add!(account:, identity:, entry: printing, quantity: 2)

      survivor = named.revise!(entry: nil, finish: nil, quantity: 2, max_price_cents: nil, note: nil)

      expect([ survivor.id, survivor.quantity ]).to eq([ any.id, 3 ])
      expect(described_class.exists?(named.id)).to be(false)
    end

    it "clears a blanked price and note when nothing merges" do
      wish = described_class.add!(account:, identity:, max_price_cents: 400, note: "cube")

      wish.revise!(entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil)

      expect([ wish.reload.max_price_cents, wish.note ]).to eq([ nil, nil ])
    end
  end
end
```

Run `bin/rspec spec/models/wish_spec.rb` and confirm the tests FAIL (`NotImplementedError` from the stubs). Commit: `test(wishlist): add contract tests for wishes`.

## Wave 1: The table and model

### Task T1: Wishes table, merge and edit rules

**Files:**
- Create: `db/migrate/20261224110001_create_wishes.rb`
- Modify: `db/schema.rb` (by `bin/rails db:migrate`), `app/models/wish.rb`, `app/models/account.rb`, `app/models/catalog/entry.rb`, `app/models/catalog/identity.rb`, `script/upgrade/seeds/next.rb` (a printing wish and an any-printing wish for Ada), `spec/models/wish_spec.rb`, `spec/models/account_spec.rb`, `spec/models/catalog/entry_spec.rb`, `spec/models/catalog/identity_spec.rb` (create), `docs/releasing.md` (an upgrade note "Wish list (spec 110)": one migration, one new table, as the other additive tables have)
- Part Q1 (pending; nothing else in the task depends on its wording): `docs/export-format/README.md` (Coverage: `wishes`, "Left out", #490 adds it as format version 5), `docs/releasing.md` (the hold line: no release until #490 has merged), `spec/export_format_document_spec.rb` (left-out list), `docs/architecture/data-portability.md`, `../docs/roadmap.md` (a decision-log entry of its own for the dated exception to "Export covers it", the next free number; 48 stays for Q2 when Q2 is ruled yes), `docs/specs/README.md` (spec 017 AC-3.5 superseded, both directions)

**Interfaces:**
- Consumes: T0's signatures.
- Produces:
  - `Account has_many :wishes, dependent: :delete_all`
  - `Catalog::Entry#wishable? -> Boolean` (the rule of `deck_addable?`, decision 4)
  - `Catalog::Identity#wishable? -> Boolean` (type registered in `Catalog.collecting` and `Catalog.sources`, and `entries.searchable` exists)

Rules: the table and the two partial unique indexes exactly as the spec's Data Model, with named check constraints for quantity, price and note length (`deck_proxies`' migration is the pattern; `if_not_exists`; `account_id` cascades). `before_validation` gives a printing wish its entry's present card. `add!` matches on (account, entry, finish) for a printing wish and (account, card, finish, no entry) otherwise, inside one transaction, and retries once on `ActiveRecord::RecordNotUnique` (as `Lot.add!`). A merge replaces price and note only when given. `revise!` to no entry first takes the old entry's present card (as `Lot#revise!` for the merge shape and error copying). The model holds no finish rule: the form does (T2).

**Test cases:**
- T0's six pass.
- `retries once when another request wrote the wish first` — Given the first lookup misses a row that exists, when added, then one wish with both quantities and no error (follow `spec/models/deck/proxy_spec.rb:69-80`).
- `takes the printing's card whatever was passed` — Given a printing of card B added with `identity:` A, then the wish names B.
- `stores a blank note and finish as nil` — Given `note: ""`, `finish: ""`, then nil.
- `refuses a quantity outside 1..9999, a price outside 0..9999999999 and a note over 200` — model errors, nothing written.
- `the database refuses a duplicate and an out-of-range row` — Given `insert_all!` of a second matching row (each index) and of quantity 0, then `ActiveRecord::RecordNotUnique` / `StatementInvalid` (`insert_all` skips a duplicate silently).
- `refuses an edit merge over 9,999 and keeps both` — errors on the edited wish.
- `wanted_quantity sums a card's wishes of one account` — two wishes 1 and 2 → 3; another account's ignored; nil account 0.
- `deleting an account deletes its wishes and no other's` (AC-6.1).
- `Catalog::Entry#wishable?` — retired and non-card printings false; `Catalog::Identity#wishable?` false with no searchable entry.
- The coverage guard (Part Q1), the upgrade seed spec (`spec/script/upgrade/seeds_spec.rb`) and `ruby script/upgrade/guard.rb` pass; `bin/rails db:migrate:redo` leaves `db/schema.rb` unchanged.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.2, AC-2.4, AC-2.5, AC-2.10, AC-2.11, AC-6.1, AC-6.4, AC-6.5
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The form and the list

### Task T2: The form and the card's finishes

**Files:**
- Create: `app/models/wish/form.rb`, `spec/models/wish/form_spec.rb`
- Modify: `app/models/mtg/collecting.rb`, `app/models/catalog.rb` (the contract comment on `collecting`), `spec/support/other_collecting.rb` (gains `finishes_across` and `finish_order`), `spec/models/mtg/collecting_spec.rb` (create if absent)

**Interfaces:**
- Consumes: `Wish`, `Wish::MAX_QUANTITY`, `Wish::MAX_PRICE_CENTS`, `Wish::NOTE_LIMIT`.
- Produces:
  - vocabulary `.finishes_across(identity) -> Array<String>`: the finishes of the card's searchable printings, unique, in the collectible's order, empty when none; one statement that plucks only the finishes
  - `Wish::Form.new(identity:, named_entry: nil, wish: nil, printing: nil, finish: nil, quantity: nil, price: nil, note: nil)`; a nil field means "not sent" and takes the wish's stored value, or without a wish "any", "", "1", "", ""
  - `Wish::Form#identity`, `#named_entry`, `#wish`, `#printing -> "this"|"any"` (chosen), `#finish`, `#quantity`, `#price` (a stored value reads "4.00"; the one home of that formatting), `#note`
  - `Wish::Form#finish_choices -> Array<[String key, String label]>` (without "Any finish")
  - `Wish::Form#valid?`, `#errors` (attributes `:finish`, `:quantity`, `:price`, `:note`)
  - `Wish::Form#wish_attributes -> { entry:, finish:, quantity:, max_price_cents:, note: }`
  - `Wish::Form#absorb(wish) -> self` (copies the record's errors; `max_price_cents` → `:price`)

Rules: "this" means `named_entry`; with no `named_entry` it reads as any. A field the edit did not send keeps the stored entry, not `named_entry`. Finish rules (decisions 7, 8): blank is fine; the stored entry and finish unchanged are kept; a key outside `vocabulary.finish_order` → "Choose one of the listed finishes."; with an entry, `vocabulary.finishes_for(entry)`; else `finishes_across(identity)`. Choices: `finishes_across(identity)` plus the wish's own finish. Price accepts `Lot::Form::PRICE` (stripped), converted with `BigDecimal`, over `MAX_PRICE_CENTS` → the maximum sentence. Quantity parsed as `Lot::Form` does.

**Test cases:**
- `refuses a finish the named printing lacks` (AC-1.3) — nonfoil-only printing, "this" + foil → "That printing doesn't come in Foil."
- `refuses a finish no printing has` (AC-2.9) — "any" + etched → "No printing of this card comes in Etched."
- `refuses an unknown finish key` → "Choose one of the listed finishes."
- `refuses bad quantities` — "0", "10000", "1.5", "" → the sentence.
- `refuses bad prices` — "-1", "1.234", "abc" → the two-decimals sentence; "100000000" → the maximum sentence; "99999999.99" → 9999999999 cents.
- `refuses a 201-character note`; accepts 200.
- `keeps a stored printing and finish that no longer fit` (AC-6.3) — retired printing whose finishes changed, only quantity sent → valid, same entry and finish.
- `checks the finish when the printing changes` — stored entry A foil, "any" sent where no searchable printing is foil → refused.
- `lists the finishes across searchable printings in order, with the wish's own` — a retired printing's finish is left out unless it is the wish's.
- `finishes_across` is empty for a card with no searchable printing and runs one query for 30 printings.

**Implements:** FR-2 | **Satisfies:** AC-1.3, AC-2.3, AC-2.9, AC-6.3
**Depends on:** Wave 1
**Wave:** 2

### Task T3: The list, shown printings and owned counts

**Files:**
- Create: `app/models/wish/list.rb`, `app/models/wish/shown_printings.rb`, `spec/models/wish/list_spec.rb`, `spec/models/wish/shown_printings_spec.rb`
- Part Q4 (pending; the only home of the counting rule): `app/models/wish/owned_counts.rb`, `spec/models/wish/owned_counts_spec.rb`

**Interfaces:**
- Consumes: `Wish`, `Account#wishes`, `Catalog::Pagination.for`, `CollectionFilter.normalize`.
- Produces:
  - `Wish::ShownPrintings.for(identity_ids) -> Hash{Integer => Catalog::Entry}` with `set` loaded, at most two statements, no key for a card with no printing
  - `Wish::OwnedCounts.for(account, wishes) -> Hash{Integer wish_id => Integer}`, one statement, 0 for none
  - `Wish::List::PER_PAGE = 120`; `Wish::List.new(account:, query: nil, sort: nil, page: nil)`
  - `#query -> String`, `#sort -> "name"|"newest"`, `#total_count`, `#matching_count`, `#filtered? -> Boolean`, `#pagination -> Catalog::Pagination`, `#rows -> Array<Row>`
  - `Wish::List::Row = Data.define(:wish, :printing, :name, :owned)`; `printing` is the shown `Catalog::Entry` (the wish's own, or decision 5's) with `set` loaded, or nil

Rules: decisions 5, 6 and 11 exactly. The shown printing of many cards is picked in SQL (a `ROW_NUMBER()` window partitioned by card: searchable English first, then searchable, then any; then `Catalog::Entry.newest_first`'s order), never by loading every printing. Sorting and filtering are SQL (`LOWER` of the card name: `Catalog::Entry::DISPLAY_NAME_SQL` for a printing wish, the identity's name otherwise; `NUMBER_HAS_DIGITS_FIRST`, `NUMBER_VALUE`).

**Test cases:**
- Part Q4: `counts owned copies exactly` (AC-3.2) — 1 foil A, 2 nonfoil B in a deck zone, 1 A with no finish, a proxy → "any/any" 4, "any/foil" 1, "A/any" 2, "B/nonfoil" 2.
- Part Q4: `does not count another account's copies`; `counts a printing wish's copies after its printing moved card`.
- `sorts by card name, any before printing, set, number, language, finish, age` — a fixture with one pair differing at each step, mixed case names.
- `sorts newest first` with equal times broken by id.
- `reads an unknown sort as name`.
- `filters by card name, printing name and localized name` — `%` and `_` in the query are literal.
- `pages at 120` (AC-3.5) — 121 wishes: 120 rows, 2 pages; `total_count` 121 whatever the filter.
- `runs the same number of queries with one and ten of each kind` (AC-3.6).
- `shows the newest English searchable printing, then the newest searchable, then any, then none` (AC-3.7).
- `names a non-English printing wish by its localized name`.

**Implements:** FR-3 | **Satisfies:** AC-3.2, AC-3.4, AC-3.5, AC-3.6, AC-3.7
**Depends on:** Wave 1
**Wave:** 2

## Wave 3: The Wishlist page

### Task T4: Wishlist, edit, remove and navigation

**Files:**
- Create: `app/controllers/wishes_controller.rb`, `app/controllers/wishes/removals_controller.rb`, `app/helpers/wishes_helper.rb`, `app/views/wishes/{index,edit}.html.erb`, `app/views/wishes/{_form,_row}.html.erb`, `app/views/wishes/removals/new.html.erb`, `spec/requests/wishes_spec.rb`, `spec/helpers/wishes_helper_spec.rb`
- Modify: `config/routes.rb`, `app/views/layouts/_appbar.html.erb`, `app/views/mores/show.html.erb`, and the assertions that count five header links or More's rows: `spec/system/design_system_wish_list_spec.rb`, `spec/system/design_system_deck_rules_spec.rb`, `spec/requests/decks_spec.rb`, `spec/requests/locations_spec.rb`, `spec/system/locations_spec.rb`, `spec/requests/shell_spec.rb` (`nth-child` 4 → 5 and 5 → 6), `spec/requests/number_entries_spec.rb` (6 → 7), `spec/requests/admin/navigation_spec.rb`, `spec/support/design_system_probe.rb` (`add_nav_links`' comment says the six links are not live yet; a five-link case now removes a link)

**Interfaces:**
- Consumes: `Wish::List`, `Wish::Form`, `Wish#revise!`, `Wish::ShownPrintings.for`, `Catalog::Entry#wishable?`, `Catalog::Pagination`, `catalog/pagination` partial, `CardContext#safe_return_to`.
- Produces:
  - routes: `resources :wishes, path: "wishlist", only: %i[index edit update destroy]` with `resource :removal, only: :new, module: :wishes`
  - `wishes/_form` partial, locals `form:` (`Wish::Form`), `url:`, `method:`, `submit:`, `cancel:`
  - `WishesHelper#wish_printing_line(wish)`, `#wish_menu_label(wish, name)`, `#wish_price(cents) -> String` (account currency)

Follow `WishlistPage`, `WishRow`, `AddToWishlist` (Edit, Remove), `AppHeader`, `MorePage`, with spec decision 10's interim row (no market line, tag, Got it or Market price sort). The controller loads each wish through `Current.account.wishes`. The Edit link carries `printing=` (the wish's own, or the shown printing when `wishable?`) and `return_to=`. On GET and PATCH the address's `printing`, when given, must be the wish's own or a `wishable?` printing of its card (for a printing wish, the printing's present card), else 404; when not given it is the same default. Form fields are read with `params.permit(wish: %i[printing finish quantity price note])`. The list sets `turbo-cache-control: no-cache`, as the collection does, so Back never restores a stale filter. 422 re-renders the form; success is 303 to the safe return address or `wishes_path`. Each field's error is tied to its field with `field_error_describedby` and `shared/field_errors`.

**Test cases:**
- `lists wishes with the head count, filter, sort and rows` (AC-3.1) — "1 card"/"2 cards"; row text "Any printing · Any finish", "Want 2 · You own 1", "SET · number · Finish", "You'd pay", "Note: …"; thumbnail and name link to the shown card page; menu names as `WishRow`'s table.
- `shows the empty list without a filter bar, and a filter with no match with it` (AC-3.3).
- `keeps filter and sort in the address and the pager` (AC-3.4, AC-3.5).
- `draws an empty slot and an unlinked name with no printing`, and Edit offers "Any printing" only; an any-printing row never reads "Retired" (AC-3.7).
- `renders in the same number of queries with one and ten of each kind` (AC-3.6) — `count_queries { get wishes_path }` (`spec/support/query_counting.rb`).
- `escapes a note and a card name with markup` in the row, the confirmation and the notice.
- `tags a retired printing wish and keeps it editable` (AC-6.3).
- `edits and returns to the same list` (AC-4.1) — notice "Saved your wish for <name>."
- `merges an edit` (AC-4.2) — "You now want 3."
- `merges a moved printing wish on edit` (AC-4.6).
- `answers 422 and writes nothing` (AC-4.4) — a bad finish, quantity, price, note and a merge over 9,999.
- `clears a blanked price and note` (AC-4.5).
- `confirms, then removes` (AC-4.3) — the confirmation's sentence; "Removed <name> from your wishlist."
- `answers 404 for another account's wish on every route` (AC-1.4) — edit, removal, PATCH, DELETE; unchanged.
- `answers 404 for a printing of another card` — GET and PATCH with `printing=` of another card, a retired sibling and an unknown key.
- `ignores fields outside the form's five` — `wish[account_id]`, `wish[catalog_identity_id]` change nothing.
- `ignores a return address on another host`.
- `marks Wishlist current on the list only, after Locations, and lists it in More` (AC-5.2, AC-5.3) — tab bar unchanged, none current.
- `signed out goes to sign in`.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.4, AC-3.1, AC-3.3, AC-4.1 to AC-4.6, AC-5.2, AC-5.3, AC-6.3
**Depends on:** Wave 2
**Wave:** 3

## Wave 4: Adding from the card page

### Task T5: Add from the card page; the card page line

**Files:**
- Create: `app/controllers/wish_additions_controller.rb`, `app/views/wish_additions/new.html.erb`, `app/views/catalog/entries/{_wish_menu_item,_wish_line}.html.erb`, `spec/requests/wish_additions_spec.rb`
- Modify: `config/routes.rb`, `app/views/catalog/entries/show.html.erb`, `app/views/mtg/printings/_head.html.erb`, `app/models/catalog/card_overview.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/system/card_page_spec.rb` (lines 76-93 assert no "…" menu on a printing that is now always wishable: drop the "without" variants, spec 110 supersedes spec 071 AC-1.5 there), `spec/models/catalog/card_overview_spec.rb`, `spec/requests/catalog/visitors_spec.rb` (add `wishes` to the tables a visitor's page never reads)

**Interfaces:**
- Consumes: `Wish.add!`, `Wish.wanted_quantity`, `Wish::Form`, `wishes/_form`, `Catalog::Entry#wishable?`, `CardContext`.
- Produces:
  - routes: `resources :wish_additions, path: "wishes", only: %i[new create]` under `catalog/entries/:entry_external_key` (`as: :catalog_entry`)
  - `WishAdditionsController` with a private `set_target` that sets `@identity` and `@entry` (nil when there is no named printing)
  - `Catalog::CardOverview#wished_quantity -> Integer` (0 for a visitor, no query)
  - `catalog/entries/_wish_menu_item` partial, local `url:`, with the bookmark drawn as inline SVG (the design system adds no icon file)

The controller takes the card and printing from the address only; not `wishable?` → 404. Success: 303 to the card page (keeping `from=collection`) with "Added <card name> to your wishlist." or "You now want N.". A `RecordInvalid` from the merge is absorbed into the form (422). The card page draws its "More actions" menu when it has the wishlist item or a source link, the item first. The line `<p class="c-wish__onlist">On <a href="/wishlist">your wishlist</a>: want N</p>` sits after the first face's type line and before its rules text: the card page sets it with `content_for`, the collectible's head partial yields it (after the loop when the record has no faces), and a printing with no extension record gets it after the head. CSS, in the wish block: `.c-face .c-wish__onlist { margin:0; }`.

**Test cases:**
- `shows the fields in order with the defaults` (AC-2.1) — currency code and symbol of a EUR account.
- `adds an any-printing wish and returns to the card` (AC-1.1) — notice; the Wishlist row reads "Want 2 · You own 1".
- `adds the same printing and finish again` (AC-1.2) — "You now want 3."
- `adds a printing wish with price and note` (AC-2.2).
- `answers 422, keeps what was typed and writes nothing` (AC-1.3, AC-2.3, AC-2.4, AC-2.9) — sentence under its field.
- `offers nothing to a visitor and sends the form's address to sign in` (AC-2.7) — tag `:public_catalog`.
- `answers 404 and offers no item for a retired or non-card printing` (AC-2.8); 404 for an unknown key.
- `reads "want 3" for two wishes, none without` (AC-5.1) — also on the quick add's refused re-render.
- `keeps the collection context through the form and back`.
- `shows the line for a printing whose record has no faces`.
- `run /spec/system/card_page_spec.rb`: the head row still fits at 360px and 390px with the menu (AC-1.5 of spec 071).
- `reads a card with many printings in a fixed number of queries`.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.1 to AC-1.3, AC-2.1 to AC-2.5, AC-2.7 to AC-2.9, AC-5.1
**Depends on:** Wave 3
**Wave:** 4

## Wave 5: The printings page

### Task T6: The printings page's control (Q3, pending)

**Files:**
- Create: `app/views/catalog/identities/_wish_menu.html.erb`, `spec/requests/wish_identity_additions_spec.rb`, `spec/system/wishlist_printings_spec.rb`
- Modify: `config/routes.rb`, `app/controllers/wish_additions_controller.rb`, `app/views/wish_additions/new.html.erb`, `app/views/wishes/_form.html.erb`, `app/views/catalog/identities/show.html.erb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/design_system_files_spec.rb`, `spec/system/small_controls_touch_floor_spec.rb`, `spec/system/select_touch_floor_spec.rb` (the printings page's menu and its add form)

**Interfaces:**
- Consumes: `WishAdditionsController#set_target`, `Catalog::Identity#wishable?`, `CardContext#safe_return_to`, `catalog/entries/_wish_menu_item` (local `url:`).
- Produces:
  - routes: the same `wish_additions` resources under `catalog/identities/:identity_external_key` (`as: :catalog_identity`)

The menu shows to a signed-in collector when the card is `wishable?`, carrying `return_to=` the page's address. The form shows "Any printing" read-only with the hint "To ask for one printing, open it and choose Add to wishlist there.", ignores `wish[printing]`, and returns to a safe `return_to`, else that card's printings page. CSS, in the wish block: inside `@media (max-width: 639px)`, `.c-wishes .c-pagehead__actions { display:flex; }`; the printings page's `main` takes `c-wishes`.

**Test cases:**
- `adds from the printings page and returns to the same filtered page` (AC-2.6) — `set` and `page` kept, no printing radios; an off-site `return_to` goes to the printings page.
- `ignores wish[printing] on the printings route`.
- `offers nothing to a visitor` (AC-2.7).
- `answers 404 for a card with no searchable printing and an unknown key`.
- `keeps the printings page head actions on a phone` (in `design_system_files_spec.rb`, the guard FR-4 names).
- `adds from the printings page's menu at 1280px and at 360px` (system, AC-2.6).
- The two touch-floor audits pass with the menu and the form added.

**Implements:** FR-2, FR-4 | **Satisfies:** AC-2.6, AC-2.7
**Depends on:** Wave 4
**Wave:** 5

## Wave 6: Guards and the browser

### Task T7: Core guard, system specs, audits and "nothing else writes"

**Files:**
- Create: `spec/wish_core_spec.rb`, `spec/system/wishlist_spec.rb`, `spec/requests/wish_untouched_spec.rb`
- Modify: `.rubocop.yml` (`spec/wish_core_spec.rb` in the `RSpec/DescribeClass` exclusions, with its sentence in the comment), `spec/system/small_controls_touch_floor_spec.rb`, `spec/system/select_touch_floor_spec.rb`

**Interfaces:**
- Consumes: the pages of T4 and T5, `open_in_narrow_frame`, `DesignSystemProbe`.
- Produces: nothing.

The guard follows `spec/deck_core_spec.rb` (game names, format keys and zone keys, `considering` included here; `main` reviewed by eye), over `app/models/wish.rb`, `app/models/wish/*.rb`, the three controllers, `app/helpers/wishes_helper.rb`, the `wishes` and `wish_additions` views and the three catalog partials (the printings partial is T6's). The touch-floor audits gain the Wishlist (its "…" triggers, filter row and select) and the add and edit forms (select, radios).

**Test cases:**
- `names no collectible, source, format or zone key` (AC-1.5), with the matcher's own pass and fail examples.
- `reads every row at 360px without sideways scroll` (AC-1.6) — opened from More; a 141-character name, a 200-character note without spaces, "Want 9,999", a price of 99,999,999.99.
- `shows the card page line between the type line and the rules text without overlap` (AC-5.1) — the boxes of the three do not intersect and are in that order.
- `fits the six header links on one line at 640px` (AC-5.2).
- `leaves a wish unchanged when copies are added` (AC-6.2) — the card page add, quick add, number entry, scanner sitting, a move and an applied import.

**Implements:** FR-4 | **Satisfies:** AC-1.5, AC-1.6, AC-5.1, AC-5.2, AC-6.2
**Depends on:** Wave 5
**Wave:** 6

## Wave 7: Documents

### Task T8: Area docs, design docs, previews and indexes

**Files:**
- Modify: `docs/architecture/{collection-and-lots,catalog-core,tenancy-and-accounts}.md` (the last: `wishes` among the tenant-owned tables, the 404 rule, a Sources row), `docs/design-system/README.md`, `docs/design-system/components/{AddToWishlist,WishRow,WishlistPage,AppHeader,MorePage,ItemPage}.md`, the previews under `docs/design-system/previews/` that draw a five-link header, `docs/specs/README.md` (this spec's row and the reverse "Superseded by" notes, spec 071 AC-1.5 among them; spec 017's is T1's), `CLAUDE.md` (status paragraph), `README.md` if it lists what a collector can do

**Interfaces:**
- Consumes: the shipped behaviour.
- Produces: nothing.

The list is spec FR-4's (`data-portability.md` is T1's Part Q1); each statement carries its source (spec criterion or issue).

**Test cases:**
- `guards stay green` — `bin/rspec spec/design_system_files_spec.rb spec/design_system_tokens_spec.rb spec/export_format_document_spec.rb spec/system/design_system_wish_list_spec.rb` and `bin/ci checks`.
- `no app preview draws five links` — `grep -L 'Wishlist</a>'` over the previews with `c-appbar__nav` lists only visitor previews.
- The documents are read against FR-4's list and recorded in `verification.md`.

**Implements:** FR-4 | **Satisfies:** AC-6.4
**Depends on:** Wave 6
**Wave:** 7

### Task T9: The roadmap documents (Q2, pending)

**Files:**
- Modify: `../docs/roadmap.md` (ruling 48 in the decision log; the two rows that place wishlists after 1.0 or nowhere), `../docs/north-star.md` (the "Not before 1.0" line)

**Interfaces:**
- Consumes: the maintainer's ruling.
- Produces: nothing.

Runs only if Q2 is ruled yes, with the maintainer's words. Ruling 48 supersedes ruling 14 for wishlists only. The export exception is not here: it is T1's Part Q1. These are the root's files, carried by this pull request because its change requires them (`docs/repository-layout.md`, "Work and releases").

**Test cases:**
- `the documents agree` — read: no line of either still puts wishlists after 1.0; recorded in `verification.md`.

**Implements:** FR-4 | **Satisfies:** decision 13
**Depends on:** Wave 6
**Wave:** 7

## Wave 8: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 8

- With a slot, run `bin/ci` and confirm 0 failures; report the SHA and result to the coordinator.
- Check every acceptance criterion against evidence in `verification.md`.
- Commit: `docs(wishlist): record spec 110's verification`.
