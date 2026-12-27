# Implementation Plan: A language for a scanner sitting

**Goal:** A collector sets a language for a scanner sitting, and the scanner offers and adds printings in it, saying so when it can't.
**Spec:** docs/specs/163-sitting-language/spec.md (v1.0.2)
**Created:** 2026-12-26

## Global Constraints

- Every command runs from `app/`. One test run at a time in this worktree.
- With no language set, the scanner reads, offers and adds as it did before (AC-5.1 to AC-5.3). Every new path takes `language` as an optional value whose absence is today's code.
- The existing scanner examples pass unchanged (AC-5.3). The only edits to existing specs allowed are the two named in T1 and T2, each forced by the new column; new behaviour goes in new spec files.
- The sitting's files name no collectible (`spec/scanner_sitting_core_spec.rb`): no `mtg`, `scryfall` or `magic`, in any case, in code or comments. Language names, tags, order and printed codes come from the collectible's vocabulary.
- No new live region, no script-held state, no new route, gem, JavaScript file or export field.
- Words are exactly those of the spec (decisions 4 to 8, AC-1.6).
- New and changed public methods have a YARD summary (`bin/ci checks` fails otherwise); comments say why and name "spec 163".
- UI uses `c-*` classes and token variables; a new class goes in `additions.css` and `docs/design-system/components/Scanner.md`.
- Commits: `<type>(<scope>): <message>`, one per task, ending with `Refs #58` and the session's `Co-Authored-By` trailer. One git operation per shell call.
- Run the spec files a task names, plus `bin/rspec spec/models/scanner spec/requests/scanner spec/requests/scanners_spec.rb spec/helpers/scanners_helper_spec.rb spec/scanner_sitting_core_spec.rb`, expecting 0 failures; and `bin/rubocop` on the changed Ruby files. `bin/ci checks` and `bin/ci fast` need no slot; a full `bin/ci` does.

## Review Focus

1. **With no language set, something changes.** Every existing sitting has none. Pinned in T6: test case "with no language set the answer is today's".
2. **Rolling back the migration deletes the sitting's entries.** SQLite copies a table to drop a column, and the copy's `DROP TABLE` cascades unless foreign keys are off. Pinned in T1: test case "keeps every sitting and entry going down and up".
3. **A result in the old language stays on screen, or the sentence says to scan again when nothing was scanned.** The `shown` field must travel with the form through Turbo. Pinned in T3 (request: "drops a shown result") and T7 (system: "drops the result when the language changes").
4. **The frame loses a warning.** "Show 20 more" and "All printings" must keep "Read as English, not Japanese" and the guess state of a printing that is not the twin. Pinned in T6: test case "the frame keeps the warnings".
5. **A dropped language blocks "Set".** The form sends the held value back; refusing it would stop a condition change. Pinned in T3: test case "accepts the sitting's dropped language sent back".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2
**Files:** `app/models/scanner/languages.rb`, `spec/models/scanner/languages_spec.rb`, `spec/models/mtg/collecting_languages_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces:
  - `Scanner::Languages.of(collectible_type) -> Scanner::Languages`
  - `Scanner::Languages.new(vocabulary, &held)`; `#offered -> Array<String>`; `#offer?(current) -> Boolean`; `#allow?(value, current:) -> Boolean`; `#options(current) -> Array<Array(String, String)>`; `#name(code) -> String`; `#tag(code) -> String, nil`
  - `MTG::Collecting.languages -> Hash{String => Array(String, String|nil)}` (code => [name, markup tag], listing order)
  - `MTG::Collecting::PRINTED_LANGUAGES -> Hash{String => String}` (printed code => catalog code)

**Test cases:** the two spec files below.

**Depends on:** nothing
**Wave:** 0

`app/models/scanner/languages.rb` (stub):

```ruby
# The languages a scanner sitting can be set to, and their words for people (spec 163 decisions 4 to 6): the codes the
# catalog's last applied refresh holds, named by the collectible's vocabulary. It takes both as given, so it names no
# collectible. The held codes are read once, and only when asked.
class Scanner::Languages
  # @param collectible_type [String]
  # @return [Scanner::Languages] over that type's vocabulary and last applied refresh
  def self.of(collectible_type) = raise(NotImplementedError)

  # @param vocabulary [Hash{String => Array(String, String)}] code => [name, markup tag], in listing order
  # @yieldreturn [Array<String>] the codes the catalog holds
  def initialize(vocabulary, &held)
    raise NotImplementedError
  end

  # @return [Array<String>] the held codes in the vocabulary's order, a code it doesn't name after them
  def offered = raise(NotImplementedError)

  # Whether the sheet shows the field: there is something to choose, or a choice to clear (spec 163 decision 4).
  #
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def offer?(current) = raise(NotImplementedError)

  # Whether "Set" may store a value: empty, a held code, or the sitting's own, dropped or not (spec 163 decision 5).
  #
  # @param value [String]
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def allow?(value, current:) = raise(NotImplementedError)

  # @param current [String, nil] the sitting's language
  # @return [Array<Array(String, String)>] the select's [label, value] pairs
  def options(current) = raise(NotImplementedError)

  # @param code [String]
  # @return [String] the language's name, or the code in capitals
  def name(code) = raise(NotImplementedError)

  # @param code [String]
  # @return [String, nil] the markup `lang` value, or none
  def tag(code) = raise(NotImplementedError)
end
```

`spec/models/scanner/languages_spec.rb`:

```ruby
require "rails_helper"

# Spec 163 decisions 4 and 5: the languages a sitting can be set to, and their words for people.
RSpec.describe Scanner::Languages, type: :model do
  subject(:languages) { described_class.new(vocabulary) { held } }

  let(:vocabulary) { { "en" => [ "English", "en" ], "de" => [ "German", "de" ], "ja" => [ "Japanese", "ja" ], "ph" => [ "Phyrexian", nil ] } }
  let(:held) { %w[ja xx en] }

  it "offers the held languages in the vocabulary's order, a code with no name last (AC-1.1)" do
    expect(languages.offered).to eq(%w[en ja xx])
  end

  it "gives a name and a tag, the code in capitals for one with no name", :aggregate_failures do
    expect([ languages.name("ja"), languages.name("xx") ]).to eq([ "Japanese", "XX" ])
    expect([ languages.tag("ja"), languages.tag("ph"), languages.tag("xx") ]).to eq([ "ja", nil, nil ])
  end

  context "with one held language" do
    let(:held) { %w[en] }

    it "offers a field only when the sitting holds a language (AC-4.1)", :aggregate_failures do
      expect(languages.offer?(nil)).to be(false)
      expect(languages.offer?("ja")).to be(true)
    end

    it "marks the sitting's dropped language and still allows it (AC-4.2, AC-4.3)", :aggregate_failures do
      expect(languages.options("ja")).to eq([ [ "Not set", "" ], [ "English", "en" ], [ "Japanese (not in the catalog)", "ja" ] ])
      expect(languages.allow?("ja", current: "ja")).to be(true)
      expect(languages.allow?("ja", current: nil)).to be(false)
      expect(languages.allow?("", current: "ja")).to be(true)
      expect(languages.allow?("en", current: nil)).to be(true)
    end
  end

  it "reads the held languages once, and not until asked", :aggregate_failures do
    calls = 0
    counted = described_class.new(vocabulary) do
      calls += 1
      held
    end
    counted.name("ja")
    expect(calls).to eq(0)
    counted.offered
    counted.offer?(nil)
    expect(calls).to eq(1)
  end

  it "reads a collectible's vocabulary and its last applied refresh (spec 163, Held languages)", :aggregate_failures do
    expect(described_class.of("mtg").offered).to eq([])
    create(:catalog_refresh_run, languages: "en", finished_at: 2.hours.ago)
    create(:catalog_refresh_run, languages: "en,ja", finished_at: 1.hour.ago)
    create(:catalog_refresh_run, languages: "en,de", status: "failed", finished_at: 1.minute.ago)
    expect(described_class.of("mtg").offered).to eq(%w[en ja])
  end
end
```

`spec/models/mtg/collecting_languages_spec.rb`:

```ruby
require "rails_helper"

# Spec 163: the scanner's language names, and the one table of the codes printed on a collector line.
RSpec.describe MTG::Collecting, type: :model do
  describe ".languages" do
    it "names every code its catalog source accepts, English first", :aggregate_failures do
      expect(described_class.languages.keys).to eq(MTG::Scryfall::Source::LANGUAGES)
      expect(described_class.languages.values_at("ja", "zhs", "ph")).to eq([ [ "Japanese", "ja" ], [ "Simplified Chinese", "zh-Hans" ], [ "Phyrexian", nil ] ])
    end
  end

  it "maps each code printed on a collector line to the catalog's, in the one table the parser reads", :aggregate_failures do
    expect(described_class::PRINTED_LANGUAGES).to eq("EN" => "en", "JP" => "ja", "DE" => "de", "FR" => "fr", "IT" => "it",
      "ES" => "es", "PT" => "pt", "RU" => "ru", "KO" => "ko", "CS" => "zhs", "CT" => "zht")
    expect(MTG::CollectorLine::LANGUAGES).to equal(described_class::PRINTED_LANGUAGES)
  end
end
```

Run both files and confirm they FAIL. Commit: `test(scanner): add contract tests for a sitting's language`.

## Wave 1: Data and vocabulary

### Task T1: The column, the vocabulary and the held languages

**Files:**
- Create: `db/migrate/20261226180000_add_language_to_scanner_sittings.rb`, `spec/migrations/add_language_to_scanner_sittings_spec.rb`
- Modify: `db/schema.rb` (by `bin/rails db:migrate`; commit only the new column and the version line), `app/models/scanner/languages.rb`, `app/models/mtg/collecting.rb`, `app/models/mtg/collector_line.rb`, `app/models/catalog/refresh_run.rb`, `app/models/catalog.rb` (the vocabulary contract's comment), `spec/support/other_collecting.rb`, `spec/scanner_sitting_core_spec.rb`

**Interfaces:**
- Consumes: T0.
- Produces: `Scanner::Sitting#language -> String, nil`; `Catalog::RefreshRun.held_languages(collectible_type) -> Array<String>` (`for_type(type).last_applied&.languages.to_s.split(",")`, one statement); everything in T0.

**Contract:**
- The migration mirrors `20261106200001_add_condition_to_scanner_sittings.rb`: `disable_ddl_transaction!`, `up`/`down` each guarded by `column_exists?`, `language` a nullable string, no default, no index. Its comment keeps the reason the transaction is off.
- `MTG::Collecting::LANGUAGE_TABLE` is code => [name, tag, printed code or nil], in the order of `MTG::Scryfall::Source::LANGUAGES`; names: English, Spanish, French, German, Italian, Portuguese, Japanese, Korean, Russian, Simplified Chinese, Traditional Chinese, Hebrew, Latin, Ancient Greek, Arabic, Sanskrit, Phyrexian, Quenya. Tags are the code, except `zhs` => `zh-Hans`, `zht` => `zh-Hant`, `ph` => nil. `PRINTED_LANGUAGES` and `.languages` derive from it.
- `MTG::CollectorLine::LANGUAGES = MTG::Collecting::PRINTED_LANGUAGES`; `SET_LINE` is unchanged.
- `Catalog.collecting`'s comment adds to "A vocabulary must answer": `languages`: `{ code => [name, markup tag or nil] }`, in listing order. `OtherCollecting.languages` returns `{}`.
- `spec/scanner_sitting_core_spec.rb`: the glob's `app/models/scanner/selection.rb` becomes `app/models/scanner/{selection,languages,other_printings}.rb`, and the count 20 becomes 22 (forced edit 1).

**Test cases:**

The migration spec is tagged `:backup, :committed` and goes down and up through `migration_context.run`, as `spec/migrations/add_condition_to_scanner_sittings_spec.rb` does: foreign keys can't be turned off inside an example's transaction.

- T0's two files pass.
- `spec/models/mtg/collector_line_spec.rb` (existing) passes unchanged.
- `keeps every sitting and entry going down and up` — Given a sitting with a place, a condition, a kept and an undone entry, when the migration goes down then up, then the sittings' other columns and the entries are row for row the same, all three indexes (account and member, unique; location; member) and all three foreign keys (accounts cascade, locations nullify, users) are as before, and every `language` is null.
- `goes down while a sitting holds a language` — Given `language = 'ja'`, when it goes down, then the column is gone and the sitting and entries are kept.
- `runs twice without harm` — Given the column exists, when `up` runs again, then no error and one `language` column.
- `turns the migration's transaction off` — `described_class.disable_ddl_transaction` is true.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.1 (names and order)
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The sitting

### Task T2: The sitting holds a language

**Files:**
- Modify: `app/models/scanner/sitting.rb`, `spec/models/scanner/sitting_spec.rb`

**Interfaces:**
- Consumes: `Scanner::Sitting#language`.
- Produces: `Scanner::Sitting.choose!(account:, user:, condition:, location:, language:)`, each key optional, nil clears.

**Contract:** `CHOICES = %i[condition location language]`; the `ArgumentError` message names the three; a sitting is destroyed by `choose!` only with no condition, no place, no language and no kept entry; `pointless?` also needs `language.nil?`. The class and method comments say so. The model judges no language value; the controller does. `add!` is unchanged.

**Test cases:**
- Forced edit 2: the example "needs at least one of the two choices and no other key" now passes `colour: "red"` in place of `language: "en"` and is named "needs a choice and no other key".
- `opens a sitting holding a language` — Given none open, when `choose!(language: "ja")`, then a persisted sitting with `language "ja"`, no condition, no place (AC-1.2).
- `keeps the other choices` — Given condition and place, when `choose!(language: "ja")`, then all three are held; when `choose!(condition: nil)`, then the language stays.
- `deletes a sitting left with nothing` — Given a language and no kept entry, when `choose!(language: nil)`, then destroyed (AC-1.4).
- `keeps a sitting holding only a language` — Given only a language, when `drop_if_pointless!`, then false and the sitting remains (AC-1.5).
- `keeps each member's language their own` — Given two members of one household account, when one chooses `ja`, then the other's sitting is absent or unchanged (AC-1.7). Use `spec/support/household_helpers.rb`.
- `adds into a sitting with a language` — Given `language "ja"`, when `add!` with an English printing, then the copy is added: the model refuses nothing by language (decision 8).

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-1.5, AC-1.7
**Depends on:** Wave 1
**Wave:** 2

## Wave 3: "Set" and the destination sheet

### Task T3: Set a language

**Files:**
- Modify: `app/controllers/concerns/scanner_sitting.rb`, `app/controllers/scanner/sittings_controller.rb`, `app/views/scanners/_picker.html.erb`, `app/views/scanners/_destination_sheet.html.erb`, `app/views/scanners/_scanner.html.erb`
- Create: `spec/requests/scanner/sitting_language_spec.rb`

**Interfaces:**
- Consumes: `Scanner::Languages.of`, `choose!(language:)`.
- Produces: `ScannerSitting#scanner_languages -> Scanner::Languages` (memoized, `of(MTG::Reading::COLLECTIBLE_TYPE)`); `sitting_locals` gains `languages:`; the form's id `scanner_sitting_form`; `_picker` locals `(condition:, location_id:, language:, conditions:, languages:, choices:, focus: nil)`; `PATCH /scanner/sitting` takes `sitting[language]` and a top-level `shown`.

**Contract:**
- `_scanner` declares `languages:` in its strict locals and hands it to the destination sheet (`scanners/show` and measurement mode pass it through `**@sitting`). `_destination_sheet` hands `language: sitting&.language` and `languages:` to the picker; `picker_redraw` does the same.
- The picker renders, after Location and only when `languages.offer?(language)`, a `c-field` with `form.label :language, "Language"` and `form.select :language, options_for_select(languages.options(language), language.to_s)`.
- `params.expect(sitting: %i[condition location_id language])`. The update reads the sitting's language once, before the write and without `member_sitting` (which memoizes): `previous = Current.account.scanner_sitting(Current.user)&.language`.
- The language is judged after the condition and the location: `scanner_languages.allow?(value, current: previous)`, else `refuse(UNKNOWN_LANGUAGE)` with `UNKNOWN_LANGUAGE = "That language isn't in this catalog. Choose again."`; an empty value clears.
- `chosen_message` adds `scanner_languages.name(sitting.language)` after the condition when the sitting holds one.
- Comments that become false are corrected: the controller's header ("both values"), the comment above `chosen_message` ("neither choice") and `current_sitting`'s in the concern.
- A result is dropped when `params[:shown].present?` and the language after the write (nil for a destroyed or absent sitting) differs from `previous`: the answer adds `turbo_stream.update("scanner_result", "")` and `turbo_stream.update("status", "")`, and the sentence ends ` Scan the card again.`.

**Test cases:**

The catalog holds `en,de,ja` unless said (`create(:catalog_refresh_run, languages: "en,de,ja")`).

- `shows the field after Location` — Given a place, when GET `/scanner`, then `select#sitting_language` follows `select#sitting_location_id` with options "Not set" (selected), "English", "German", "Japanese" (AC-1.1).
- `opens a sitting in Japanese` — when PATCH `language=ja` with none open and a place, then the region says "Cards you scan now: condition not specified, Japanese, no location." and the sitting holds `ja` (AC-1.2); a later GET shows it selected (AC-1.3).
- `says nothing about a language not set` — when PATCH `condition=near_mint&language=`, then the sentence has no language words.
- `refuses an unknown or unheld language` — when PATCH `language=xx`, or `language=fr`, then 422, "That language isn't in this catalog. Choose again.", nothing written (AC-1.6).
- `says the condition's message first` — when PATCH `condition=nope&language=xx`, then the condition's sentence; `location_id=999999&language=xx`, then the location's.
- `clears the only choice` — Given a sitting holding only a language, when PATCH `language=`, then no sitting, the redrawn bar has no code and no Done (AC-1.4).
- `answers 400 with none of the three keys`.
- `has no field with one held language and none set`, and `none with no applied refresh` (AC-4.1).
- `accepts the sitting's dropped language sent back` — Given a sitting on `ja` and a newer applied run `en`, then GET shows "Japanese (not in the catalog)" selected (AC-4.2); PATCH `condition=near_mint&language=ja` answers 200 and keeps `ja` (AC-4.3); PATCH `language=` clears it and the field is gone (AC-4.5).
- `drops a shown result` — Given a sitting on `ja`, when PATCH `language=en&shown=1`, then streams empty `scanner_result` and `status` and the sentence ends "Scan the card again." (AC-3.3).
- `keeps the result when the language does not change` — PATCH `condition=near_mint&language=ja&shown=1` has no `scanner_result` stream (AC-3.4).
- `says nothing about scanning again with no result shown` — PATCH `language=en` without `shown`.
- `refuses a form drawn for the other collection` — unchanged behaviour: no write (use the drawn-for params as `spec/requests/scanner/drawn_for_spec.rb` does).

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.6, AC-3.3, AC-3.4, AC-4.1, AC-4.2, AC-4.3, AC-4.5
**Depends on:** Wave 2
**Wave:** 3

## Wave 4: The words around the sitting

### Task T4: Top bar, list sheet and after-add line

**Files:**
- Modify: `app/helpers/scanners_helper.rb`, `app/views/scanners/_sitting_bar.html.erb`, `app/views/scanners/_sitting.html.erb`, `app/views/scanners/_list_sheet.html.erb`, `app/views/scanners/_scanner.html.erb`, `app/controllers/concerns/scanner_sitting.rb` (`sitting_redraw`), `app/controllers/scanner/sittings/entries_controller.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/requests/scanner/sitting_language_spec.rb`
- Create: `spec/helpers/scanners_language_helper_spec.rb`

**Interfaces:**
- Consumes: `ScannerSitting#scanner_languages`, the `languages:` local of T3.
- Produces: `sitting_choices(sitting, conditions, languages = nil)`; `sitting_title(sitting, entries, conditions, languages = nil)`; `scanner_added(printing, finish, language = nil)`; `scanner_destination(sitting, conditions)` unchanged.

**Contract:**
- `sitting_choices` adds the language's name between the condition and the place: `languages&.name(code) || code.upcase`. The optional argument keeps today's callers and examples.
- `_sitting_bar` (locals gain `languages:`) keeps `c-scan__dest-text` as it is and, when the sitting has a language, adds after it `<span class="c-scan__dest-lang" aria-hidden="true">· JA</span><span class="c-sr">, Japanese</span>`. CSS: `.c-scan__dest-lang { flex:none; white-space:nowrap; }`.
- `_list_sheet` and `_sitting` take `languages:`; `sitting_redraw` passes it to `scanner_sitting`, `scanner_sitting_bar` and the title.
- `scanner_added` appends `, ‹name of printing.language›` when `language` is present and differs from `printing.language`; the name is `Scanner::Languages.of(printing.collectible_type).name(printing.language)`. The entries controller passes `entry.sitting.language`.
- The list's entry lines are unchanged.

**Test cases:**
- `ends the destination with the code, never cut` — Given a sitting `ja`, near mint, place "Blue binder", when GET, then `.c-scan__dest-text` is "Blue binder · NM", `.c-scan__dest-lang` is "· JA" with `aria-hidden`, and `.c-scan__dest .c-sr` reads ", Japanese" (AC-1.2, AC-1.9).
- `ends "No location · JA" with no place`.
- `names the language in the list's title and empty line` — "This sitting: 0 cards, Near mint, Japanese, in Blue binder" and "Cards you scan now: Near mint, Japanese, in Blue binder." (AC-1.3).
- `shows none of it with no language set` — the bar has no `.c-scan__dest-lang`, the title and line are today's (AC-5.1).
- `leaves the after-add line alone for a printing in the language` — Japanese sitting, add the Japanese printing, then "Added Lightning Bolt MOM · 123, foil" (AC-3.1).
- `names a different language after an add` — Japanese sitting, add the English printing, then the line ends ", English" (AC-3.2); English sitting, add the Japanese one, ends ", Japanese" (AC-3.5); a printing with no finish ends "… MOM · 123, English".
- `names nothing with no language set` — add the Japanese printing, then no language words (AC-5.1).

**Implements:** FR-3 | **Satisfies:** AC-1.2, AC-1.3, AC-1.9, AC-3.1, AC-3.2, AC-3.5, AC-5.1
**Depends on:** Wave 3
**Wave:** 4

## Wave 5: The language step

### Task T5: Printings and bands in the sitting's language

**Files:**
- Modify: `app/models/scanner/other_printings.rb`, `app/models/scanner/selection.rb`
- Create: `spec/models/scanner/selection_language_spec.rb`

**Interfaces:**
- Consumes: `Scanner::Languages.of(type)#name`.
- Produces:
  - `Scanner::OtherPrintings.new(identity:, set_code: nil, number: nil, artwork: nil, language: "en")`
  - `Scanner::OtherPrintings#offer(entry) -> [Catalog::Entry, :twin | :first | :none]`
  - `Scanner::Selection.for_reading(reading, key:, language: nil)`
  - `Scanner::Selection.for_card(..., language: nil, read: nil)`; readers `#language`, `#read`
  - `Scanner::Selection::Item#notes -> Array<String>` (default `[]`)

**Contract:**
- `offer(entry)`: `[entry, :twin]` when `entry` is itself one of the object's printings (so a retired one is not); else the first, in newest-first catalog order, of its printings with the same `catalog_set_id` and `number` (compared as stored) as `[it, :twin]`; else `[entries.first, :first]` (the grouped order, not the newest-first one); else `[entry, :none]`.
- The object sets `identity` on the printings it loads to the one it was given, so that `printings_params` costs no query per card.
- On `:none` with a retired `match`, `for_card` puts the first of today's row in its place, when there is one, before the other items are taken from that row (so `total` and `link_params` follow it), and the state becomes `:guess`: that printing never had the evidence.
- The headers of `OtherPrintings` ("English printings") and `Selection` are corrected.
- `for_reading` reads `reading.collector_line.language` only when `language` is given (today's doubles don't answer it), and hands `language` and `read` on.
- `for_card` with a language: `match` becomes `offer(match)`'s printing; the row is that language's printings, or, on `:none`, today's (`OtherPrintings` with no language argument). The state becomes `:guess` on `:first` and is otherwise the one given. The first item's band is the first that holds: `:none` => "No ‹Name› printing of this card."; `read` present and not the language => "Read as ‹Read›, not ‹Name›. Check before you add."; else `BANDS.fetch(state)`. Both new bands are `Band.new(:warning, :alert, …)`. With no language the code path is today's.
- A cards row maps each candidate's printing by `offer`, with `set`, `number` and the candidate's `artwork_id`; its state is `:guess` on `:first`; its band stays `:unsure`; its `notes` are "No ‹Name› printing of this card." on `:none` and "Read as ‹Read›, not ‹Name›." when the line read another language, each where it holds.
- `link_params` and `printings_params` include `read:` (`.compact` drops it when nil, which it is with no language).
- Names come from `Scanner::Languages.of(entry.collectible_type)`.

**Test cases:**

One card with `mom 123` in en and ja, `m10 146` in en and ja, `2x2 117` in en only; a candidate on the English `mom 123`.

- `offers the twin, the row in the language, the evidence's band` (AC-2.1): first is ja `mom 123`, items are the two Japanese, `total` 2, band "Matched by its collector line", state `:collector_line`.
- `offers the first in the language for a printing with no twin, as a guess` (AC-2.2): candidate on en `2x2 117`, three Japanese printings of which the newest is neither expected answer; with the collector line reading `m10`, first is exactly ja `m10 146`; with a shared artwork on the oldest, first is exactly that one; band "Printing not confirmed. Swipe to check.", state `:guess`.
- `keeps the evidence's state with no printing` — language `de`, candidate with collector-line evidence, line read with no language: the item's state is `:collector_line`, so it returns if German does.
- `never offers a retired printing as its own twin` — a Japanese `match` retired: `for_card` with `ja` puts first a searchable Japanese printing, or, with none, the first English one in state `:guess` (FR-2).
- `offers today's row with a warning for a card with no printing` (AC-2.3): language `de`, collector line read `en`; the row is the English three, band "No German printing of this card.".
- `warns when the line read another language` (AC-2.4, AC-2.7): read `en` with language `ja`; read `ja` with language `en`; read a language the catalog lacks (`fr`) warns too.
- `maps each possible card and notes what holds` (AC-2.5): unsure reading, one card with a Japanese printing and one without, line read `en`: codes, notes per item, band unchanged, `printings_params` carry the mapped `match`, `band` and `read`.
- `for_card applies the step to match` — match = English printing, `state: "collector_line"`, language `ja`: first is its twin, the state kept (AC-2.6).
- `is today's selection with no language` — for_reading without `language` equals the current row, order and band, `link_params` has no `:read`, the collector line's `language` is never asked (AC-5.1, AC-5.2).
- `takes the same statements for 2 and 25 printings` (AC-2.9) — count statements of `for_reading` with a card of 2 and of 25 Japanese printings; equal (use `spec/support/query_counting.rb`).

**Implements:** FR-2 | **Satisfies:** AC-2.1 to AC-2.5, AC-2.7, AC-2.9, AC-4.4, AC-5.2
**Depends on:** Wave 4
**Wave:** 5

## Wave 6: The pane

### Task T6: The reading, the frame and the panel

**Files:**
- Modify: `app/controllers/scanner/readings_controller.rb`, `app/controllers/scanner/printings_controller.rb`, `app/views/scanners/_panel.html.erb`, `app/views/scanners/_selection.html.erb`, `app/helpers/scanners_helper.rb` (`selection_tail`), `app/assets/stylesheets/wyrms_hoard/additions.css`
- Create: `spec/requests/scanner/selection_language_spec.rb`

**Interfaces:**
- Consumes: T5's signatures; `ScannerSitting#member_sitting`, `#scanner_languages`.
- Produces: `GET /scanner/printings` takes `read`; the selection renders `input[type=hidden][name=shown][form=scanner_sitting_form]`.

**Contract:**
- Both controllers include `ScannerSitting` and pass `language: member_sitting&.language`; the printings one passes `read: params[:read].to_s.presence_in(Catalog.collecting_for(MTG::Reading::COLLECTIBLE_TYPE).languages.keys)`. The sitting's language is never taken from the request. The frame's refusal for another collection is unchanged.
- `_selection` renders, inside the frame, `hidden_field_tag "shown", "1", form: "scanner_sitting_form", id: nil`.
- `_panel`, only while `selection.language`: the name heading gets `lang` (the entry's language's tag) when `display_name` differs from `name` and there is a tag; a second `c-tag` with `entry.language.upcase` follows the set number; each of `item.notes` is a `<p class="c-scanpane__note">` with the alert icon in the details block.
- `selection_tail` with `selection.language` ends the sentence with the printing's language name before the stop, then each note, space separated: "Printing 2 of 3: ‹name›, ‹set›, ‹SET · number›, Japanese." The more item's tail is unchanged.
- The details line can't hold a second tag at 360px (spec FR-3): with a language set its `p` also gets `c-scanpane__meta--language`, and nothing changes without it. CSS: `.c-scanpane__meta--language { flex-wrap:wrap; }`, so the position and "All printings" move to a second line rather than past the edge. With a language set the possible-cards line therefore wraps at 360px and 390px, about 30px more, and the pane's body scrolls a little on a short screen: a departure from spec 088 AC-5.2 that only a set language makes. The CSS comment above `.c-scanpane__meta--cards .c-scanpane__position` says so.
- The comment of `PrintingsController`'s parameters names `read`.
- CSS: `.c-scanpane__note { display:flex; align-items:flex-start; gap:var(--space-1); margin:0; font:400 14px/20px var(--font-sans); color:var(--ink); }` and `.c-scanpane__note svg { box-sizing:border-box; flex:none; width:16px; height:16px; margin-top:2px; }`.

**Test cases:**
- `answers a reading in the sitting's language` — Japanese sitting, POST a reading with "MOM • EN": the first panel has tags "MOM · 123" and "JA", the heading `lang="ja"`, the band "Read as English, not Japanese. Check before you add.", the tail ending ", Japanese." (AC-2.4, AC-2.8).
- `says a card has no printing` — German sitting: band "No German printing of this card.", English row (AC-2.3).
- `notes each possible card, and says it in its hidden sentence` — an unsure reading under `ja` (AC-2.5, AC-2.8).
- `the frame keeps the warnings` — follow "Show 20 more" and "All printings" addresses from the answer (with over 20 Japanese printings for the former): same first band; a non-twin item opens with "Printing not confirmed. Swipe to check." (AC-2.6).
- `takes the same statements for 2 and 25 printings` — POST a reading under `ja` for a card with 2 and with 25 Japanese printings, counted with `spec/support/query_counting.rb`: equal (AC-2.9).
- `the frame leaves out a retired printing` — after the Japanese printings are retired, the frame for the old `match` shows English under "No Japanese printing of this card." (AC-4.2).
- `ignores an unknown read and takes no language from the request` — `read=zz&language=en` on a Japanese sitting: no read warning, Japanese row.
- `offers English under a dropped language, and Japanese again when it returns` (AC-4.2, AC-4.4).
- `with no language set the answer is today's` — catalog `en,ja`, card with both, line with no language code: English printings only, today's band, one `c-tag` per panel, no `lang`, no `.c-scanpane__note`, no `read=` in any address, the tail as today (AC-5.1); line "MOM • JP": Japanese first, then English (AC-5.2).
- `carries the shown field` — the reading's answer and the frame hold `input[name=shown][form=scanner_sitting_form]`; the drawn-for refusal does not.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-2.1, AC-2.3 to AC-2.6, AC-2.8, AC-4.2, AC-4.4, AC-5.1, AC-5.2
**Depends on:** Wave 5
**Wave:** 6

## Wave 7: In the browser

### Task T7: System specs and screenshots

**Files:**
- Create: `spec/system/scanner_language_spec.rb`, `docs/specs/163-sitting-language/verification.md`, `docs/specs/163-sitting-language/screenshots/` (PNG)

**Interfaces:**
- Consumes: the whole feature; `spec/support/scanner_helpers.rb` (`show_synthetic_card`, `open_destination`, `open_scanner_frame`).
- Produces: evidence for FR-3.

**Test cases:**

A card with a Japanese and an English `mom 123`, catalog `en,ja`, name index rebuilt.

- `sets a language and adds a printing in it` — open the destination sheet, choose "Japanese", "Set"; top bar shows "· JA"; close; show a synthetic card with "MOM • JP"; Capture; tap the foil add; then the lot is the Japanese entry, the after-add line has no language words, the list shows the copy (AC-1.2, AC-3.1).
- `drops the result when the language changes` — capture under Japanese, open the sheet, choose "English", "Set": no `.c-scan--result`, `canvas.c-scan__frozen[hidden]`, the main button reads "Capture", the sheet's region ends "Scan the card again.", no lot (AC-3.3).
- `keeps the result when only the condition changes` (AC-3.4).
- `adds the printing on the button after a change elsewhere` — capture under Japanese, set the sitting to `en` in the test, tap add: the Japanese copy, the line ends ", Japanese" (AC-3.5).
- `keeps the code whole at 360px` — long place name, condition and Japanese; in a 360px frame `.c-scan__dest-lang` lies wholly inside `.c-scan__dest` and the document's `scrollWidth <= clientWidth` (AC-1.8).
- `keeps the pane and the sheet inside 360px` — in a 360 × 640 frame, with a catalog holding `zhs`, a long set code and number and more than 9 printings: `.c-scanpane__body` has `scrollWidth <= clientWidth` for a printings row and for a possible-cards row whose panel has both notes, and so has the open destination sheet with the field (FR-3). The document's width cannot show this, since the pane scrolls inside itself. For the possible cards, the add buttons are also in view once the body is scrolled to its end, as `spec/system/scanner_selection_spec.rb` asserts for the not-sure pane.
- Screenshots at 360px, light and dark, set with `data-theme`: the destination sheet with the field, the top bar with "JA", a result with a note. Follow the project's screenshot workflow (narrow frame; pause 0.6s after a theme switch). The script that takes them is temporary and not committed.

**Implements:** FR-3 | **Satisfies:** AC-1.2, AC-1.8, AC-3.1, AC-3.3, AC-3.4, AC-3.5
**Depends on:** Wave 6
**Wave:** 7

## Wave 8: Documents

### Task T8: Area doc, design system and project notes

**Files:**
- Modify: `docs/architecture/scanner.md`, `docs/design-system/components/Scanner.md`, `docs/design-system/components/StatusBand.md`, `CLAUDE.md` (the card scanner bullet, one sentence), `docs/specs/README.md` (the 163 row, if the implementation changed its supersessions)

**Interfaces:**
- Consumes: the shipped behaviour of T1 to T7.
- Produces: nothing.

**Contract:** the area doc gains the sitting's language, the held languages, the language step, the bands' order, "Set"'s drop and `shown`, the `read` param, the constant rows (`LANGUAGE_TABLE` in place of the parser's own list) and the pre-#55 limit and #54 note (spec decisions 1, 2), each with its source; the design docs gain the field, the top bar code, the two bands, the panel tag and note, the possible-cards line that wraps while a language is set, and `c-scan__dest-lang` and `c-scanpane__note`. No root file changes. No RSpec checks these documents; they are verified by reading.

**Test cases:**
- `documents read true` — Given the diff of T1 to T6, when each statement added is compared with the code, then each matches; `bin/ci checks` passes.

**Implements:** FR-3 | **Satisfies:** none (documentation rule)
**Depends on:** Wave 7
**Wave:** 8

## Wave 9: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 9

- `bin/ci` with a system-suite slot: 0 failures.
- AC-5.3: `git diff origin/main --stat -- spec` lists new files, and among existing ones only `spec/scanner_sitting_core_spec.rb`, `spec/models/scanner/sitting_spec.rb` and `spec/support/other_collecting.rb`, each diff being the edit named in T1 or T2 plus added examples.
- Each acceptance criterion checked against its test in `verification.md`.
- `db/schema.rb`: spec 162's branch also adds a migration, so the version line may conflict when `main` moves; keep the later version and both columns.
