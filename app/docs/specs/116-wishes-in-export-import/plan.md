# Implementation Plan: Wishes in the Export and Import

**Goal:** export format version 5 carries the wish list, and the preview and apply read it (#490).
**Spec:** docs/specs/116-wishes-in-export-import/spec.md
**Decisions:** docs/adr/0035-wishes-make-export-format-version-5.md
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/`. Branch `116-wishes-in-export-import`; one Conventional Commit per task, `<type>(116): …`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; one git operation per shell call; stage with `git add` in its own call before `git commit`; never `--no-verify`, never push.
- Test-first: write the task's tests, see them fail, implement, see them pass, `bin/rubocop` the changed Ruby files, then commit.
- Run targeted files only (`bin/rspec <files>`); never a full `bin/ci`, `bin/ci rspec` or all of `spec/system/`; never two test runs at once.
- Never run `bin/rails console`/`c`, `bin/rails dbconsole`, `bin/rails db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or a method, `kamal deploy|rollback|setup`; never edit `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**`, `.claude/settings*.json`. Use `bin/rails runner` (development or test).
- Off limits, never read or written: `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, everything under the repository's `deploy/`.
- No migration. No change to a wish page, to `Wish`, or to `app/views/wishes/**` or the number-entry files.
- Core code names no collectible, source, deck format or zone (comments included); the guards are `spec/*_core_spec.rb`.
- Public code gets a summary comment (`.claude/rules/code-documentation.md`); views follow the `wyrms-hoard-design-system` skill and use existing `c-*` classes only.
- Schemas in `docs/export-format/` and `app/models/export_format/` stay byte-identical; v1 to v4 schemas don't change.
- Batches of `CollectionImport::BATCH_SIZE` (1,000); never one statement per wish.
- Reasons, sentences and labels are the spec's, word for word.

## Pending rulings (the maintainer's), and where each is isolated

| Spec question | Written on | Isolated in | If ruled otherwise |
|---|---|---|---|
| Q1 price | carried as `max_price` | Task T8 alone | Drop T8. `wishes.max_price_cents` stays "Left out" in the format document with its reason. T9 then depends on T7 and edits the same list of files |
| Q2 apply | replace the list | `CollectionImport::Wishes` (T5): what is changed, unchanged and removed, and `quantity_to_write`; T6 and T7 only consume it | The spec changes first. Then that class, T0's second example, and the tests of T5 to T7 and the round trip that expect a removal or nothing to change |
| Q3 times | `added_at`, `changed_at` | Task T9 alone | (b) drop T9; (c) T9 carries `added_at` only |
| Q5 problem wish | stops the file | Task T4b (`applicable?`), plus T5's rule that a held wish only a problem row names counts as removed, and T7's total and "offers no apply" case | Skip behind a confirmation: the spec changes first; a held wish a problem row names must then be kept, not removed |

## Review Focus

1. **Identity parity.** A held wish and the file's wish of it must compare equal, or an applied export says "changed" forever. Pinned in T6: "previews an applied export as nothing to change".
2. **Upsert conflict targets.** Each must be its partial unique index's expression and predicate; a changed wish keeps its id. Pinned in T6: "keeps a changed wish's id, for a printing wish and an any-printing one".
3. **Removal without consent.** A file with `"wishes": []` empties the list, only after confirmation. Pinned in T6: "writes nothing for an unconfirmed apply that removes wishes".
4. **Older files.** Versions 1 to 4 never touch or fingerprint a wish. Pinned in T6: "leaves every wish for a version 4 file, updated_at included".
5. **A collector's own note.** The writer's output must pass the format whatever the stored note holds. Pinned in T2: "writes a note the format accepts for U+0000, blank and Unicode-space notes".

## Wave 0: Contracts and Stubs

### Task T0: The round-trip contract

**Implements:** FR-2, FR-4
**Files:** Create `spec/models/collection_import/wishes_round_trip_spec.rb`
**Interfaces:**
- Consumes: `create(:wish, account:, entry:|identity:)`, `ImportHelpers#import_printing`, `#store_import!`, `#import_io`, `CollectionExport`, `CollectionImport`, `CollectionImport::Apply`.
- Produces: the contract every later task works toward. It adds no stub: each later file is created test-first by its own task.

**Test cases:**
- `restores an any-printing wish and a printing wish into an empty account` — Given a source account with both kinds, when its export is applied to an empty account, then the target lists the same card, printing, finish, quantity, price and note.
- `then has nothing to change` — Given that applied file, when it is previewed again, then the plan has nothing to change (rests on Q2).

**Depends on:** nothing
**Wave:** 0

```ruby
require "rails_helper"

# Spec 116 AC-3.1, AC-3.6: the wishes of an export come back as they were.
RSpec.describe "Wishes through an export and an import", type: :model do
  let(:source) { create(:user) }
  let(:target) { create(:user) }

  def listed(account)
    account.wishes.reload.includes(:identity, :entry).map do |wish|
      [ wish.identity.external_key, wish.entry&.external_key, wish.finish, wish.quantity, wish.max_price_cents, wish.note ]
    end
  end

  def export(user) = JSON.parse(CollectionExport.new(account: user.account.reload, at: Time.utc(2026, 12, 24, 12)).to_json)

  def apply!(user, data)
    upload = store_import!(account: user.account, data:)
    CollectionImport::Apply.new(account: user.account.reload, fingerprint: upload.fingerprint, confirmed: true).call
  end

  def exported
    entry = import_printing
    create(:wish, account: source.account, identity: entry.identity, note: "first copy")
    create(:wish, account: source.account, entry:, finish: "foil", quantity: 3)
    export(source)
  end

  it "restores an any-printing wish and a printing wish into an empty account", :aggregate_failures do
    original = exported

    expect(apply!(target, original).outcome).to eq(:applied)
    expect(listed(target.account)).to match_array(listed(source.account))
  end

  it "then has nothing to change" do
    original = exported
    apply!(target, original)

    expect(CollectionImport.new(account: target.account.reload, file: import_io(original)).plan.nothing_to_change?).to be(true)
  end
end
```

Run `bin/rspec spec/models/collection_import/wishes_round_trip_spec.rb` and confirm it FAILS. Commit: `test(116): the round-trip contract for wishes`.

## Wave 1: The format and the vocabulary

### Task T1: Format version 5

**Files:**
- Create: `docs/export-format/v5.schema.json`, `app/models/export_format/v5.schema.json`
- Create: `docs/export-format/examples/valid/{empty-v5,wishes-v5}.json`
- Create: `docs/export-format/examples/invalid/{wishes-missing,wishes-not-a-list,wish-not-an-object,wish-quantity-zero,wish-note-blank,wish-duplicate}.json`
- Create: `docs/export-format/examples/comparison/{v5-base,v5-same,v5-different-wish-quantity,v5-different-wish-finish,v5-different-wish-note,v5-different-wish-removed}.json`
- Modify: `app/models/export_format/rules.rb`, `docs/export-format/README.md`, `docs/export-format/examples/problems.json`
- Modify specs: `spec/export_format_examples_spec.rb`, `spec/export_format_document_spec.rb`, `spec/support/export_format_rules.rb`, `spec/models/export_format/rules_spec.rb`, `spec/models/collection_export_spec.rb` (only `VERSIONS`), `spec/models/collection_import_spec.rb` and `spec/requests/collection_import_previews_spec.rb` (the "newer version" cases use 6), `spec/models/collection_import/round_trip_spec.rb` (skip `format_version == 5` examples, a comment naming T6)

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `ExportFormat::Rules::VERSIONS = [ 1, 2, 3, 4, 5 ]`; `RULES` gains `"duplicate_wish"`.
  - `ExportFormat::Rules.wish_schemer(version = VERSION)` → schemer of `$defs/wish`.
  - `ExportFormat::Rules.wish_identity(wish) -> [String, String, String, String|nil]`: `["entry", collectible_type, source_id, finish]` when `wish["entry"]` is a Hash, else `["identity", collectible_type, source_id, finish]`.
  - `ExportFormat::Rules.wish_identity_readable?(wish, at, failed) -> Boolean`: false when `at`, or `finish`, `entry`, `entry/collectible_type`, `entry/source_id` under it, is in `failed`; an any-printing wish also needs `identity`, `identity/collectible_type`, `identity/source_id`.
  - Schema `v5`: v4 with `$id urn:collector:export-format:v5`, `const 5`, `wishes` required, `"wishes": { "type": "array", "items": { "$ref": "#/$defs/wish" } }`, and the `$defs` `wish` (required `identity`, `entry`, `finish`, `quantity`, `note`; T8 and T9 add the rest), `card` (required `collectible_type`, `source_id`, `name`, each `$defs/text`), `wish_entry` (`"type": ["object","null"]`, the six required fields and properties of `entry`), `wish_note` (`"type": ["string","null"]`, `minLength` 1, `maxLength` 200, `pattern` `^([^\u0000]*[^\s\u2028\u0000][^\u0000]*)?$`, written in the JSON with doubled backslashes as `v4.schema.json` does; `json_schemer`'s `\s` leaves out U+2028, hence the extra escape; an empty string fails on length alone); `finish` is `$defs/recorded_text`, `quantity` as a lot's.
  - Wishes are validated one at a time, after proxies and before the root's own errors, for version 5 (`shell` gets `"wishes" => []`), as proxies are. `duplicate_wish` is reported at `/wishes/N` for the second and later of one identity.
  - `ExportFormatRules.compared` gains the set `[ *Rules.wish_identity(wish), quantity, note ]` per wish (`nil` without `wishes`).

**Test cases:**
- `reads versions 1 to 5, the newest being 5` — Given the rules, then `VERSIONS == [1,2,3,4,5]` and `v5.schema.json` equals the document's byte for byte.
- `finds a missing or non-list wishes at the list` — Given a v5 file without `wishes`, or `{}`, then `[required /wishes]`, `[type /wishes]`.
- `finds each listed variant of a malformed wish, one problem each` — quantity 0, 10000, 2.5, "2"; `finish` missing or `" "`; `note` `""` (minLength), `"   "`, one of only U+2028 and one holding U+0000 (pattern), 201 characters (maxLength), 5 (type); `identity` missing or lacking `source_id`; `entry` missing, `"x"` (type) or lacking `source_id`; a wish that is `5` (type /wishes/0).
- `finds a repeated wish` — two printing wishes of one printing and finish whose `identity` differs → `[duplicate_wish /wishes/1]`; two any-printing wishes of one card and finish → the same.
- `accepts two kinds, two finishes and an unknown field` — a printing wish and an any-printing wish of one card, two finishes of one printing, an extra key: no problem.
- `keeps versions 1 to 4 as they were` — a v4 file with a `wishes` key of anything has no problem.
- document spec: `wishes` is Exported; `wishes.catalog_identity_id` → `identity`, `catalog_entry_id` → `entry`, `finish`, `quantity`, `note` mapped; `wishes.id`, `wishes.account_id`, `wishes.max_price_cents`, `wishes.created_at`, `wishes.updated_at` Left out with a reason (the last three until T8, T9); Versions table has row 5; `**Format version:** 5`.
- comparison: `v5-same` is the same collection, each `v5-different-*` is not.
- The format document also gains what the suite checks: the wish fields, wish identity and the rules. Its unchecked prose is T1b's.

**Implements:** FR-1 | **Satisfies:** AC-2.5, AC-2.8, AC-2.9, AC-4.1
**Depends on:** Wave 0
**Wave:** 1

### Task T3: The vocabulary's known finishes

**Files:**
- Modify: `app/models/catalog.rb` (the contract comment), `app/models/mtg/collecting.rb`, `spec/support/other_collecting.rb`, `spec/models/mtg/collecting_spec.rb`

**Interfaces:**
- Consumes: nothing.
- Produces: `vocabulary.known_finishes -> Array<String>`: every finish this instance knows for the collectible, its own (`finish_order`) and every one any of its catalog's printings lists, retired or not, each once, own first in their order; one statement, no printing loaded. MTG: `in_order(FINISH_ORDER | MTG::Printing.distinct.pluck(:finishes).flatten.compact)`. `OtherCollecting`: `[]`.

**Test cases:**
- `answers its own finishes with an empty catalog` — `%w[nonfoil foil etched]`.
- `adds a finish some printing lists, retired or not` — a retired printing listing `glossy` → `%w[nonfoil foil etched glossy]`.
- `reads in one statement whatever the printings` — 3 printings, one query.

**Implements:** FR-3 | **Satisfies:** AC-2.7
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The export and the prose

### Task T1b: The format document's prose

**Files:**
- Modify: `docs/export-format/README.md`

**Interfaces:**
- Consumes: T1's fields, identity and rules as the document states them.
- Produces: nothing code depends on.

**Test cases:**
- Verified by reading: "resolvable" for a wish (spec decisions 5 and 6), "the same collection" for version 5, what a card's `source_id` is under each collectible type, the version history, and the two number-entry Coverage rows saying "what the working list adds is already in the lots or on the wish list".
- `spec/export_format_document_spec.rb` still passes.

**Implements:** FR-1, FR-5 | **Satisfies:** AC-4.1
**Depends on:** T1
**Wave:** 2

### Task T2: The export writes version 5

**Files:**
- Modify: `app/models/collection_export.rb`, `app/models/export_format/rules.rb`, `spec/models/collection_export_spec.rb`, `spec/requests/collection_exports_spec.rb`, `spec/models/collection_import/round_trip_spec.rb` (`as_current_version` gives `format_version` 5 and `"wishes" => data.fetch("wishes", [])`)

**Interfaces:**
- Consumes: T1's schema and `VERSIONS`.
- Produces:
  - `CollectionExport::FORMAT_VERSION = 5`; `#to_h` has `"wishes" => [ { "identity" => { "collectible_type", "source_id", "name" }, "entry" => Hash|nil, "finish", "quantity", "note" } ]`.
  - One statement over `@account.wishes`, `LEFT JOIN catalog_entries`, `LEFT JOIN catalog_sets`, `JOIN catalog_identities ON catalog_identities.id = COALESCE(catalog_entries.catalog_identity_id, wishes.catalog_identity_id)`, ordered by `catalog_identities.collectible_type`, `catalog_identities.external_key`, `catalog_entries.external_key`, `wishes.finish`.
  - `ExportFormat::Rules.written_note(note) -> String|nil`: the note without U+0000, or nil when nothing is left that the format's pattern counts as text (ECMA whitespace: tab, newline, VT, FF, CR, space, U+00A0, U+FEFF, `\p{Zs}`, U+2028, U+2029).

**Test cases:**
- `writes each wish's card, printing, finish, quantity and note` — an any-printing wish with no finish and a note, a printing wish in foil without → the two elements, `entry` null for the first; `ExportFormatRules.problems` is empty.
- `writes an empty list for no wishes`.
- `writes the printing's present card for a moved printing` — update the entry's `catalog_identity_id` under the wish → `identity` is the new card.
- `writes a wish on a retired printing and one of an unregistered type`.
- `writes the same file twice apart from exported_at, in card, printing and finish order`.
- `writes only this account's wishes`.
- `writes a note the format accepts for U+0000, blank and Unicode-space notes` — notes set with `update_column`: `"a\u0000b"` → `"ab"`; `"\u0000"`, `"\u00A0\u3000"`, `"\uFEFF"`, `"\u2028"` → null; every file has no problem.
- `reads the wishes in one statement, whatever their number`.
- `writes exactly the fields the format defines` — the reference becomes `valid/wishes-v5.json` plus the lot, proxy and deck fields of `collection-v4.json`.
- request spec: `format_version` 5.

**Implements:** FR-2 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.5, AC-1.6, AC-1.7
**Depends on:** T1
**Wave:** 2

## Wave 3: The reader

### Task T4: The preview reads wishes

**Files:**
- Create: `app/models/collection_import/wish_rows.rb`, `spec/models/collection_import_wishes_spec.rb`
- Modify: `app/models/collection_import.rb`, `spec/support/import_helpers.rb`, `spec/collection_import_core_spec.rb`, `spec/import_apply_core_spec.rb`

**Interfaces:**
- Consumes: T1 (`wish_identity`, `wish_identity_readable?`), T3 (`known_finishes`).
- Produces:
  - `ImportHelpers#import_wish(entry_or_identity, finish: nil, quantity: 1, note: nil) -> Hash` (an `entry` gives a printing wish, a `Catalog::Identity` an any-printing one); `#import_file_v5(user, lots, wishes: [], **fields)`.
  - `CollectionImport::WishRows::WISH_ROW = %r{\A/wishes/(\d+)(?:/(.+))?\z}`; `WishRow = Data.define(:number, :wish, :identity, :problems)` with `problem?`, `printing?`, `entry` and `card` (the Hash or `{}`), `collectible_type`, `quantity`, `finish`, `note`, `name` (the entry's for a printing wish, else the card's, as the file writes it), `described -> { set_code:, collector_number:, language:, finish:, any_finish:, printing: }` (`any_finish` true only when the file's `finish` is a real `null`).
  - `CollectionImport#wish_rows`, `#wishes_counted?` (`@version >= 5`), `#wish_target(row) -> [catalog_identity_id, catalog_entry_id|nil]`, `#wish_problem_rows`, `#listed_wish_problem_rows`, `#more_wish_problem_rows`, `#wish_problem_counts`; `unloaded_catalog_titles` includes the wishes' types; `header_refusal` leaves `WISH_ROW` pointers to the rows.
  - Reader rules, judged only for a row with no problem of the format, per the spec's table: `unknown_type`, `not_in_catalog`, `unknown_finish`. Entries and cards are plucked `external_key, id` (entries also `catalog_identity_id`) in slices of `BATCH_SIZE` per type; `known_finishes` once per type.

**Test cases:**
- `reads a version 5 file's wishes and resolves each` — a printing wish and an any-printing one: no problems, targets as expected, a printing wish's target card is the printing's present card whatever its `identity` says.
- `reads no wishes for a version 4 file`.
- `makes a problem row, never a refusal, of a malformed or repeated wish` — reasons "quantity isn't valid", "note isn't valid", "This row isn't a wish", "Same card, printing and finish as wish 1".
- `names an unknown type, printing and card` — "This instance doesn't collect comics", "Not in this instance's catalog" at `entry/source_id` or `identity/source_id`.
- `accepts a finish the instance knows and refuses another` — foil on a nonfoil-only printing and card is fine, `glossy` listed elsewhere is fine, `"Foil "` → "Foil  isn't a finish this instance knows".
- `restores a wish on a retired printing, a non-card printing and a card with no searchable printing`.
- `refuses a version 5 file with no wishes list` — "This file isn't a well-formed export: wishes is missing."; a non-list the same way.
- `looks up in batches, not one statement per wish` — 3 wishes and 30 give the same query count.
- `names an unloaded catalog the wishes alone name`.

**Implements:** FR-3 | **Satisfies:** AC-2.5, AC-2.6, AC-2.7, AC-2.8, AC-2.10
**Depends on:** T1, T2, T3
**Wave:** 3

## Wave 4: A problem wish stops the file (pending Q5)

### Task T4b: A problem wish stops the file

**Files:**
- Modify: `app/models/collection_import.rb`, `spec/models/collection_import_wishes_spec.rb`

**Interfaces:**
- Consumes: T4's `wish_problem_rows`.
- Produces: `CollectionImport#applicable?` also requires `wish_problem_rows.empty?`.

**Test cases:**
- `can't be applied with a problem wish` — a version 5 file whose lots are fine and one wish names an unknown card → `applicable?` false.
- `can be applied when every wish resolves`.

**Implements:** FR-3 | **Satisfies:** AC-2.5, AC-2.6
**Depends on:** T4
**Wave:** 4

## Wave 5: The plan

### Task T5: What applying would do with the wishes

**Files:**
- Create: `app/models/collection_import/wishes.rb`, `spec/models/collection_import/wishes_spec.rb`
- Modify: `app/models/collection_import.rb`, `app/models/collection_import/plan.rb`, `spec/collection_import_core_spec.rb`, `spec/import_apply_core_spec.rb`

**Interfaces:**
- Consumes: T4's `wish_rows`, `wishes_counted?`; `ExportFormat::Rules.written_note`.
- Produces:
  - `CollectionImport::Wishes.new(held, rows)` (`rows` nil for versions 1 to 4, and then the held wishes aren't read); `Held = Data.define(:id, :identity, :quantity, :note, :name, :set_code, :collector_number, :language, :finish, :printing, :updated_exact)` with `described` as `WishRow#described` (`any_finish: finish.nil?`); `added`, `changed` (quantity or note differs), `removed`, `unchanged`, `counted?`, `counts`, `nothing_to_change?`, `removes?`, `held_for(row)`, `quantity_to_write(row) -> Integer` (the row's: the one place the replace ruling sets a quantity), `listed_removed`, `more_removed`, `fingerprint_part -> [ added row numbers, [row number, held id, updated_exact] by held id, [id, updated_exact] by id ]`.
  - `removed` is ordered by name (`entry.display_name` for a printing wish, else the card's), any-printing first, set code, collector number as a person reads it, language, finish.
  - `CollectionImport#wishes -> Wishes`, held read in one statement (`identity` built as `wish_identity` builds it, note through `written_note`), memo reset in `replan`.
  - `Plan.new(outcomes, view_change, locations, decks, proxies, wishes, currency_change)`; `attr_reader :wishes`; `#writes_wishes?`; `nothing_to_change?` and `removes?` include the wishes; the fingerprint appends `wishes.fingerprint_part` after proxies, before currency, only when counted.

**Test cases:**
- `counts added, changed, unchanged and removed by wish identity` — one of each; a printing wish and an any-printing wish of one card never match.
- `counts a change of quantity or note`, and none for an equal wish (a stored note holding U+0000 or only U+2028 included).
- `counts a held wish that only a problem row names as removed`.
- `lists removed wishes by name, any printing first, then set, number, language and finish`; more than 100 gives `more_removed`.
- `counts nothing for a version 4 file`, whose fingerprint is what it was.
- `changes the fingerprint when a held wish it would change or remove is edited, added or removed` — a note edit included.
- `has nothing to change, and removes, by the wishes too`.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-2.2, AC-2.3, AC-2.4, AC-3.5, AC-3.6, AC-3.7
**Depends on:** T4b
**Wave:** 5

## Wave 6: The apply

### Task T6: Applying writes the wishes

**Files:**
- Modify: `app/models/collection_import/apply.rb`, `app/models/collection_import/working_state.rb`, `spec/models/collection_import/round_trip_spec.rb` (stop skipping version 5; `build_catalog` also creates the wishes' cards and printings; the nothing-to-change branch also requires `data.fetch("wishes", []).empty?`, so a lot-less wishes example is applied; assert `user.account.wishes.count` is the file's; `as_current_version` spells deck names for `format_version >= 4`)
- Create: `spec/models/collection_import/apply_wishes_spec.rb`

**Interfaces:**
- Consumes: `plan.wishes` (`added`, `changed`, `removed`), `plan.wishes.quantity_to_write(row)` (never `row.quantity`), `plan.writes_wishes?`, `import.wish_target(row)`.
- Produces:
  - `CollectionImport::WorkingState.clear_wish_lists!(account)` (`account.number_entry&.destroy!`); `clear!` calls it in place of its own line.
  - In `write!`, after the proxies and before `clear!`: when `writes_wishes?`, `clear_wish_lists!`, then delete removed ids through `@account.wishes`, then upsert added and changed rows, one multi-row `INSERT … ON CONFLICT` per kind per batch with `?` placeholders: printing wishes on `(account_id, catalog_entry_id, COALESCE(finish, '')) WHERE catalog_entry_id IS NOT NULL` (also setting `catalog_identity_id`), any-printing on `(account_id, catalog_identity_id, COALESCE(finish, '')) WHERE catalog_entry_id IS NULL`; `DO UPDATE` sets `quantity`, `note`, `updated_at`. Attributes are built before the transaction, except the quantity, which `write!` reads from the replanned `plan.wishes`, as `placed` adds a lot's location.

**Test cases:**
- T0's contract passes.
- `makes the list hold exactly the file's wishes` — added, changed, removed.
- `keeps a changed wish's id, for a printing wish and an any-printing one`, and doesn't write an unchanged one (`updated_at` same).
- `previews an applied export as nothing to change`.
- `writes nothing for an unconfirmed apply that removes wishes`.
- `leaves every wish for a version 4 file, updated_at included`, and a wish edited between preview and apply of a v4 file isn't stale.
- `is stale when a wish it would change or remove is edited, added or removed before the apply`.
- `ends the number-entry list and nothing else for a change of wishes alone`.
- `rolls back lots and wishes when a later write fails` — `clear!` raises.
- `gives a printing wish this instance's card`.
- `writes nothing when the catalog no longer has a wish's card between preview and apply` — outcome `:refused`.
- `writes rows the Wish model accepts` — each written wish is `valid?`.
- `writes in batches` — 3 and 30 wishes, the same statement count.
- round trip: every valid example, version 5 included, comes back the same collection.

**Implements:** FR-4 | **Satisfies:** AC-3.1, AC-3.2, AC-3.3, AC-3.5, AC-3.6, AC-3.7, AC-3.8, AC-3.9, AC-3.10
**Depends on:** T5
**Wave:** 6

## Wave 7: The pages

### Task T7: Preview, confirmation and notice

**Files:**
- Create: `app/views/collections/import_previews/_wishes.html.erb`, `spec/requests/collection_import_wishes_spec.rb`
- Modify: `app/views/collections/import_previews/show.html.erb`, `app/helpers/import_previews_helper.rb`, `app/controllers/collections/imports_controller.rb`, `spec/collection_import_core_spec.rb`, `spec/import_apply_core_spec.rb`

**Interfaces:**
- Consumes: `import.plan.wishes`, `import.wish_problem_rows` and its listing methods, `import.wishes_counted?`.
- Produces:
  - `ImportPreviewsHelper#import_wish_line(set_code:, collector_number:, language:, finish:, any_finish:, printing:) -> String`: "Any printing" or "SET · number · LANG", then the finish (`humanize`), or "Any finish" when `any_finish`.
  - `_wishes` (locals `import:`), rendered after `_proxies`: counted → section `#wishes` with stats "Wishes added/changed/unchanged/removed" and list `#removed_wishes` (name, line, `×quantity`, "and N more"); else `<p class="c-import__note" id="wishes_note">This file was written before wishes were part of an export, so your wishes would stay.</p>`.
  - "Wishes with problems" (`#wish_problem_counts`, `#problem_wishes`, "Wish N") after "Proxies with problems"; the page's total of rows with problems adds them (Q5).
  - `import_removed_places_and_decks` adds "N wish(es)" after proxies; `ImportsController#wish_sentence(plan.wishes)` → "2 wishes added, 1 changed, 1 removed" after proxies, before currency, nil when uncounted or all zero.

**Test cases:**
- `shows the wish counts for a version 5 file and writes nothing but the upload`.
- `lists removed wishes as the Wishlist names them` — "Any printing · Foil" and "SET · 7 · EN · Any finish", a non-English printing by its localized name.
- `says wishes would stay for a file of versions 1 to 4, with no counts`.
- `answers 409 with a fresh preview when a wish changed after the preview`, writing nothing.
- `lists problem wishes, counts them in the total and offers no apply` — a name holding `<b>` is escaped.
- `asks "I understand this removes 2 wishes"` and answers 422 unchecked, writing nothing.
- `says "2 wishes added, 1 changed, 1 removed" in the notice`, after proxies and before the currency.
- `shows the catalog-not-loaded notice for a wish's catalog`.
- `keeps another account's wishes out of the page and the apply`.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-2.1, AC-2.2, AC-2.4, AC-2.5, AC-2.10, AC-3.3, AC-3.4
**Depends on:** T6
**Wave:** 7

## Wave 8: The price (pending Q1)

### Task T8: A wish carries max_price

**Files:**
- Modify: both `v5.schema.json`, `docs/export-format/README.md` (field, Coverage row mapped to `max_price`), the v5 valid and comparison examples, the invalid ones that carry a wish (`wish-quantity-zero`, `wish-note-blank`, `wish-duplicate`, so each keeps exactly one problem), `problems.json`, `app/models/collection_export.rb`, `app/models/collection_import/{wish_rows,wishes,apply}.rb`, `spec/support/{export_format_rules,import_helpers}.rb`, the specs of T1 to T7 that list counts or fields (`export_format_examples_spec.rb`'s example lists and counts, `export_format_document_spec.rb`'s left-out columns), `spec/requests/collection_exports_spec.rb` (the price keys it refuses except `max_price`)
- Create: `docs/export-format/examples/invalid/wish-price-malformed.json`, `docs/export-format/examples/comparison/v5-different-wish-price.json`

**Interfaces:**
- Consumes: T1 to T7.
- Produces: `max_price` required in `$defs/wish` (`["string","null"]`, the pattern of `price_paid`), written from `max_price_cents` by `price(cents)`; reader rule `price_too_large` at `/wishes/N/max_price` "max_price is too large to record" over `Wish::MAX_PRICE_CENTS`; `import_wish(..., max_price: nil)`; `Held` gains `max_price`, which "changed" compares; the upsert sets `max_price_cents`.

**Test cases:**
- `writes max_price as a price with two places, or null`.
- `refuses a price over 99,999,999.99 as a problem wish`, accepts exactly that.
- `counts a changed price` and `restores it` (T0's contract gains a priced wish).
- `finds a malformed price` — `"1,50"` → `[pattern /wishes/0/max_price]`.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-2.3, AC-2.6, AC-3.1
**Depends on:** T7
**Wave:** 8

## Wave 9: The times (pending Q3)

### Task T9: A wish carries added_at and changed_at

**Files:**
- Modify: the files of T8's list, and `app/models/export_format/rules.rb`
- Create: `docs/export-format/examples/invalid/{wish-time-not-real,wish-changed-before-added}.json`, `docs/export-format/examples/comparison/v5-different-wish-changed-at.json`

**Interfaces:**
- Consumes: T1 to T8.
- Produces: `added_at`, `changed_at` required in `$defs/wish` (`$defs/time`), written from `created_at`, `updated_at` by `time(value)`; `not_a_time` and `changed_before_added` cover wishes; `import_wish(..., added_at: "2026-10-01T10:00:00Z", changed_at: added_at)`; `Held` gains `added_at`, `changed_at` (to the second), which "changed" compares; the upsert inserts both and `DO UPDATE` sets both.

**Test cases:**
- `writes both times to the second`.
- `finds an unreal time and a change before the addition, on a wish`.
- `counts a time-only difference as changed`, and a sub-second held time as unchanged.
- `restores both times` — the Newest order of the restored list equals the source's to the second.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-2.3, AC-2.5, AC-3.1
**Depends on:** T8
**Wave:** 9

## Wave 10: Measurement and documents

### Task T10: The performance bar with wishes

**Files:**
- Create: `spec/requests/collection_import_wish_timing_spec.rb`

**Interfaces:**
- Consumes: the whole feature; the harness of `spec/requests/collection_import_deck_timing_spec.rb` (tagged `:timing`, run with `SCANNER_TIMING=1`).
- Produces: the measured numbers for `verification.md`.

**Test cases:**
- `previews and applies 50,000 lots and 10,000 wishes within the bars` — the AC-8.10 file plus 10,000 wishes over both kinds, the seed making a card per any-printing wish and finish (the deck harness seeds one card for every printing): preview under 30 s, apply under 30 s with the write transaction under 4 s, then a preview and apply with every wish and lot changed; export under 10 s. Memory is reported and flagged over 500 MB, not asserted. A missed time bar is reported, never retuned: the coordinator takes it to the maintainer.

**Implements:** NFR Performance | **Satisfies:** AC-3.1
**Depends on:** T9
**Wave:** 10

### Task T11: Documents and the release hold

**Files:**
- Modify: `docs/architecture/data-portability.md`, `docs/architecture/collection-and-lots.md`, `docs/design-system/components/ImportPreview.md`, `README.md` ("Your data"), `CLAUDE.md` (the status paragraph and the "Export format and import" bullet, which names version 4 and `[1, 2, 3, 4]`), `docs/adr/0035-wishes-make-export-format-version-5.md` (Status Accepted once the rulings are in) and `docs/adr/README.md`, `docs/releasing.md`, `docs/specs/README.md` (the 116 row and each "Superseded by" cell of specs 017, 025, 028, 029, 062, 068, 094, 110)

**Interfaces:**
- Consumes: the built feature.
- Produces: nothing code depends on.

**Test cases:**
- Verified by reading, recorded in `verification.md`: the hold paragraph of `docs/releasing.md` is gone and its Unreleased notes say an export carries wishes; each new statement in an area doc cites its spec criterion; `bin/ci checks` passes.

**Implements:** FR-5 | **Satisfies:** AC-4.2
**Depends on:** T9
**Wave:** 10

## Wave 11: The sibling's list

### Task T12: The Got it Undo ends with the wishes

**Files:**
- Modify: `app/models/collection_import/working_state.rb`, `spec/models/collection_import/apply_wishes_spec.rb`

**Interfaces:**
- Consumes: `Wish::Acquisition.end_for!(account)` (spec 117), after `origin/main` is merged.
- Produces: `clear_wish_lists!` also calls it (spec decision 9). If #492 isn't on `origin/main`, the task is skipped and its pull request adds the line.

**Test cases:**
- `ends the Got it Undo for an applied change of wishes`.

**Implements:** FR-4 | **Satisfies:** AC-3.8
**Depends on:** T11
**Wave:** 11

## Wave 12: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 12

- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and `bin/ci checks` pass.
- After a system-suite slot from the coordinator and a 1-minute load under 12: `bin/ci` passes (exit 0).
- Check every acceptance criterion against evidence in `verification.md`.
