# Verification: spec 117 (Got it, a wish into owned copies)

Spec: [`spec.md`](spec.md) v1.1.1. Issue [#492](https://github.com/plainprogrammer/wyrmshoard/issues/492).

## Criteria

Example files are named short: `requests` is `spec/requests/wish_acquisitions_spec.rb`, `undo requests` is
`spec/requests/wish_acquisition_undos_spec.rb`, `write` is `spec/models/wish/got_it_spec.rb`, `undo` is
`spec/models/wish/acquisition_undo_spec.rb`, `record` is `spec/models/wish/acquisition_spec.rb`, `choices` is
`spec/models/wish/printing_choices_spec.rb`, `system` is `spec/system/got_it_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1, AC-1.2 | `requests`; `write`; `system` |
| AC-1.3 to AC-1.9 | `requests`; `write` |
| AC-1.10 | `requests` (the row's menu, the kept filter, sort and page). The last-page clamp is `Catalog::Pagination`'s, with no example of its own here |
| AC-2.1, AC-2.2 | `requests`; `choices`; `spec/models/mtg/collecting_spec.rb` |
| AC-2.3 to AC-2.5 | `requests`; `write`; `choices` |
| AC-3.1 to AC-3.3 | `undo`; `undo requests`; `system` |
| AC-3.4, AC-3.5, AC-3.7 | `undo`; `undo requests` |
| AC-3.6, AC-3.9 to AC-3.11 | `undo` |
| AC-3.8 | `record` (through `WorkingState.clear!` and through a real preview and apply) |
| AC-3.12 | `undo requests` |
| AC-3.13 | **Owed** by whichever of this pull request and #490's merges second |
| AC-4.1 | `requests`; `undo requests` |
| AC-4.2 to AC-4.6 | `requests`; `write` |
| AC-5.1 | `system`; `spec/system/select_touch_floor_spec.rb`; `spec/system/small_controls_touch_floor_spec.rb` |
| AC-5.2 | `record`; `spec/models/account_spec.rb`; `spec/export_format_document_spec.rb`; `docs/export-format/README.md` lists `wish_acquisitions` as left out |
| AC-5.3 | Read: `db/migrate/20261224140117_create_wish_acquisitions.rb` creates one table and changes nothing else. `spec/script/upgrade/seeds_spec.rb` proves the seed. `bin/upgrade-smoke` is CI's image job (owed until the pull request's run) |
| FR-1 | `requests`, `write`; `spec/wish_core_spec.rb` |
| FR-2 | `undo requests`: the POST, the session and account scoping, the bulk removal's Undo ended when a lot goes |
| FR-3 | `spec/design_system_files_spec.rb`, `spec/export_format_document_spec.rb`, `spec/script/upgrade/expected_changes_spec.rb`; Read: the area docs, design documents, specs index and `CLAUDE.md` |

## Deviations

- The spec changed twice after Gate A, both confirmed by the coordinator with the plan: 1.1.0 (an apply that replaces the
  wish list also ends the Undo, owed across this spec and #490) and 1.1.1 (a restore empties the records with the
  sessions, so specs 030 and 031 are superseded as far as they list those tables).
- Beyond the plan's files: the restore's closing message and `docs/backup-restore.md` name the Got it records; two rules in
  `additions.css` let the chooser's section title wrap a long card name, and one gives the read-only printing its mono face.
- A send with no quantity field is refused rather than read as the whole wish.
- The design previews (`previews/GotIt.html`, `GotItPhone.html`) still show placeholder addresses and no `shown` fields;
  `GotIt.md` says so.

## Left for the maintainer

- Undo puts the quantity back on the same wish even when its printing or finish was edited since (spec decision 8, open
  question 2 as recommended). Open to a veto before the merge; `Wish::Acquisition#restore_wish!` is the one place.

## Test runs

In this worktree, at `fe147181`:

- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`: 5,580 examples, 0 failures, 1 pending (Linux only).
- `bin/ci checks`: exit 0.
- `spec/system/got_it_spec.rb`, `wishlist_spec.rb` and `card_page_spec.rb`: 12 examples, 0 failures.
- Before the review's fixes, at `589dfcab`: 20 system files that reach the changed views, 151 examples, 0 failures.
- The full `bin/ci`, with all of `spec/system/`, runs in the pre-push hook and in CI; its results are in the pull request.

## Implementation review

SPEC-ALIGNED: 0 Critical, 0 Important, 6 Minor (all fixed).

A read-only review on Opus at high effort, of `59894c69..589dfcab`, by reading only: it ran no tests.

| Finding | What | State |
|---|---|---|
| M1 | A nested `set` or `page` in a hand-made address raised (a 500) | Fixed (`fe147181`), example failed first |
| M2 | A wish edited between a refused write's rollback and its reload could give a form naming one printing and sending another | Fixed (`fe147181`): the redraw sends the wish as judged; example failed first |
| M3 | A finish refused for a printing that lists none was not shown, there being no Finish field | Fixed (`fe147181`), example failed first |
| M4 | The area doc pointed to catalog core for `searchable_entries_with`, which doesn't mention it | Fixed (`fe147181`) |
| M5 | The design previews show placeholder addresses and no `shown` fields | `GotIt.md` says so (`fe147181`) |
| M6 | Trailing space in the spec | Fixed (`fe147181`) |

The reviewer's verdicts on the plan's five Review Focus entries: all hold, the fifth for applies that write a lot (the rest
is AC-3.13). It enumerated the changed branches by hand (the project has no coverage tool). Those with no example: a
`RecordInvalid` in the write other than the lot cap, the Undo controller's rescue of an unparseable return address, a
Got it message together with an alert (no route sets both), and the unregistered-collectible 404 for an any-printing wish.

It could not judge true parallel writers (the examples run two loaded instances in turn; the rest rests on SQLite's
immediate transaction and the reload under it), the upgrade from a real previous release (CI's image job), or the rendered
appearance.

**Merge note for AC-3.13.** #490's branch rewrites `CollectionImport::WorkingState.clear!`. The resolution is one
`Wish::Acquisition.end_for!(account)` in its `clear_wish_lists!`, and an example that an apply which only writes or removes
wishes ends the Undo.

## Distillation

2026-12-24. [`collection-and-lots.md`](../../architecture/collection-and-lots.md),
[`catalog-core.md`](../../architecture/catalog-core.md),
[`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md),
[`data-portability.md`](../../architecture/data-portability.md) and
[`release-and-deploy.md`](../../architecture/release-and-deploy.md) have spec 117's part and its row in their distillation
logs; the specs index marks the spec frozen, its plan's retirement owed after the merge. No ADR is proposed, and
`CLAUDE.md`'s sentence points to the area doc.

