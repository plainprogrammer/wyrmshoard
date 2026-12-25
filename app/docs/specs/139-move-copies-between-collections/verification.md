# Verification: spec 139

2026-12-25, branch `139-move-copies-between-collections`. What ran before the push; the pre-push hook's `bin/ci` and
GitHub CI's run are recorded in the pull request.

## Test-first

Each task's examples were run before its code and seen to fail for the planned reason, with these exceptions, which pass
before the change and pin behaviour: the two removal request cases of `spec/requests/lot_racing_writes_spec.rb` (the
request reads the lot fresh), and the system example (the page existed; it fails with the menu line removed).

The two lock cases of `spec/models/household/crossing_spec.rb` were run against a `Household::Crossing.write` without its
zero-row write: "holds the write lock inside a transaction begun deferred" failed with `expected SQLite3::BusyException
but nothing was raised`, and "fails, writing nothing, when the caller's snapshot is stale" with `expected
ActiveRecord::StatementInvalid but nothing was raised` (its block ran). Both stayed red with `uncached` alone and passed
once the write was added.

## Runs

| Run | At | Result |
|---|---|---|
| `bin/ci checks` | `d12e250d` | passed |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `d12e250d` | 6,774 examples (3,499 and 3,275), 1 failure (a guard of spec 123 that said the move was still to come), 1 pending (no process status file on macOS) |
| `spec/requests/households_reads_spec.rb`, the guard updated | `83d7f071` | 4 examples, 0 failures |
| System specs of the pages touched (`lot_crossings`, `lot_moves`, `households`, `household_wording_phone`, `collection_switch`, `menu_tab_bar_clearance`, `household_departures`, `small_controls_touch_floor`, `deck_zone_pickers`) | `83d7f071` | 79 examples, 0 failures |
| `bin/ci checks`, after the fix pass | `4ed901e3` | passed |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, after the fix pass | `4ed901e3` (only memory and lesson files added while it ran) | 6,788 examples (3,506 and 3,282), 0 failures, 1 pending |

## Acceptance criteria

`model` is `spec/models/lot/crossing_spec.rb`, `page` is `spec/requests/lot_crossings_spec.rb`, `write` is
`spec/models/household/crossing_spec.rb`, `race` is `spec/models/lot/racing_writes_spec.rb` with
`spec/requests/lot_racing_writes_spec.rb`.

| Criterion | Examples |
|---|---|
| AC-1.1 | page "offers the move after Move copies when households show", "offers nothing where households do not show"; system |
| AC-1.2, 2.1 | page "draws the page both ways" |
| AC-1.3, 1.4 | page "moves and says where"; model "moves all to no location", "moves some to a place and merges"; system |
| AC-1.5 | model "moves some to a place and merges into the twin there" |
| AC-1.6, 1.8 | model "moves into a deck zone and leaves both decks' proxies alone"; page "moves and says where" |
| AC-1.7 | page "draws the form for a destination with no place" |
| AC-1.9 | page "lands the switch on the card's page" |
| AC-2.2, 2.4 | model "takes a household lot back"; page "moves and says where"; `household_result_lines_spec.rb`, `household_wording_spec.rb` |
| AC-2.3 | page "keeps a household of one in the household collection" |
| AC-3.1 | model "refuses copies out of range"; page "answers 422 with the field's error" |
| AC-3.2 | model "refuses past the cap"; page "answers 422" |
| AC-3.3 | model "finds no place of another collection"; page "answers 404" |
| AC-3.4 | model "finds no lot of another collection"; page "answers 404" (the page and the send) |
| AC-3.5 | page "refuses a page drawn before the switch" |
| AC-3.6 | page "answers 404" and "leaves kind=shared to the drawn-for rule" under "when households do not show" |
| AC-3.7 | page "answers 404" |
| AC-3.8 | write "refuses another household's stamp…", "refuses a member removed from the household"; page "moves nothing for a page drawn in the household since left" |
| AC-3.8a | page "answers a household page sent after a change of household" |
| AC-3.9 | write "refuses…", "rolls both back when the block raises after writing" |
| AC-3.10 | model "refuses a lot the catalog no longer offers"; page "answers 422" (finish and condition) |
| AC-4.1 | page "says what becomes of the price only when the currencies differ" |
| AC-4.2 | model "carries the price paid as a number and merges only with the same" |
| AC-5.1 to 5.3 | model "leaves the source's lists saying changed" |
| AC-5.4 | model "leaves a bulk removal's Undo, which restores into the source" |
| AC-5.5 | model "moves some to a place and merges into the twin there" |
| AC-6.1 | race "refuses an edit drawn before the copies moved", "answers the old edit page with 422…" |
| AC-6.2 | race "finds no lot to edit or remove once all have moved". At request level the gap between the controller's read and its write can't be opened, so only the model cases are red-first |
| AC-6.3 | race "removes what is left", "says the copies it removed" |
| AC-6.4 | race "restores a bulk removal once for two that read it" |
| AC-6.5 | race "refuses an edit that shows the old place, and puts nothing back"; "answers the old edit page with 422 and the new place…", each after a whole-lot Move copies and after a bulk Move to… |

## Read, not run

- The menu item costs no query (spec NFR): `Current.households_show?` is memoised for the request and the layout already
  asks it on the card page.
- The move page and the row menu were rendered in Firefox at 1280px and 360px, light and dark, both directions: no
  sideways scroll, the household band and the price line read as the design page shows. The page's stats line also shows
  the price paid, since it is the lot's usual line (`lot_line`).

## Implementation review

**SPEC-ALIGNED** (spec 0.3.5). 2026-12-25, a read-only review on Opus, high effort, of `27cc0a8d..2c355314`: 0 critical,
1 important, 7 minor. It ran no tests and measured no coverage.

- **Important, fixed (`9592929a`):** a stale edit page could undo a whole-lot Move copies, or a bulk Move to…, since the
  quantity does not change. The edit now refuses a shown place that is no longer the lot's (decision 10, AC-6.5). The
  coordinator confirmed this choice over accepting it as a limit.
- **Minor, all seven fixed (`4ed901e3`):** `Lot::Move` reads through the account; a household gone mid-request is a 404;
  the privacy spec covers the crossing routes both ways; the AC-1.9 example reads the page's own switch; the drawn-for
  crawl compares the stamp's value; missing `@param`, `@return` and `@raise`; comments and the tenancy rule.

A narrow read of those two commits by the same reviewer, at the coordinator's instruction: **CLOSED**, I1 and all seven,
with nothing broken or weakened. One new minor, **deferred**: the edit page draws the location's error only when the
account has a place to choose. If the lot's one place is emptied and removed while the page is open, and "No location" is
then saved, the 422 shows no sentence; the redraw carries the current place, so the next save works. Filed as #586.

## Distilled

2026-12-25: into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the crossing) and
[collection and lots](../../architecture/collection-and-lots.md) (the move and the re-reads), the design system's
`MoveBetweenCollections`, `StatusAction` and households section, the ADR and spec indexes and `CLAUDE.md`'s status
line. `ItemPage` already described the row menu as built. Plans owed by other merged specs were not retired here: this
branch changes only its own index rows and the reverse pointers of specs 123 and 127.
