# Verification: spec 110 (keep a wish list)

Spec: [`spec.md`](spec.md) v1.0.2. Issue [#489](https://github.com/plainprogrammer/wyrmshoard/issues/489).

## Criteria

Example files are named short: `requests` is `spec/requests/wishes_spec.rb`, `additions` is
`spec/requests/wish_additions_spec.rb`, `identity additions` is `spec/requests/wish_identity_additions_spec.rb`, `model` is
`spec/models/wish_spec.rb`, `form` is `spec/models/wish/form_spec.rb`, `list` is `spec/models/wish/list_spec.rb`, `system`
is `spec/system/wishlist_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1, AC-1.2 | `additions`; `model` |
| AC-1.3, AC-1.4 | `requests` (the refused save; another account's and a missing wish), `additions`, `form` |
| AC-1.5 | `spec/wish_core_spec.rb` |
| AC-1.6 | `system`, the phone list |
| AC-2.1 to AC-2.5, AC-2.8, AC-2.9 | `additions`, `model`, `form` |
| AC-2.6 | `identity additions`; `spec/system/wishlist_printings_spec.rb` |
| AC-2.7 | `additions`, `identity additions`, `spec/requests/catalog/visitors_spec.rb` |
| AC-2.10, AC-2.11 | `model` |
| AC-3.1, AC-3.3 | `requests` |
| AC-3.2 | `spec/models/wish/owned_counts_spec.rb` |
| AC-3.4 to AC-3.6 | `list`; `requests` |
| AC-3.7 | `spec/models/wish/shown_printings_spec.rb`; `requests` |
| AC-4.1 to AC-4.6 | `requests`; `model` |
| AC-5.1 | `additions`; `system`, the card page line |
| AC-5.2, AC-5.3 | `requests`; `system`; `spec/system/design_system_wish_list_spec.rb` |
| AC-6.1 | `spec/models/account_spec.rb` |
| AC-6.2 | `spec/requests/wish_untouched_spec.rb` |
| AC-6.3 | `form`; `requests` |
| AC-6.4 | `spec/export_format_document_spec.rb`; `docs/export-format/README.md` lists `wishes` as left out |
| AC-6.5 | The migration creates one table; `spec/script/upgrade/seeds_spec.rb` proves the seed. `bin/upgrade-smoke` is CI's image job (owed until the pull request's run) |
| FR-1 | `model`, the database's checks and unique indexes; Read: `db/migrate/20261224110001_create_wishes.rb` against the Data Model |
| FR-2 | `requests` and the two additions files: crafted `printing=`, extra fields, off-site return addresses |
| FR-3 | `additions` (collection context kept); `requests` (the interim row has no market line) |
| FR-4 | `spec/wish_core_spec.rb`, `spec/design_system_files_spec.rb`, the two touch-floor system specs; Read: the documents below |

**Read, not run.**

- Decision 13 and T9: `../docs/roadmap.md` and `../docs/north-star.md` no longer put wishlists after 1.0. Ruling 48 supersedes
  ruling 14 for wishlists only; ruling 49 records the export exception, and `docs/releasing.md` holds releases until #490.
- FR-4's list: the three area docs, the design documents, the previews (no preview with a header nav lacks "Wishlist"), the
  specs index with its reverse notes, and `CLAUDE.md`'s status paragraph. `README.md` lists no collector feature that
  changes.

## Deviations

- Two partial unique indexes instead of spec 094 decision 7's single one (spec decision 9).
- Spec 110 decision 3 narrows the text of #489: the printings page adds any printing only (maintainer, 2026-12-24).
- The export is split to #490 as a dated exception to "export covers it" (roadmap decision log 49).
- The add form's heading names the card by its card name, even from a non-English printing; the notice uses the wish's card
  name (decision 5 covers sentences about a wish, and there is none yet when the form opens).
- `ItemPagePhone.md` and `WishRow.md` were updated beside the files the plan lists.

## Left for the maintainer

- `../docs/north-star.md` still reads "Market prices and estimated value. Price paid stays the only money field." under "Not
  before 1.0". Ruling 35 moved market prices into 1.0, and a wish's "You'd pay" is a second money field. Ruling 48 covers
  wishlists only, so the line is unchanged.

## Test runs

In this worktree, at `a65409ac`:

- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`: 5,416 examples, 0 failures, 1 pending (Linux only).
- `bin/ci checks`: exit 0.
- Before the review's fixes, at `8ddb9408`: the two wish system specs, the design system's wish list spec and the two
  touch-floor specs, 81 examples, 0 failures.
- The full `bin/ci`, with all of `spec/system/`, runs in the pre-push hook and in CI; its results are in the pull request.

## Implementation review

SPEC-ALIGNED: 0 Critical, 1 Important (fixed), 6 Minor.

A read-only review on Opus at high effort, of `aab8d819..8ddb9408`, by reading only: it ran no tests.

**Important, fixed.** I1: `Wish#revise!` worked on a wish read before its transaction, so two overlapping saves of one edit
that merges could count a quantity twice, and a save could report success on a removed wish. It now reloads the row under
the write lock (`7022f6eb`); both new examples failed before the fix.

| Finding | What | State |
|---|---|---|
| M1 | The area doc called Open Question 4 pending | Fixed (`b93108f1`) |
| M2 | A stylesheet comment and the area doc still said the live header has five links | Fixed (`b93108f1`) |
| M3 | The roadmap credited ruling 48 with a lane beside the main line | Fixed (`b93108f1`) |
| M4 | A quantity of "1_000" was read as 1,000 | Fixed (`dfe30445`) |
| M5 | An edit left open while a refresh retires the printing its address names answers 404 and loses what was typed | Deferred: FR-2 asks for that 404 |
| M6 | No example for a row with a printing but no image, or a card page with no "More actions" menu | Fixed (`a65409ac`); each failed with a fault planted |

The reviewer enumerated the changed branches by hand (the project has no coverage tool). Those with no example: the second
`RecordNotUnique` of `Wish.add!`, `revise!` on a wish the form would already have refused, a finish outside the
vocabulary's order in the choices' sort, an error on a field the form doesn't have, and a request with no `wish` parameter.

**Outside the branch.** `Lot#revise!` has the same stale-read gap as I1. It predates this spec and wants an issue of its own.

## Distillation

2026-12-24. [`collection-and-lots.md`](../../architecture/collection-and-lots.md),
[`catalog-core.md`](../../architecture/catalog-core.md),
[`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and
[`data-portability.md`](../../architecture/data-portability.md) were written in the implementation and now have spec 110's row
in their distillation logs; the specs index marks the spec frozen, its plan's retirement owed after the merge, with its
supersessions in both directions. No ADR is proposed, and `CLAUDE.md`'s sentence points to the area doc.

`bin/ci checks` and the document guard specs after this step are recorded in the pull request with the full run.
