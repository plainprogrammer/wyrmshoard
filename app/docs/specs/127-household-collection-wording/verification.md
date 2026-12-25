# Verification: One Voice Inside the Household Collection (spec 127)

Run on 2026-12-25 on the development Mac, from `app/`, on the branch `127-household-collection-wording` with T0 to T6
committed (up to 6075a6cb) and T7's two spec changes in the tree.

## Commands

| Command | Result |
|---|---|
| `bin/rspec spec/system/household_wording_phone_spec.rb` | 1 example, 0 failures |
| `bin/rspec spec/system/household_wording_phone_spec.rb spec/requests/household_wording_spec.rb` | 5 examples, 0 failures |
| `bin/rspec` of the new system spec with `spec/system/collection_switch_spec.rb`, `design_system_households_spec.rb` and `scanner_household_spec.rb` | 39 examples, 0 failures |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | exit 0; 6,524 examples (3,312 and 3,212), 0 failures, 1 pending (`Prices::ProcessMemory`, which needs Linux) |
| `bin/ci checks` | exit 0; RuboCop 1,144 files, no offenses; YARD, the comment ratchet, Brakeman (0 warnings), bundler-audit, importmap audit, licences and the old-name check passed |

The whole system suite wasn't run here: `bin/ci fast` leaves `spec/system/` out. GitHub runs it on the pull request.

## The phone-width spec

Its first runs failed on the search field's placeholder and on three mistakes of the spec's own (a menu label's capital,
a line that a first add doesn't say, and its setup), which were fixed in the spec. The placeholder: in a frame 360px wide
*including* its classic scrollbar (a 345px layout on this Mac), "Search the household collection" is 215.4px wide in a
214px field, so its end is cut by about a pixel. AC-4.2 asks for a 360px viewport, which the spec now opens with
`open_in_viewport_frame` (the way a phone of that width lays out); there the words fit. No layout was changed. A
desktop window that narrow with a classic scrollbar would cut that last pixel.

That it can fail: with a temporary rule in `additions.css` making the changed lines 520px wide and unwrapped, it
reported 16 failures, naming cut lines on every surface it opens (bulk mode, both card pages, the wishlist, the deck's
row menu, Add by number and the scanner). The rule was removed and the stylesheet is as committed.

## After the final review

The fixes of the review's findings, on top of 5fd586f4.

- **The sweep draws more states** (`requests/household_wording_spec.rb`): the empty collection, wishlist, decks and
  locations pages, an empty scanner sitting with a condition set, a wish within its limit, and a changed number-entry
  line and scanner entry. Each asserts that its state was drawn. A wish in `support/collection_pages.rb` now has a limit,
  and its card a market price with a finished refresh. A wish's price items are spans with no full stop between them, so
  the sweep reads each as its own run. Before the three sentences were listed, both sweep examples failed on "Cards you
  scan now: Near mint.", "You'd pay $3.00" and "At or under your price". All three are kept by decisions 4 and 5 and are
  now listed with those reasons. No other sentence turned up.
- **One definition of each pair** (FR-1): `CollectionWordsHelper#collection_words`, `#wishlist_words` and
  `#use_copy_label`, with helper examples, used by the helper, the controllers and the views that wrote a pair out. No
  shown sentence changes. A model keeps its own, by its record's account (decision 6): `NumberEntry::LineForm`'s wishlist
  and `Lot`'s location. Constant pairs and whole sentences that differ elsewhere stay.
- **A sitting ended just before an upgrade** left its count in the flash, which the scanner showed as a bare "3". It now
  reads "Added 3 cards in this sitting.", the sentence of the release before. The example writes that flash into the
  session cookie, and failed with "3" before the fix.
- **Got it's Undo, the write raising:** two examples in `household_result_lines_spec.rb`, both by request with nothing
  stubbed: the wish would pass 9,999 (the wish's own sentence, in the household's words), and the lot no longer saves
  because its printing lost the finish (the changed sentence; the lot keeps its copies).
- **Text only:** rows 113 and 123 of `docs/specs/README.md` in the "Superseded by" column's shape, `Deck::Creation`'s
  comment (the refusal is `Location.full_message(account)`), and one example's name, which claimed titles it didn't check.

| Command | Result |
|---|---|
| `bin/rspec` of the wording, drawn-for, result-line, helper and model wording specs | 174 examples, 0 failures |
| `bin/rspec` of 17 system specs of the edited views, the phone-width one among them | 114 examples, 0 failures |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | exit 0; 6,530 examples (3,317 and 3,213), 0 failures, 1 pending (`Prices::ProcessMemory`, which needs Linux) |
| `bin/ci checks` | exit 0; RuboCop 1,144 files, no offenses; YARD, the comment ratchet, Brakeman (0 warnings), bundler-audit, importmap audit, licences and the old-name check passed |

## Acceptance criteria

Spec files are under `spec/`. "Pages", "entry", "import" and "result lines" are `requests/household_wording_pages_spec.rb`,
`household_wording_entry_spec.rb`, `household_wording_import_spec.rb` and `household_result_lines_spec.rb`; all ran in
`bin/ci fast`.

| Criterion | Evidence |
|---|---|
| AC-1.1 | Pages: "names the household in the empty and no-match sentences and the search fields (AC-1.1)" (the empty page, the five no-match sentences in both modes, the field's placeholder and name) |
| AC-1.2 | Pages: "names the household on a card page with and without copies, decks and a wish (AC-1.2)" |
| AC-1.3 | Pages: "names the household in the empty wishlist and a wish row's counts (AC-1.3)" and "names the household on the wish pages, titles among them (AC-1.3)" |
| AC-1.4 | Pages: "says the household collection has no locations or decks yet (AC-1.4)" (the bulk move's alert among them), "names the household in the removal confirmations of a lot and a selection" and "… of a deck, a location and a proxy"; the no-free-copy sentence is in the two AC-1.5 examples below |
| AC-1.5 | Pages: "says Use a household copy on a deck's row menu …", "says Use a household copy on its page and that the household doesn't have a proxy's card" (the no-free-copy page and the choose-a-printing form) and "says Household copies on Add to deck, and refuses a use with no free copy". The Use a household copy page *with* a free copy and the proxy's other forms are opened by the sweep (`requests/household_wording_spec.rb`), which shows they say no "you" or "my", not their exact words |
| AC-1.6 | Entry: "names the household on number-entry lines, their Undo names and Changed tags", "… on the scanner's changed entry and its refusals", "… on the sitting's end page and summary" |
| AC-1.7 | Import: the five examples of "the import page and its previews (AC-1.7)", "names the household when it fails and when it succeeds" (the failed apply) and "names the household on the currency page and its result" |
| AC-2.1 | Result lines: the 33 "of …" examples under "names the household collection on every result line (AC-2.3)" and the examples under "names the household on a route's other lines (AC-2.1)"; entry and import for number entry, the scanner and the apply |
| AC-2.2 | Result lines: "raises each refusal in the household's words (AC-2.2)" and the changed Got it Undo; pages (no locations, no free copy); entry (number entry's and the scanner's refusals, a gone location); import (a taken deck name, too many places and decks); `models/household_wording_spec.rb` (each model's sentence by account, `isn't one of the household collection's locations` among them) |
| AC-2.3 | Result lines: the table and "has every write route of a collection in the table or the list" |
| AC-3.1 | Shown in part by examples: pages "leaves the card page's words …" and "leaves the words of moving, removing and proxies in the own collection", import "keeps the own words for a household's file previewed in the own collection" and "keeps the own line in the own collection", the own readings in `helpers/collection_words_helper_spec.rb` and `models/household_wording_spec.rb`. The existing specs pass with no own-collection expectation edited (`git diff origin/main -- spec`: the one edit is the household run of `household_privacy_spec.rb`; `drawn_for_forms_spec.rb`'s helpers moved to `support/collection_pages.rb`). No spec compares every sentence: the rest rests on reading the diff of `app/`, where each own reading is the old text. Existing system specs of the own collection were not run here |
| AC-3.2 | Pages: "renders the open catalog's card page for a visitor (AC-3.2)", and the helper's and models' own reading with no account. The card search and the printings page have no new example; their templates are not in the branch's diff, and the existing open-catalog specs pass in `bin/ci fast` |
| AC-3.3 | `requests/household_wording_spec.rb`: "leaves the admin's lines as they are in a household collection session (AC-3.3)" |
| AC-4.1 | `requests/household_wording_spec.rb`: the sweep in a household of two and in a household of one, and "sweeps every page of a collection" (a new page fails it); the states added after the final review are below. Its limit is FR-2's: it doesn't reach a new refusal, field error, scanner stream or a second sentence of a listed route, nor the sentences scripts write |
| AC-4.2 | `system/household_wording_phone_spec.rb`, headless Firefox at a 360px viewport, light theme. Not tried on a real phone |
| AC-5.1 | `docs/releasing.md` read: it holds no release hold; the paragraph was removed in 6075a6cb |
| AC-5.2 | Read in 6075a6cb: the area docs (`tenancy-and-accounts.md`, `collection-and-lots.md`, `data-portability.md`, `scanner.md`, and two quotations in `catalog-core.md`), `docs/design-system/README.md` and the component pages that quote a changed sentence, and `docs/releasing.md`. `docs/specs/README.md` already carries the supersessions both ways (rows 113, 123 and 127); row 127's status is left for the distillation step. A reading, not a mechanical search of every quotation |

## Implementation review

**SPEC-ALIGNED.** A read-only review on Opus, high effort, 2026-12-25, of head `5fd586f4` against merge base `0fb3500e`. It ran no tests and no coverage command; it read the diff, the code and the specs. No Blocking finding.

| Finding | What it was | Disposition |
|---|---|---|
| Major 1 | The sweep drew no market price, empty sitting, changed line or entry, or empty state, so AC-4.1 was weaker than recorded | Fixed in `d1a5a5d0`: the data and pages were added. It turned up three sentences, all kept by decisions 4 and 5 and now listed with their reasons |
| Minor 1 | Rows 113 and 123 of the specs index wrote the supersession the wrong way round | Fixed in `aaec7267` |
| Minor 2 | Some pairs of readings were written out more than once (FR-1) | Fixed in `d1a5a5d0`. `NumberEntry::LineForm` and `Lot`'s location error keep their own: a model chooses by its record's account (decision 6) |
| Minor 3 | `Deck::Creation`'s comment named `Location::FULL` | Fixed in `d1a5a5d0` |
| Minor 4 | A sitting ended just before an upgrade would show a bare number | Fixed in `d1a5a5d0`, with an example |
| Minor 5 | An example's name claimed titles it didn't check | Fixed in `d1a5a5d0` |

The fixes were not reviewed again: one review and one fix pass. Left for the maintainer: the placeholder "Search the household collection" is cut by about a pixel in a 360px window that also draws a classic scrollbar (a narrow desktop window); at a 360px viewport, which AC-4.2 names, it fits.

## Distillation

2026-12-25: into the tenancy and accounts, collection and lots, data portability, scanner and catalog core area docs and the design system; the spec is marked frozen and its plan is owed a retirement after the merge.
