# Verification: 142 Borrow Copies From the Household's Collection

**Spec:** [spec.md](spec.md) v0.2.6. **Plan:** [plan.md](plan.md).

## Criteria and the examples that show them

Paths are under `spec/`. Each row names the examples' file and what they say; the file may hold more for the same criterion.

| Criterion | Examples |
|---|---|
| AC-1.1 to AC-1.2 | `requests/borrow_spec.rb`, "the choice": the free copies and their places after My copies; absent with no free copy, in a household session, and while households don't show |
| AC-1.3 | `requests/borrow_spec.rb`, "takes in take order, the shown printing first, and says so"; `models/deck/addition_spec.rb`, "borrows inside the crossing, into a loan for the zone" |
| AC-1.4 | `requests/borrow_spec.rb`, "refusals": 0, 4 and x; none left; the second borrow of the last copy |
| AC-1.5 | `models/loan/borrowing_spec.rb`, "adds to the matching loan, one borrowed lot holding the sum" |
| AC-1.6 | `models/loan/borrowing_spec.rb`, "the cap"; `requests/borrow_spec.rb`, "answers 422 with the cap's sentence past 9,999 borrowed of one identity" |
| AC-2.1 | `requests/deck_proxy_borrowings_spec.rb`, "the row menu" |
| AC-2.2 | `requests/deck_proxy_borrowings_spec.rb`, "the page" |
| AC-2.3, AC-2.4 | `requests/deck_proxy_borrowings_spec.rb`, "using the copies"; `models/deck/proxy/borrow_copies_spec.rb` |
| AC-3.1, AC-3.3 | `requests/borrowed_deck_views_spec.rb`, "the deck page"; `system/deck_page_spec.rb`, "with borrowed copies" |
| AC-3.2 | `requests/borrowed_deck_views_spec.rb`, "the Decks page" |
| AC-3.4 | `models/catalog/deck_checks_spec.rb`, "borrowed copies"; `requests/borrowed_deck_views_spec.rb`, "Check deck" |
| AC-3.5 | `requests/borrowed_deck_views_spec.rb`, "the own card page" |
| AC-3.6 | `requests/borrowed_deck_views_spec.rb`, "the borrower's own collection" |
| AC-4.1 | `requests/borrowed_household_views_spec.rb`, "the table and the card page" |
| AC-4.2 | `requests/borrowed_household_views_spec.rb`, "the card page's stats"; `requests/borrowed_lot_closed_spec.rb`, "keeps the borrowed copies out of Add to deck's free count" |
| AC-4.3 | `requests/borrowed_lot_closed_spec.rb`, "its row menus" and "by hand" |
| AC-4.4 | `requests/borrowed_lot_closed_spec.rb`, "bulk mode" |
| AC-4.5 | `requests/borrowed_household_views_spec.rb`, "the Borrowed filter" and "keeps loan locations out of the Locations page and every picker" |
| AC-4.6 | `requests/borrowed_departures_spec.rb`, "counts the borrowed copies as the household's on the users page" and "counts borrowed copies on 'The household collection isn't empty'" |
| AC-4.7 | `requests/borrowed_household_views_spec.rb`, "a household with no place and no deck" |
| AC-5.1 | `requests/deck_returns_spec.rb`, "the row menu" and "the page"; `models/deck/return_spec.rb`, "#rows" |
| AC-5.2 | `requests/deck_returns_spec.rb`, "returning"; `models/loan/returning_spec.rb`, returns to its source, or to no location |
| AC-5.3 | `requests/lot_returns_spec.rb`, "by any member of the household"; `requests/deck_returns_spec.rb`, "shows the copies no more after the household's Mark returned" |
| AC-5.4 | `requests/deck_returns_spec.rb` and `requests/lot_returns_spec.rb`, the count and cap refusals; `models/loan/returning_spec.rb` |
| AC-5.5 | `requests/borrowed_deck_removal_spec.rb`, "the confirmation" and "removing"; `models/deck/removal_spec.rb` |
| AC-5.6 | `requests/borrowed_deck_removal_spec.rb`, "changing the format"; `models/loan/repoint_spec.rb` |
| AC-5.7, AC-5.8 | `models/loan/returning_spec.rb`, the loan goes with its last copy; a finish and condition no longer offered returns |
| AC-6.1 | `requests/borrowed_departures_spec.rb`, "the confirmations" |
| AC-6.2, AC-6.5 | `requests/borrowed_departures_spec.rb`, "a departure"; `models/household/leaving_spec.rb`, "the departed person's loans" |
| AC-6.3, AC-6.4 | `requests/borrowed_departures_spec.rb`, "an admin" |
| AC-6.6 | `requests/borrowed_deck_move_spec.rb` |
| AC-7.1 | `models/collection_export_spec.rb`, "borrowed copies"; `requests/household_export_import_spec.rb`, "with borrowed copies" |
| AC-7.2 | `models/collection_export_spec.rb`, "holds none in the borrower's own file"; `requests/household_export_import_spec.rb`, "leaves them out of the borrower's own file, whose apply changes no loan" |
| AC-7.3 | `models/collection_import/borrowed_spec.rb`, "a household's file applied to an empty household collection"; `requests/household_export_import_spec.rb`, the round trip |
| AC-7.4 | `models/collection_import/borrowed_spec.rb` and `requests/borrowed_import_spec.rb`, "in a collection of one's own" |
| AC-7.5 | `models/collection_import/borrowed_spec.rb`, "a household collection with borrowed copies"; `requests/borrowed_import_spec.rb`, "in the household collection" |
| AC-7.6 | `models/collection_import/borrowed_spec.rb`, "an own apply that would remove a deck or zone" |
| AC-7.7 | `models/collection_import/borrowed_spec.rb`, "a household file with more borrowed copies of one card than the cap" |
| AC-8.1 | `requests/borrow_spec.rb`, `requests/deck_proxy_borrowings_spec.rb`, `requests/deck_returns_spec.rb`, `requests/lot_returns_spec.rb`, the 404 examples |
| AC-8.2, AC-8.3 | the same four files, the departed member and the drawn-for examples |
| AC-8.4 | `requests/borrowed_deck_views_spec.rb`, "another member"; `requests/deck_returns_spec.rb`, "is a 404 for a member who is not the borrower" |
| AC-8.5 | `requests/borrow_spec.rb`, `requests/deck_returns_spec.rb`, `requests/borrowed_deck_removal_spec.rb`, "a failure part way" |
| AC-8.6 | `requests/borrow_spec.rb`, "reads the reload line for a stale stamp and for none", and the same in the other write files |
| AC-8.7 | `requests/borrowed_deck_removal_spec.rb`, "a page drawn before a borrow, sent after it" |
| AC-9.1 to AC-9.3 | `migrations/add_loans_spec.rb` |

FR-2's list of every write route and what each does with a borrowed lot is `requests/borrowed_lot_closed_spec.rb`, "lists every write route of a collection, and no other".

## Runs

On the tree with `origin/main` (1a65fbee, spec 141) merged and the deck-move guard in (`014f6eaf`), 2026-12-25:

| Run | Result |
|---|---|
| `bin/ci checks` | passed |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | 7,154 examples (3,610 and 3,544), 0 failures, 1 pending (needs Linux, not this branch's) |
| `bin/rspec` on the system specs of decks, bulk mode, card pages, lot moves, crossings and households | 340 examples, 0 failures |
| `bin/rspec` on the deck page and deck design-system system specs, after the tag spacing fix | 107 examples, 0 failures |
| `bin/ci checks` and `bin/ci fast` again at `9499674c`, after the review's fixes | checks passed; 7,156 examples, 0 failures, 1 pending |

The full suite (`bin/ci`) runs in the pre-push hook; its result and GitHub's run are in the pull request's body.

The deck page, the card page, the two return pages, the proxy's borrow page, Add to deck, the removal page and the household's grid were looked at in headless Firefox screenshots (light, and the deck page at 390px in dark). That found the two tags touching on a phone, fixed in this branch.

## Not covered

- The guard that keeps borrowed lots out of the bulk move between collections is spec 140's (AC note under "Consumed from spec 139"): 140 had not merged.

## Implementation review

SPEC-ALIGNED

A read-only reviewer on `opus`, high effort, over `git diff 1a65fbee...HEAD` at `109feec2`, 2026-12-25. No Blocking and no Major finding. Two Minor ones, both fixed in `9499674c`:

1. A borrower's name holding U+0000 passed the format and the preview, and the apply answered 500 (SQLite refuses U+0000 in a statement, and the loans' insert quotes its values). The schema now refuses it, both copies; the export leaves it out of `borrowed_by`. Version 5 is unreleased, so the version stays.
2. AC-9.2 had one stopping point only. A second example stops after `loans` is made, before its indexes, with one old check gone.

The reviewer traced, and found sound: the re-read inside each write; the writes against specs 139 and 141; that no existing lot can become borrowed; that `loans.zone_id` is read only from the borrower's side; that no departure strands a loan; the import's second judgement inside its write; the migration's order; and that the closed-lot list fails for an unlisted write route. It executed nothing and saw no page rendered. It did not trace an Undo of a number entry, a scan or a Got it after a borrow has taken from the lot it added to, and did not measure speed on a large collection.

## Distillation

2026-12-25: into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the loan, the one key across accounts, borrowing and returning, departure, rename and deletion), [collection and lots](../../architecture/collection-and-lots.md) (loan locations, the closed lot, the deck's and the card page's counts, removal, format change and move) and [data portability](../../architecture/data-portability.md) (the borrowed form and the refusals). The design system's part is `BorrowedCopies`. The plan's retirement is owed after the merge.
