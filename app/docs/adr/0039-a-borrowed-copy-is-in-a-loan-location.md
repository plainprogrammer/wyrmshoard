# 0039: A borrowed copy stays a household lot, in a loan location that points at the borrower's deck zone

## Status

Accepted (2026-12-25, with spec 142, at Gate A). The maintainer ruled for option A on 2026-12-25.

**Date:** 2026-12-25
**Feature:** 142-borrow-household-copies

## Context

Ruling 47 puts borrowing in 1.0: a member puts copies the household owns into a deck of their own, and returns them ([#388](https://github.com/plainprogrammer/wyrmshoard/issues/388)). A copy and its deck zone are then in different accounts, which nothing in the app allows: a lot's place is always its own account's ([ADR 0025](0025-a-lots-location-is-part-of-its-identity.md), [ADR 0028](0028-decks-are-locations-with-zones.md)), and a request reads one collection ([ADR 0036](0036-a-session-works-in-one-collection.md)). The borrowed copy must stay the household's, be visibly borrowed there, and not be free to use. ADR 0028 expected a later `loan` kind of location, and [#259](https://github.com/plainprogrammer/wyrmshoard/issues/259) (lending outside the household, 2.0) needs one.

## Options considered

### A. A loan location in the household collection (chosen)

Borrowing moves the copies into a household location of kind `loan`. A `loans` row for it holds the borrower and a nullable key to their deck zone.

- **Good:** "free to use", the pickers and deck reads already leave such a location out; the five builders of a lot's key don't change; merges, moves and the cap work as for any place; #259 adds a loan with a name and no deck.
- **Cost:** a migration that rebuilds `locations` for the new kind; "Borrowed by <name>" wherever a household place is written; a new form of a lot's `location` in the export.

### B. A pointer from the borrower's deck to the household's lot

The lot stays where it is; a row in the borrower's account names it and a quantity.

- **Good:** no new location kind, and the copy keeps its place.
- **Cost:** "free to use" becomes subtraction everywhere it is asked; every write that edits, merges, splits, moves, removes or imports a household lot (about ten) must carry or guard those rows, and a missed one lets a copy be used twice; a lot's id is not stable through a merge; #259 would still need its own shape.

### C. Move the copy into the borrower's account with a "borrowed" mark

- **Cost:** the mark would have to be part of a lot's identity, and the household would have to read a private collection to say who has what.

## Decision

1. **A borrowed copy is a household lot in a `loan` location.** The location belongs to the household collection and is named for the borrower. There is one per borrower, deck zone and source place, and it lasts while it holds copies.
2. **`loans.zone_id` is the one key from a row of one account to a row of another.** It points from the household's row into the borrower's deck, never the other way. It is read only from the borrower's side, with the borrower and the household found from the signed-in user, and no household page follows it. The database nulls it when the zone goes, so a loan can lose its link but never its copies.
3. **A lot's row never moves into or out of a loan.** The destination gains the copies in its own row and the source's shrinks or goes, as [ADR 0038](0038-one-write-may-cross-between-two-collections.md) says of a crossing.
4. **Every write that touches both accounts is a crossing** (ADR 0038), which reads the membership inside its write and pins the household the page was drawn for. This adds the lasting tie that ADR 0038 decision 5 leaves to the feature that needs it.
5. **A borrowed lot changes only by a return,** and by a change of format that joins one loan's copies to another's.
6. **Departure cuts the link and keeps the loan,** by a write of the departure itself, since neither the user nor the zone is deleted. The copies stay marked with the borrower's name until a member says they came back.

## Consequences

- **Good:** the household owns the copies throughout, so its export, prices and counts need no special case to include them.
- **Good:** a deck, a zone or an account can be removed without any path having to remember the loans first: the worst case is a loan with no link, which any member can mark returned.
- **Cost:** `locations` now holds rows a collector did not name. A reader that follows a lot to its place must know three kinds, and a list of places must say which it means.
- **Cost:** a deck's page reads two accounts: its own zones, and the household's linked loans.
- **Cost:** the migration's `down` refuses while a loan exists.
- **Follow-up:** #259 builds on the same kind: a loan with a name, a date perhaps, and no borrower.
