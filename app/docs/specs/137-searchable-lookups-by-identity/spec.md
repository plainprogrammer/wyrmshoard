# Feature 137: A lookup of a card's printings reads only that card's printings

**Type:** bounded
**Status:** Approved
**Version:** 1.0.0
**Created:** 2026-12-25
**Branch:** `137-searchable-lookups-by-identity`
**Frozen:** the current rules are in [`catalog-core.md`](../../architecture/catalog-core.md) and [`prices.md`](../../architecture/prices.md) (whole spec); see the [specs index](../README.md)

## Problem

A lookup of a card's printings through `Catalog::Entry.searchable` (active, of the primary kind) reads every searchable
printing of the catalog: SQLite takes the index on `(kind, retired_at)`, which matches almost every row, over the index
on `catalog_identity_id`, on a fresh install and on an upgraded one. The card page, the printings page, card search, the scanner, the wish list and Got it all pay
for the size of the catalog on each request, for one card as for twenty ([#570](https://github.com/plainprogrammer/wyrmshoard/issues/570)).

## Decision

Replace the index `catalog_entries (catalog_identity_id)` with one on
`(catalog_identity_id, retired_at, kind, collectible_type)`, in one reversible migration. No query, scope or call site
changes. The new index leads with `catalog_identity_id`, so it serves every read the old one did, the foreign key's
among them. Nine statements read by card without `searchable` (the shown printings, the card page's lots, the free
copies, Use my copy, the card's proxies, the owned counts, a printing named by its key on the wish and scanner pages,
and the identity's `restrict_with_exception` check); `verification.md` records that each still reads by the card or by
the primary key, in both index orders.

The fourth column is needed by the lookups that also filter by `collectible_type`. Without it they read by the card on a
fresh install and by the type on an upgraded one (the shape of #551): without `ANALYZE`, SQLite chooses between indexes
it rates alike by the order they were created in, and `db:prepare` creates them in one order from `db/schema.rb` and in
another through the migrations. With four columns the new index wins in both orders.

## Acceptance Criteria

The plans are read with `EXPLAIN QUERY PLAN` in the test database, with no `ANALYZE`, as on an installed instance, from
the statements each call site really runs. "Reads by the card" means the statement's `catalog_entries` line is a
`SEARCH` of the new index with `catalog_identity_id=?` as its first term. No example asserts a time.

**Every Story 1 criterion but AC-1.11 holds in two index orders**, and each example builds the order it asserts (inside
its transaction, so it rolls back), never relying on what an earlier example left:

- **fresh:** the five indexes of `catalog_entries` in the order `db/schema.rb` creates them;
- **upgraded:** the same with the new index created last, as the migration leaves it on any earlier install.

### Story 1: each lookup by card reads by the card

- [ ] **AC-1.1** Given a card with printings When its card page is built (`Catalog::CardOverview#total_printings` and
  `#rows`) Then the count and the newest printings read by the card
- [ ] **AC-1.2** Given a card When its printings page is requested, with no set and with a set chosen Then the existence
  check, the count and the page of printings read by the card
- [ ] **AC-1.3** Given a card When `Catalog::Identity#wishable?` is asked Then it reads by the card
- [ ] **AC-1.4** Given a name search that matches cards, with and without a collectible type (the card search and the
  add-a-proxy page) and with and without a set When `Catalog::Search#groups` lists their printings Then that listing
  reads by the card
- [ ] **AC-1.5** Given name candidates of a scanner reading When `MTG::Reading` loads their printings Then it reads by
  the card
- [ ] **AC-1.6** Given a card When `Scanner::OtherPrintings#entries` loads its printings Then it reads by the card
- [ ] **AC-1.7** Given a card When the finishes of its searchable printings are asked
  (`MTG::Collecting.finishes_across`) Then it reads by the card
- [ ] **AC-1.8** Given a wish for any printing, with a finish and without one, and with a set chosen and without one When
  `Wish::PrintingChoices` answers `any?`, `sets`, `total_count`, `entries` and `find` (Got it's chooser and its write)
  Then each reads by the card
- [ ] **AC-1.9** Given wishes for any printing of 1 card and of 1,000 cards When `Wish::MarketPrices` reads their
  printings Then it reads by the card at both sizes
- [ ] **AC-1.10** Given wishes for any printing When the tracked set's wished printings are read
  (`Prices::TrackedPrintings`) Then the statement that reads the searchable printings of those cards reads by the card
- [ ] **AC-1.11** Given any catalog When each call site above runs Then it answers the rows it answered before: the
  existing examples pass unchanged, and on the measured catalog each call site's result is identical before and after
  (recorded in `verification.md`)

### Story 2: the upgrade

- [ ] **AC-2.1** Given a migrated database When `catalog_entries`' indexes are read Then there is a non-unique index on
  `(catalog_identity_id, retired_at, kind, collectible_type)`, in that order, none on `catalog_identity_id` alone, and
  the other four indexes are as before
- [ ] **AC-2.2** Given a migrated database with catalog rows When the migration is run down and then up through the
  migration context Then down leaves the old index and not the new one, up leaves the new and not the old, and the rows
  of `catalog_entries` are unchanged by both
- [ ] **AC-2.3** Given an instance of the previous release with data When it is upgraded Then the migration runs on the
  server's start with nothing for the operator to do and no data changed (CI's upgrade proof, no expected change)

## Contracts

- **Migration:** adds `index_catalog_entries_on_identity_retired_kind_type` and removes
  `index_catalog_entries_on_catalog_identity_id`, in `change`, so it reverses. No table, column or row changes.
- **Unchanged:** `Catalog::Entry.searchable`, every call site's code and every statement's text. One comment changes
  (`app/models/prices/tracked_printings.rb`, on the wished read).
- **Order of rows:** within one card an unordered lookup through `searchable` returns the same order as before (by id).
  A lookup by card without `searchable` now comes by retirement, kind and type before id; each such caller orders,
  aggregates or takes one row. Across cards the order changes from by id to by card; no caller depends on it (each
  groups by card, orders, or collects a set).
- **Writes:** a refresh now maintains a wider index when it inserts a printing, retires or restores one, or moves one to
  another card. Not measured.

## The upgrade on an instance

- The migration runs in `db:prepare` on the server's start (`bin/docker-entrypoint`), in one transaction, which holds the
  primary database's write lock while the new index is built and the old one dropped. Readers go on (WAL). A writer
  waits up to the 5 s busy timeout (`config/database.yml`) and fails past it.
- Under Compose the old container is stopped first, so nothing waits. Under Kamal the old container serves while the new
  one starts: a write made there during the build waits for it, and a write of the old container that holds the lock
  longer than 5 s when the migration begins fails the new container's boot, which the next start repeats.
- A start killed during the build rolls back; the next start runs the migration again.
- The new index built in 41 to 113 ms on 108,497 printings (seven builds, load average 11 to 21), and the old one
  dropped in 2 ms or less. An instance that loads every language holds several times the printings: **not measured**;
  expect the build to grow with them.
- The index is 2.3 MB on that catalog, against 1.2 to 1.4 MB for the one it replaces, on a 270 MB database. The file
  grows by at most 2.3 MB; the old index's pages go to SQLite's free list.
- Going back by running an older image leaves the index in place, and the older code reads the same rows through it. An
  older release's `backup:restore` refuses a backup taken after this migration, so restoring means the backup taken
  before the upgrade, as `docs/releasing.md` says.

## Measurements

A real catalog: Scryfall's default bulk file of 2026-12-25 loaded by the app's own refresh into a development database:
108,497 printings (101,804 searchable), 38,532 cards, 1,070 sets; SQLite 3.54.1. Each figure is the median time of the
call site, not of one statement, of 15 runs on the development machine at a load average of 16 to 21, so read the
size of a difference, not the milliseconds. A "fresh" database has the indexes in the order `db/schema.rb` creates them
and an "upgraded" one in the order the migrations did; both were rebuilt in the development database. Every result was
identical in all four.

Milliseconds. Three figures are a card of 2 printings, Lightning Bolt (67) and Island (769).

| Call site | Today, fresh | Today, upgraded | New, fresh | New, upgraded |
|---|---|---|---|---|
| Card page: count and rows | 79 / 91 / 59 | 100 / 70 / 76 | 1.1 / 1.9 / 3.5 | 5.9 / 4.2 / 3.8 |
| Printings page | 73 / 68 / 77 | 101 / 75 / 85 | 0.9 / 2.4 / 2.3 | 1.6 / 3.0 / 5.9 |
| `wishable?` | 11 / 7 / 28 | 12 / 7 / 26 | 0.3 / 0.1 / 0.6 | 0.3 / 0.2 / 0.1 |
| Scanner's other printings | 39 / 32 / 70 | 30 / 39 / 83 | 0.8 / 4.0 / 43 | 1.8 / 11 / 48 |
| Finishes across a card | 35 / 27 / 34 | 37 / 46 / 34 | 0.2 / 0.2 / 3.3 | 0.2 / 0.6 / 1.6 |
| Got it's chooser, one finish | 63 / 53 / 71 | 69 / 72 / 65 | 0.5 / 1.3 / 3.9 | 2.6 / 1.6 / 4.7 |

| Call site | Today, fresh | Today, upgraded | New, fresh | New, upgraded |
|---|---|---|---|---|
| Scanner reading, "Lightning Bolt" | 68 | 63 | 14 | 25 |
| Scanner reading, "Island" | 95 | 84 | 38 | 67 |
| Wish list prices, 20 any-printing wishes | 52 | 60 | 5 | 5 |
| Tracked set, the wished read | 157 | 121 | 77 | 128 |
| Card search, name "bolt" | 133 | 126 | 75 | 105 |
| Card search, set only | 203 | 138 | 142 | 161 |
| Add a proxy: name typed | 173 | 114 | 101 | 141 |

The searches' time is their count and card list, which this change leaves alone. The tracked set's remaining time is
its read of named wishes' printings, which walks the index on the type (see Out of Scope).

Not slowed, with the same plans: a search's count and card list, the set list, the name index's cards and face names,
and the art build's printings.

A trap for whoever measures next: in a database whose card index had been dropped and recreated, a lookup of **one**
card already read by the card, because the newest index won. No real instance creates them in that order.

## Rejected

Each was measured on the same catalog; every candidate returned the same results. The times are medians of 15 at a load
average of about 20, taken before the two index orders were told apart, so each names the order it holds for.

- **`(catalog_identity_id, retired_at, kind)`, three columns.** Fixes the lookups with no type filter. On an upgraded
  instance it sends the others to the index on the type: the scanner reading went from 192 to 486 ms, the add-a-proxy
  search from 238 to 713 ms, the tracked set's wished read from 404 to 691 ms. On a fresh install they read by the card
  (plans checked in both orders).
- **Dropping the `(kind, retired_at)` index.** The lookups by card are fixed, but the reads that want every searchable
  printing slow down: the name index's cards from 246 to 619 ms, its face names from 820 to 1,749 ms, the art build's
  printings from 831 to 1,499 ms (same run).
- **A unary `+` on the scope's columns, no migration.** It changes a scope its other callers share, and in both orders
  the lookups with a type filter fall to the index on the type: the add-a-proxy search went from 238 to 1,250 ms.
- **Naming the index in each lookup** (`INDEXED BY`). Not measured: a rename would break every run, the reason spec 125
  gave for not naming one.

## Out of Scope

- The reads that want every searchable printing keep the `(kind, retired_at)` index and their plans: a search's count
  and card list, the set list, the name index's rebuild, the art build.
- The tracked set's read of the printings that wishes name, once a refresh run, which walks every printing of the type
  through a covering index. It is not a lookup by card.
- The scanner reading's time, which name matching dominates.
- `ANALYZE` or `PRAGMA optimize` on an instance.
- A catalog of every language: not measured here.

## Documents

- [Catalog core](../../architecture/catalog-core.md): the index and why it has four columns.
- [Prices](../../architecture/prices.md): replaces the statement "Finding a wished card's printings reads every
  searchable printing, once a run". This supersedes spec 125's Cost bullet "The expansion's read is left to the database
  (accepted, Gate A)".
- `app/models/prices/tracked_printings.rb`: the comment on the wished read says the same and is rewritten.
- `docs/releasing.md`, "Upgrade notes": one note under "Unreleased": one migration on boot, an index only, nothing
  required of the operator, and the wait during a Kamal deploy.
- `docs/specs/README.md`: this spec's row, and spec 125's "Superseded by".

## Changelog

- 1.0.0 (2026-12-25): first version. Routing confirmed by the coordinator: a bounded mini-spec, no plan.
