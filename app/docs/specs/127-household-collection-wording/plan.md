# Implementation Plan: One Voice Inside the Household Collection

**Goal:** every sentence of the household collection names it, the own collection reads as before, and the release hold is lifted.
**Spec:** docs/specs/127-household-collection-wording/spec.md
**Words:** docs/specs/123-household-shared-collection/spec.md, decision 14 (read it for every task)
**Created:** 2026-12-25

## Global Constraints

- Read spec 127 decisions 1 to 7 and spec 123 decision 14's table before writing a sentence. Copy the words from them exactly: straight apostrophes, curly double quotes around names.
- "change any sentence shown in an own collection, to a visitor, or by a controller that acts on no collection" is a Must not. No existing expectation of an own-collection sentence is edited. An existing expectation may change only where the example's session is in the household collection.
- "A model's sentence is chosen by its record's account, or by an account it is given; a model never asks the request." With no account, the own reading.
- A sentence's two readings have one definition where it is used in more than one place.
- No route, parameter, status, schema or export change. No new gem.
- Code documentation: `.claude/rules/code-documentation.md`; a new public method has a summary.
- Tests first: see each new example fail before the change that passes it.
- Suite: one test run at a time. A task runs its own spec files and the ones that cover the files it edits. `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and `bin/ci checks` at T7, both exit 0, 0 failures. Never `bin/ci` or all of `spec/system/`.

## Review Focus

1. **An own-collection sentence changes by accident.** Pinned in T1: "leaves the card page's words in the own collection", and by the unchanged existing suite at T7.
2. **An admin or household line gains "in the household collection".** Pinned in T5: "leaves the admin's lines as they are in a household collection session".
3. **A model's sentence follows the request, not the record.** Pinned in T5: "names the household for a household account with no request".
4. **A visitor's page raises, with no account.** Pinned in T1: "renders the open catalog's card page for a visitor".
5. **The sitting's end takes the other collection's words after a switch.** Pinned in T3: "keeps the sitting's words when the session switches before the scanner page".

## Wave 0: Contracts and Stubs

### Task T0: The seam and the two standing checks

**Implements:** FR-1, FR-2
**Files:**
- Create: `app/helpers/collection_words_helper.rb`, `spec/helpers/collection_words_helper_spec.rb`, `spec/support/collection_pages.rb`, `spec/requests/household_wording_spec.rb`, `spec/requests/household_result_lines_spec.rb`
- Modify: `spec/requests/drawn_for_forms_spec.rb` (moves its helpers to the support module; its examples don't change and still pass)

**Interfaces:**
- Consumes: `Current.account`, `HouseholdHelpers`.
- Produces: the helper below (controllers call it as `helpers.by_collection`), and `CollectionPagesHelpers`, holding what the drawn-for crawl has today under the same names (`fill`, `pages`, `work_in`, `select_everything`, `number_line`, `printing`, `pages_after_a_write`, `write_routes`). The three specs `include` it by name, not through `config.include` (other specs define `printing` and `number_line` of their own).

**Test cases:**
- `gives the household reading in a household collection session` — Given a session in the household collection, when `by_collection("a", "b")`, then "b".
- `gives the own reading in the own collection and to a visitor` — then "a", and `in_household_collection` is "".
- `says you or my nowhere in the household collection but in a listed sentence` — spec AC-4.1: every page of `pages` and `pages_after_a_write`, for a household of two and a household of one that has a household collection. Judged: the text of the body without `script`, `style` and `.c-scope`; every `aria-label`, `placeholder`, `title` and `alt` attribute; the `value` of submit and button inputs; and `<title>`. The allowed sentences are a constant in the spec, patterns where a sentence holds a number or a price, each with a comment giving its reason (spec decisions 4 and 5); the comment also says that the sentences the page's scripts write aren't reached and all fall under decision 4. A failure names the page and the sentence. The fill data holds none of "you", "your", "yours", "my", oracle text included.
- `names the household collection on every result line` — spec AC-2.3: a table `"controller#action" => lambda` that performs the write in the household collection and returns the line; each line includes "household collection", "household wishlist" or "the household wish for" (spec 123 decision 14, "Wish results": "Saved the household wish for X.", to which nothing is added), or is exactly "The household now wants N.". `NOT_A_RESULT` maps the other routes to a reason: selections (3 controllers), `collections/import_previews#create`, `collections/number_entries/endings#create`, `scanner/readings#create`, `scanner/sittings#update` and `scanner/sittings/entries#create` (the two running lines, decision 5).
- `has every write route of a collection in the table or the list` — `write_routes - table.keys - NOT_A_RESULT.keys` is empty.
- `sweeps every page of a collection` — spec AC-4.1's "a new page fails this": every GET route of a controller that acts on a collection (asked with `.try(:acts_on_collection?)`, since the health check has no such method) is recognised from some path of `pages`, but for a list with reasons (the root redirect, the export download, the art index, the OCR assets, the measurement page).

**Keeping commits green:** both checks carry a `NOT_YET` map to the task that will fix each entry, keyed by sentence in the sweep (never by page: one page holds several tasks' sentences) and by route in the table. A task removes its entries as it goes, and each check fails on an entry that no longer matches anything. T5 ends with both maps empty and deleted.

**Depends on:** nothing
**Wave:** 0

```ruby
# Which of a sentence's two readings a page or a result line says: the household collection's when the request works in it,
# else the own one, which a visitor gets too (spec 127 FR-1). Only pages and writes of a collection use it; a model
# chooses by its record's account instead (decision 6).
module CollectionWordsHelper
  # @param own [String] what an own collection, and a visitor, reads
  # @param household [String] what the household collection reads
  # @return [String]
  def by_collection(own, household) = Current.account&.shared? ? household : own

  # The words a result line that names no collection gains (decision 3).
  #
  # @return [String] " in the household collection", or ""
  def in_household_collection = by_collection("", " in the household collection")
end
```

A sentence said in more than one place gets one definition, added to this module by the first task that touches it, with a summary and a helper-spec example for both readings. Each task names its own under Produces.

The helper spec makes its own `Session` and sets `Current.session` (`sign_in_as` is for requests). Run the two new request specs with `NOT_YET` empty first and confirm they FAIL, naming today's sentences; then fill `NOT_YET` so they pass. Commit: `test(127): add the wording seam and the two standing checks`.

## Wave 1: Pages and lines, one task after another (one test database)

Each task also turns its rows of the two standing checks green, adds its sentences that stay to the allowed list with their reason, and adds examples in a household collection session for what the checks don't reach (empty states, 422 redraws, refusals).

### Task T1: Collection, card and wishlist pages

**Files:**
- Modify: `app/views/collections/{show,_filter_bar,_bulk,_no_match}.html.erb`, `app/views/catalog/entries/{_copies,_decks,_wish_line}.html.erb`, `app/views/wishes/{index,_row,edit}.html.erb`, `app/views/wishes/removals/new.html.erb`, `app/views/wish_additions/new.html.erb`, `app/helpers/collection_words_helper.rb`, `spec/helpers/collection_words_helper_spec.rb`
- Test: `spec/requests/household_wording_pages_spec.rb` (create)

**Interfaces:** Consumes: `by_collection(own, household)`. Produces: `collection_search_label -> String`.

**Test cases:**
- `names the household in the empty and no-match sentences and the search fields` — the five no-match sentences, the empty collection, placeholder and accessible name, bulk mode.
- `names the household on a card page with and without copies, decks and a wish`.
- `names the household on the wishlist and its wish pages, titles among them`.
- `leaves the card page's words in the own collection` — a member of a household, in their own.
- `renders the open catalog's card page for a visitor` — tagged `:public_catalog`.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-3.1, AC-3.2
**Depends on:** T0
**Wave:** 1

### Task T2: Moves, removals, Add to deck and proxies

**Files:**
- Modify: `app/views/lots/{moves,removals}/new.html.erb`, `app/views/locations/removals/new.html.erb`, `app/views/collections/bulk_removals/new.html.erb`, `app/views/decks/proxies/{choose.html.erb,removals/new.html.erb,replacements/new.html.erb}`, `app/views/deck_additions/new.html.erb`, `app/helpers/{decks_helper,deck_additions_helper}.rb`, `app/models/deck/addition.rb`, `app/models/lot/bulk_move.rb`, `app/controllers/collections/moves_controller.rb`
- Test: `spec/requests/household_wording_pages_spec.rb`

**Interfaces:**
- Consumes: `by_collection`.
- Produces: `Lot::BulkMove.no_locations_message(account) -> String`; `Lot::BulkMove::NO_LOCATIONS` stays the own reading, `HOUSEHOLD_NO_LOCATIONS` the other. The same shape (`X`, `HOUSEHOLD_X`, `x_message(account)`) for every frozen sentence a later task splits; the Move copies page says this one too, not its own literal. `Deck::Addition.no_free_copy_message(name, account) -> String`, for the model's error and the Use page.

**Test cases:**
- `says the household collection has no locations or decks yet` — Move copies, the bulk move's alert, Add to deck.
- `names the household in the five removal confirmations` — lot, selection, deck, location (both its sentences), proxy.
- `says Use a household copy and Household copies` — the deck's row menu (one and two finishes), the Use page's title, heading and empty sentence, the choose page, "My copies (…)", and the refusal of a use with no free copy.

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-1.5, AC-2.2
**Depends on:** T1
**Wave:** 1

### Task T3: Add by number and the scanner

**Files:**
- Modify: `app/views/collections/number_entries/_line.html.erb`, `app/controllers/collections/number_entries/{lines_controller,lines/undos_controller}.rb`, `app/controllers/concerns/number_entry_page.rb`, `app/models/number_entry/line_form.rb`, `app/models/location.rb` (the gone sentence only), `app/views/scanners/_sitting_entry.html.erb`, `app/views/scanner/sittings/endings/new.html.erb`, `app/controllers/scanner/sittings/{endings_controller,entries_controller,entries/undos_controller}.rb`, `app/controllers/scanner/sittings_controller.rb`, `app/controllers/scanners_controller.rb`, `app/helpers/collection_words_helper.rb`, `spec/helpers/collection_words_helper_spec.rb`
- Test: `spec/requests/household_wording_entry_spec.rb` (create); `spec/requests/household_privacy_spec.rb` (its gone-location sentence, in the loop's household run only)

**Interfaces:**
- Consumes: `by_collection`, `in_household_collection`.
- Produces: `now_wants(quantity) -> String` ("You now want N." / "The household now wants N.", the number delimited), `changed_in_collection -> String`, and `Location.gone_message(account) -> String` ("That location isn't one of yours any more. Choose again." / "That location isn't one of the household collection's any more. Choose again."), the one definition for `LineForm` and `SittingsController`; `Scanner::SittingsController::GONE` stays the own reading. The endings controller puts the whole sentence in `flash[:sitting_summary]`; `ScannersController` shows it and words the link by the collection it opens.

**Test cases:**
- `names the household on number-entry lines, their Undo names and Changed tags` — both destinations.
- `names the household in the number-entry result, Undo and refusal lines` — the placed and unplaced add, the wish add with "The household now wants N.", both Undos (the collection's, "Undid 2 × X in the household collection.", names no collection today), both changed refusals, "can't go on the household wishlist".
- `names the household on the scanner's changed entry, end page, replay refusals and Undo` — the two running lines stay as they are.
- `keeps the sitting's words when the session switches before the scanner page` — end in the household collection, switch, open the scanner: the summary names the household; the link says "Open your collection".
- `says a gone location in the household's words` — Set and a number-entry line.

**Implements:** FR-1 | **Satisfies:** AC-1.6, AC-2.1, AC-2.2
**Depends on:** T2
**Wave:** 1

### Task T4: Import, preview and prices

**Files:**
- Modify: `app/views/collections/import_previews/{new,show,_apply,_wishes,_decks,_locations}.html.erb`, `app/views/collections/imports/failed.html.erb`, `app/helpers/import_previews_helper.rb`, `app/controllers/collections/imports_controller.rb`, `app/models/collection_import.rb`, `app/views/currencies/edit.html.erb`, `app/controllers/currencies_controller.rb`, `app/helpers/collection_words_helper.rb`, `spec/helpers/collection_words_helper_spec.rb`
- Test: `spec/requests/household_wording_import_spec.rb` (create)

**Interfaces:** Consumes: `by_collection`; the reader's account. Produces: `back_to_collection_label -> String`.

**Test cases:**
- `names the household on the import page and each kind of preview` — changes lots; older than locations, decks, proxies and wishes; a person's own file; nothing to change; a taken deck name; too many places with decks.
- `keeps the own words for a household's file previewed in the own collection`.
- `names the household when an apply fails and when it succeeds` — "Imported into the household collection: …"; the own line unchanged.
- `names the household on the currency page and its result` — "Prices in the household collection are now shown in EUR."

**Implements:** FR-1 | **Satisfies:** AC-1.7, AC-2.1, AC-2.2, AC-3.1
**Depends on:** T3
**Wave:** 1

### Task T5: The other result and refusal lines

**Files:**
- Modify: `app/controllers/{lots,wishes,wish_additions,locations,decks,deck_additions}_controller.rb`, `app/controllers/catalog/quick_adds_controller.rb`, `app/controllers/wishes/{acquisitions_controller,acquisitions/undos_controller}.rb`, `app/controllers/collections/{condition_changes,moves,bulk_removals,selections}_controller.rb`, `app/controllers/collections/bulk_removals/undos_controller.rb`, `app/controllers/lots/moves_controller.rb`, `app/controllers/decks/{formats,proxies}_controller.rb`, `app/controllers/decks/proxies/{copies,replacements}_controller.rb`, `app/controllers/scanner/sittings/entries_controller.rb` (the full lot), `app/helpers/{collections_helper,decks_helper}.rb` (`format_changed_message` is in the second: the words go before its second sentence), `app/models/{location,lot,wish,bulk_selection}.rb`, `app/models/lot/bulk_move.rb`, `app/helpers/collection_words_helper.rb`
- Test: `spec/requests/household_result_lines_spec.rb`, `spec/requests/household_wording_spec.rb`, `spec/helpers/collection_words_helper_spec.rb`, `spec/models/household_wording_spec.rb` (create)

**Interfaces:**
- Consumes: `by_collection`, `in_household_collection`, `now_wants(quantity)`, the `x_message(account)` shape.
- Produces: `full_lot_message -> String` over `Catalog::QuickAddsController::FULL_LOT` and its `HOUSEHOLD_FULL_LOT`; `Location.full_message(account)`, `Location.taken_message(name, account)`, `BulkSelection.none_left_message(account)`, each `-> String`, `account` may be nil; `Lot::BulkMove::NoLotsLeft.new(account)` takes its sentence from `BulkSelection.none_left_message(account)`.

**Test cases:**
- `names the household on every result line` — the table of T0, complete, with the second branch of a route where it says something else: a lot added with and without a place, a wish saved and merged, proxies and copies from Add to deck, Got it placed, unplaced and done.
- `raises each refusal in the household's words` — full lot (quick add and the scanner), nothing left selected, "already has a location called", "isn't one of the household collection's locations", "The household already wants N.", the 500 limit.
- `leaves "already Commander" as it is`.
- `names the household for a household account with no request` — model messages for a shared account, a personal one and nil, with `Current` unset.
- `leaves the admin's lines as they are in a household collection session` — "Added Ada." and "Saved.".

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-3.1, AC-3.3
**Depends on:** T4
**Wave:** 1

## Wave 2: Documents

### Task T6: Documents and the release hold

**Files:**
- Modify: `docs/architecture/{tenancy-and-accounts,collection-and-lots,data-portability,scanner}.md`, `docs/design-system/README.md` and the pages of `docs/design-system/components/` that quote a changed sentence, `docs/releasing.md`, `docs/specs/README.md` (rows 113, 123 and 127 carry the supersessions already: check them)

**Interfaces:** Consumes: the sentences the code says after T5. Produces: nothing.

**Test cases:** none (documents are verified by reading, `.claude/rules/testing.md`): the hold paragraph is gone (AC-5.1); the accepted limit on "your" in tenancy-and-accounts is gone; the words' home says decision 3's two lines and decision 5's exception; no document quotes a sentence the code no longer says in the household collection without its second reading (AC-5.2). Distillation logs and the rows' status are `distill-feature`'s, at the end.

**Implements:** FR-1 | **Satisfies:** AC-5.1, AC-5.2
**Depends on:** T5
**Wave:** 2

## Wave 3: Integration Verification

### Task T7: The 360px check and the whole suite

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** all earlier waves
**Wave:** 3
**Files:**
- Test: `spec/system/household_wording_phone_spec.rb` (create)

**Interfaces:** Consumes: nothing new. Produces: nothing.

**Test cases:**
- `keeps the household's longer words inside 360px` — spec AC-4.2: bulk mode, a card page, the wishlist with a wish, a deck page with a proxy, a wish-list line of Add by number, the scanner after an Undo: no sideways scroll, no changed control or line clipped (use the frame technique and helpers the other phone-width system specs use).

- Run `bin/rspec spec/system/household_wording_phone_spec.rb`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` and `bin/ci checks`.
- Check `git diff origin/main -- spec` for an edited own-collection expectation: there is none. The one expected edit of an old example is `household_privacy_spec.rb`'s household run.
- Check every acceptance criterion against evidence and record it in `verification.md`.
- Commit: `test(127): check the household's words at phone width`.
