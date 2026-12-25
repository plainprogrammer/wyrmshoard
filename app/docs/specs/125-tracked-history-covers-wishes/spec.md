# Feature 125: Tracked Price History Covers Wished Printings

**Type:** bounded
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-24, after one read-only review round on Fable, with one change: no forced index)
**Version:** 1.0.0
**Created:** 2026-12-24
**Branch:** `125-tracked-history-covers-wishes`
**Issue:** [#493](https://github.com/plainprogrammer/wyrmshoard/issues/493)
**Builds on:** [`prices.md`](../../architecture/prices.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [spec 119](../119-price-history-level/spec.md) (the history levels, the tracked set, decisions 5, 6 and 8), [spec 110](../110-keep-a-wish-list/spec.md) (`Wish`), [spec 094](../094-wish-list/spec.md) (decision 9, Story 5)
**Supersedes:** spec 119 decision 6 ("One part exists") and FR-3 ("Must not: read a wish") in part: the tracked set has a second part, for wishes. Spec 119 decision 8 is joined by a second read of the same kind.
**Frozen:** the current rules are in [`prices.md`](../../architecture/prices.md) and [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec); see the [specs index](../README.md)

## Problem

At the `tracked` history level only owned printings have their price history kept. A collector's wish list holds the cards they mean to buy, where the price's movement matters most, and history that isn't recorded can't be fetched later.

> **Terms** are those of [`prices.md`](../../architecture/prices.md) (*tracked*, *covered*, *catching up*, *twin*). A **printing wish** names one printing; an **any-printing wish** names a card. A **searchable** printing is one the card search lists: not retired, and a card rather than another kind (a token, say). A printing is **wished** when a wish of any account names it, or when it is a searchable printing of a card an any-printing wish of any account names.

## Acceptance Criteria

Level `tracked` unless a criterion says otherwise. "A row" is a history row of one priced series, dated the file's date.

**Story 1: an operator's instance keeps the history of what is wished for.**

- [ ] **AC-1.1** Given an unowned printing that a printing wish names, and another unowned printing that no wish names When a refresh reads the file Then the first has a row for each of its priced series and the second has none.
- [ ] **AC-1.2** Given an any-printing wish for an unowned card with a searchable printing in the reference language, one in another language, a retired one and one of another kind When the tracked set is read Then it holds the two searchable printings and neither of the others (the last two share no set and number with them, so neither is a twin).
- [ ] **AC-1.3** Given an any-printing wish that names a finish When the tracked set is read Then a searchable printing of the card that doesn't come in that finish is in it: a finish narrows nothing, as for an owned printing.
- [ ] **AC-1.4** Given a printing wish whose printing the catalog has since retired When the tracked set is read Then that printing is in it, as an owned one is.
- [ ] **AC-1.5** Given a printing wish for a printing of another language with a twin in the reference language When the tracked set is read Then it holds both; and Given an any-printing wish for a card whose printing of another language has only a retired twin Then the set holds that twin too.
- [ ] **AC-1.6** Given a printing wish and an any-printing wish for cards of another collectible type When a type's tracked set is read Then it holds neither's printings.
- [ ] **AC-1.7** Given a printing that one account owns, another wishes for and a third covers by an any-printing wish When a refresh reads the file Then its rows are written once and `tracked_printings` counts it once.
- [ ] **AC-1.8** Given an unowned printing with a current price and no history, wished for after the last run When no run has happened since Then it still has no history row; and When the next run catches up with the same price Then it has a row for each priced series, dated that file's date.

**Story 2: the wish list is changed.**

- [ ] **AC-2.1** Given a wished, unowned printing with history When its wish is removed and a later file changes its price Then no row is written for it and its earlier rows stay.
- [ ] **AC-2.2** Given level `off` or `full` and wishes on the list When a refresh reads a file Then no statement it runs names `wishes`.

**Story 3: the read stays inside the tenancy rules.**

- [ ] **AC-3.1** Given printing wishes and any-printing wishes in two accounts When the tracked set is read with no `Current.account` Then the statements that name `wishes` are two, however many wishes and accounts there are, and take no column of it but `catalog_entry_id` and `catalog_identity_id`.

**Story 4: the cost and the rules are written down.**

- [ ] **AC-4.1** Given the `:timing` example for this spec, a catalog of 224 sets of 500 printings with one card's 3,991 among them, in six languages When it runs Then it prints the time to answer the tracked set for an any-printing wish for that card, the printing records loaded and the most any one lookup loaded; the figures are recorded in `verification.md`.
- [ ] **AC-4.2** Given the documents below When read Then each says what is listed (verified by reading, recorded in `verification.md`):
  - `prices.md`: tracked is owned or wished, and twins; the two parts; the second cross-account read and that history tells who wants as well as owns; the accepted limit with its figures; the measured cost of reading an any-printing wish's printings and the query plan the database chose, so that a later regression can be seen; how a retired printing under an any-printing wish leaves the set; spec 125 among its sources and its distillation log; and `docs/architecture/README.md` names spec 125 for the area.
  - `tenancy-and-accounts.md`: the read of wishes among the cross-account reads and the jobs that touch tenant data.
  - `README.md` and `compose.yaml`'s header comment: `tracked` records owned and wished cards, and history tells who owns or wants a card.
  - `docs/releasing.md`'s upgrade note, `CLAUDE.md` and `../docs/roadmap.md`: the same coverage.
  - `docs/specs/README.md`: spec 125's row, and on spec 119's row that 125 supersedes its decision 6 and FR-3 in part.

## Contracts

- **One new part.** `Prices::TrackedPrintings::PARTS` gains `wished`, answering the wished printings of one collectible type as catalog entry ids. Twins and the union with `owned` follow with no other change (spec 119 AC-3.9). It runs a fixed number of statements on the primary: the ids it asks by travel as subqueries, not as bound lists. The refresh's code (its class comment aside), the run record, the schema and every page are unchanged. The two examples that added a stand-in part under the key `wished` to prove spec 119 AC-3.9 take another key.
- **Timing, as spec 119 decision 5 ruled it.** "From the day it is first wished for" means from the next refresh that catches up, dated that refresh's file. Adding, editing or removing a wish writes nothing to the prices database and queues no job.
- **The cross-account read, beside spec 119 decision 8.** It is inside `.claude/rules/multi-tenancy.md` because:
  - it takes only `catalog_entry_id` (distinct, of printing wishes) and `catalog_identity_id` (of any-printing wishes), both keys of the global catalog: no account id, quantity, finish, price the collector would pay or note;
  - it runs only in the price refresh, which has no `Current.account` and no request, and no page or response shows the set;
  - the set is held in memory for the run; nothing stores it or records which account wishes for what, and the run record keeps its size alone;
  - it is a named part with a comment saying why it crosses accounts.
  What is stored does depend on wishes: history at `tracked` tells whoever reads the prices database that somebody on the instance owns **or wants** the printing, and an any-printing wish has a recognisable shape (every printing of an unowned card starting history on one day). It names no one, no page shows history yet, and a hosted instance records `full`: accepted as spec 119 decision 8 accepted it for owned cards.
- **When a wish stops naming a printing**, however it happens (removed, edited to another printing, taken whole by Got it, replaced by an import, undone in Add by number, or gone with its account), new rows stop from the next run and nothing is deleted, unless another reason covers the printing. Got it moves the printing it adds to `owned`, so its history goes on. Undoing a removal of copies or of a wish covers it again, as spec 119 AC-3.8 does for owned.
- **A retired printing** stays tracked when a printing wish names it, and leaves the set when only an any-printing wish covered it. If its price leaves the file in that same run, the current price goes with no blank row (spec 119 AC-3.5): a gap, which `prices.md` already says is no evidence the price held.

## Cost of an any-printing wish

A basic land is the worst ordinary case: Scryfall lists 892 printings of Forest (786 in English, 106 in another language only; 224 sets) and 3,991 in all languages (2026-12-24). Measured that day on the development machine against a test catalog of 127,000 entries shaped so (500 printings per set, above the usual, so the figures err high), with a `language` filter the build won't have, to stand for an English-only catalog. "Tracked set" includes reading the wish's printings and their twins; rows assume two priced series a printing (the source declares six):

| Wished | Printings covered | Tracked set | Printing records loaded (most in one lookup) | Catching up, first time | Catching up, nothing owed |
|---|---|---|---|---|---|
| Forest, English-only catalog | 892 | 0.07 s | 11,132 (11,026) | 1,784 rows, 0.05 s | 0.01 s |
| Forest, all languages | 3,991 | 0.25 s | 35,391 (12,583) | 7,982 rows, 0.16 s | 0.05 s |
| The five basic lands, all languages | 19,955 | 0.41 s | 58,022 (3,115) | 39,910 rows, 0.83 s | 0.24 s |

A typical day's whole `processing_seconds` for a full file is 6 to 16 s (`prices.md`), so no design change is made.

- **Accepted limit, not a new one.** The records loaded are spec 119's accepted M5: the twin lookup of members of other languages loads every set of a slice of 1,000 members times every number of it. A single any-printing wish for a card with many printings in other languages now reaches it (12,583 records in one lookup above), where before it took owning them. `prices.md` records it with these figures. Not chosen: skipping the lookup for expanded printings, whose twin is usually another printing of the same card. It would miss a retired twin, which the price a collector is shown can come from.
- **The expansion's read is left to the database (accepted, Gate A).** SQLite takes the index on kind and retirement and reads every searchable printing of the catalog once a run, wishes or none: 15 ms here, against 1 ms by the card. It is the planner habit spec 119 met, but one linear read a run and not one a slice. The table's figures were read by the card, so the build's read adds about 15 ms to "Tracked set". Not chosen: naming the card's index in the statement, which would break every run if the index were renamed. `prices.md` records the figure and the plan (`SEARCH catalog_entries USING INDEX index_catalog_entries_on_kind_and_retired_at`).
- **Disk.** One history row per priced series of each covered printing the first time, then one per change. An operator who wants less sets `off`; a collector who wants less names one printing. The run record keeps the tracked set's size, not how much of it is wishes.

## Out of Scope

- The wish list's pages and prices on them (#491).
- Any write when a wish is added, edited or removed, and any backfill.
- A level, or a switch for wishes, of its own; a marker for days a printing wasn't recorded.
- Narrowing the expansion by a wish's finish or by the languages a run reads (the refresh already leaves an unread language alone, spec 119 AC-5.4; `tracked_printings` counts it, as for owned printings).
- Changing the twin lookup (M5).

## Owed to the Maintainer

`config/deploy.yml` is not edited (as for spec 119). Its lines owed there, still not added, should now read, in the `env: clear:` block after `# WYRMS_HOARD_HOSTED: true` and a blank line:

```yaml
    # How much price history the daily refresh records: off, tracked (owned and wished cards; the default) or full (see the README).
    # Keep the quotes: unquoted, YAML reads off as false.
    # WYRMS_HOARD_PRICE_HISTORY: "full"
```
