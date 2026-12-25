# 134: the price refresh's removal walk reads by the primary key (issue #551)

A direct fix of [#551](https://github.com/plainprogrammer/wyrmshoard/issues/551). There is no `spec.md` and no `plan.md`: the coordinator confirmed the route (a bounded performance fix with a known cause, a failing example first) on 2026-12-25, and the number stays accounted for by this folder and its row in `docs/specs/README.md`.

## What changed

- `app/models/prices/refresh.rb`, `#each_candidate_slice`: the slice's languages are read `FROM catalog_entries NOT INDEXED`, as `#each_covered_slice` and `Prices::TrackedPrintings` already read (spec 119). Left to itself SQLite took `index_catalog_entries_on_collectible_type_and_external_key` for 1,000 ids and read every printing of the type for each slice. The predicates and the columns are the same, so the walk's results are too.
- `docs/architecture/prices.md`: the primary-key rule names the removal walk, and #551 is in Sources.
- `spec/models/prices/refresh_spec.rb`: the query-plan example, and another type's price in the AC-3.7 example.

## Test first

The example seeds 1,000 current prices, so the walk's one slice is full, and explains the statement the walk really ran. Before the fix it failed with `SEARCH catalog_entries USING INDEX index_catalog_entries_on_collectible_type_and_external_key (collectible_type=?)`; after it the plan is `SEARCH catalog_entries USING INTEGER PRIMARY KEY (rowid=?)`. With a few ids SQLite takes the primary key whatever the statement says (3 ids did, 12 did not).

## The sweep the issue asks for

Lookups that filter by `collectible_type` with a list of ids or keys. Plans read with `EXPLAIN QUERY PLAN`, no `ANALYZE`, SQLite 3.54.1; a lookup marked "read" was judged from its code.

| Lookup | Plan or reason | Outcome |
| --- | --- | --- |
| `Prices::Refresh#each_candidate_slice` | the index on the type | fixed |
| `Prices::Refresh#each_covered_slice`, `Prices::TrackedPrintings` twin members | already `NOT INDEXED` (read) | left |
| `Prices::Refresh#flush`, `CollectionImport` entries, `CollectionImport::WishRows` identities and entries | the type and `external_key`, both columns of the unique index (the refresh's and the identities' plans run, the rest read) | left |
| `MTG::Art::Evidence` | from 12 ids to 1,000, `(kind, retired_at)` with `rowid=?`: one seek an id | left |
| `MTG::Reading#printings_by_identity`, `Catalog::Search#groups` | a short list of cards, not of primary keys; `(kind, retired_at)` | left here, #570 |
| `Catalog::NameIndex` identities | the type and a subquery, once a rebuild, and it wants the whole type | left |
| `Prices::TrackedPrintings` owned and wished | subqueries, once a run, no bound id list (spec 125 accepted the wished read) | left |

Found beside it and not of this issue: a lookup through `Catalog::Entry.searchable` by card takes the `(kind, retired_at)` index and reads every searchable printing, with or without a type filter. Filed as [#570](https://github.com/plainprogrammer/wyrmshoard/issues/570); not changed here.

## Measured

One walk's read of the catalog, before and after, on 115,000 synthetic printings in the test database (inside a transaction rolled back), 115 slices of 1,000, the development machine at a load average near 9, median of 5: **2.19 s before, 0.44 s after**. A run with an absent price walks twice. Not measured: a whole run, or a catalog loaded from Scryfall (real rows are wider). No example asserts a time.

## Tests run

- `bin/ci checks`: passed, at `8fee56d5`.
- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`: 6,423 examples, 0 failures, 1 pending, seed 18392, at `8fee56d5`.
- `bin/rspec spec/models/prices/`: 258 examples, 0 failures, 1 pending (Linux only), after the review's test change. With the walk's type filter removed by hand, the changed AC-3.7 example failed; the filter was restored.
- The full `bin/ci` runs in the pre-push hook and in CI; their results are in the pull request.

## Implementation review

APPROVED WITH FINDINGS (no spec, so judged against #551)

One read-only review on Opus of `0fb3500e..8fee56d5`. It ran no tests and no plans, and its verdict was "Approve on reading, subject to a green test run". Nothing blocking or major.

- Minor: `MTG::Art::Evidence` has the same query shape and might leave the primary key. Checked: it does, for `(kind, retired_at)` with `rowid=?`, which still reads only the listed rows. No change; it is in the sweep above.
- Nit: no example in the absences group would fail if the walk lost its type filter. Done (`3b329a63`).
- Nit: the new example's comment said the walk "asks about" printings the method's comment says it does not ask about. Reworded (`3b329a63`).
- Nit: `docs/lessons/2026-12-24-check-a-query-plan-with-a-full-slice-of-ids.md` says the removal walk still has this on `main`. Left: a lesson is dated.

## Distillation

`distill-feature` ran before the pull request: the rule, its source (#551) and a log row are in `docs/architecture/prices.md`. There is no spec to freeze and no plan to retire, so the index row stays "Approved", as 076's does. No ADR is proposed.
