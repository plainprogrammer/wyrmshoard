# Feature 140: Move Many Lots Between Collections from Bulk Mode

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-25, after two read-only review rounds on Fable). Decisions 6, 8 and 9 were ruled by the maintainer, 2026-12-25
**Version:** 1.1.0
**Created:** 2026-12-25
**Last Updated:** 2026-12-26
**Depends on:** [spec 139](../139-move-copies-between-collections/spec.md) with [ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md) ([#385](https://github.com/plainprogrammer/wyrmshoard/issues/385), moving one lot's copies between collections; merged, read as built at `4d06908b`), [spec 006](../006-collection-list-view/spec.md) (bulk mode and its selection), [spec 041](../041-move-many-lots/spec.md) (bulk "Move to…"), [spec 113](../113-households-design-system/spec.md) (decisions 8, 9, 11: the action, the page and the words), [spec 123](../123-household-shared-collection/spec.md) with [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md) (the working collection, the drawn-for rule, what a session holds), [spec 127](../127-household-collection-wording/spec.md) (the words and the standing checks), [spec 142](../142-borrow-household-copies/spec.md) with [ADR 0039](../../adr/0039-a-borrowed-copy-is-in-a-loan-location.md) (borrowed copies, which no bulk action reaches; merged, read as built at `7c0d53ef`)
**Branch:** `140-bulk-move-between-collections`
**Issue:** [#386](https://github.com/plainprogrammer/wyrmshoard/issues/386), households lane
**Plan:** retired in `c81a1d10a32be727f7aa39b3fc4315f1dfc05171`; read it with `git show c81a1d10a32be727f7aa39b3fc4315f1dfc05171^:./docs/specs/140-bulk-move-between-collections/plan.md`
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) and [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector whose "house" cards are a large part of their own collection can put them in the household collection only one lot at a time (spec 139), and take them back the same way. Bulk mode already selects a box of cards, or every card a filter shows, but can only move them between the places of one collection.

**Outcome (issue #386):** a collector moves the selected lots, or every matching lot, to the other collection in one action from bulk mode.

> **Terms.** *Own collection*, *household collection*, *working collection* and *households show* are spec 123's. *Lot*, *identity*, *merge*, *cap*, *place* and *zone* are the [collection area doc](../../architecture/collection-and-lots.md)'s. *Selection* and *every matching lot* are spec 006's. *Source*: the working collection. *Destination*: the other of the two. *Destination place*: one of the destination's places or deck zones, or none. *Crossing* is spec 139's: a write to both.

## Goals

- From bulk mode, in one action, every copy of the selected lots goes to the other collection, into one place there or none.
- It works for "every matching lot" under the name and location filters.
- No copy is lost or made, whatever fails; every lot rule of the destination holds.
- What moves is what the page counted.
- A collector whose households don't show sees bulk mode exactly as today.

## Non-Goals

- Moving part of a lot's copies in bulk (spec 139 moves part of one lot).
- Moving a deck (#387), borrowing (#388), moving wishes or proxies.
- A destination other than the reader's own collection and their household's.
- Creating a place or a zone from the move page.
- An Undo (decision 8).
- More than 5,000 lots in one move (decision 9).
- Any change to the schema, the export format or the import.

## Users and Context

**Primary users:** members of a household of two or more, on a phone or a laptop.
**Secondary users:** the other members, who see what arrives in and leaves the household collection; the operator, who sees nothing new.
**Usage context:** filing a box of shared cards into the household collection once, or taking a set of them back.
**User mental model:** "my cards" and "our cards"; bulk mode's tick-then-act.

## Decisions

Decisions 6, 8 and 9 were product questions, each ruled by the maintainer, 2026-12-25.

1. **The action is its own, beside "Move to…"** (spec 113 decision 11). Bulk mode's bar and its "More bulk actions" menu offer "Move to household…" from the own collection and "Move to my collection…" from the household collection, after "Move to…" where that shows and after "Set condition…" otherwise, and before "Remove". It shows when households show, whether or not either collection has a place.
2. **The page** (spec 113 decisions 10, 11; `MoveBetweenCollections.md`) is headed "Move 12 items to the household collection" (or "… to your collection"; "1 item"; the document title is "Move items · Wyrm's Hoard", as bulk Move's), with the destination's grouped place picker labelled "Place in the household collection" (or "Place in your collection"), "No location" first and chosen, the hint "Everyone in the household can see, change and remove them there." (or "Only you can see them there."), no Copies field, the primary button "Move to household" (or "Move to my collection") and "Cancel". Its `main` carries `c-household`. A destination with no place still moves, to "No location".
3. **Whole lots, all of them.** Every copy of each selected lot moves, lots in deck zones included, which leave the deck. The deck stays, as do its proxies. Nothing is "already there": the two collections share no lot. Borrowed copies are no part of a selection (spec 142 AC-4.4), so none crosses: under "Select all" they stay in the household collection, still borrowed, and the bar's "N borrowed copies can't be selected." has said how many.
4. **What crosses, and what arrives,** are spec 139's and ADR 0038's: printing, finish, condition, price paid as the number it is, and the count. No place and no lot id crosses. Copies join the destination lot of their identity in the destination place, or make one new row per identity, so selected lots that differed in their source place alone arrive as one lot. A new row is added at the time of the move and a lot that gains copies keeps its added time (spec 139 decision 7); either way its changed time is the move's (this spec). The source rows are removed.
5. **All or nothing, one crossing.** The whole move is one `Household::Crossing.write`. The membership check, the household stamp, the write lock and the order of reads are spec 139's, in `Household::Crossing` alone: this spec's mover runs inside its block and repeats none of them. In the block it reads the source's selected lots, then the destination's place and lots, and writes only after every check passes. Lots are not moved one at a time: the move is set-based (Measured).
6. **What moves is what the page counted** (ruled by the maintainer, 2026-12-25). The move form carries a digest of the lots it counted and the copies of each. If the selection's lots or their quantities differ at the write (another member added a card under the filter, a scan arrived, a counted lot was removed or gained or lost copies), nothing moves: 422, "The selection changed since this page opened. Check the count and move again.", and the page shows the new count.
7. **A lot that can't be saved stops the move,** as spec 139 refuses it for one lot. If a selected lot's finish or condition is no longer offered, nothing moves: "Nothing moved. <name> (<SET> · <number>) has a finish or condition that isn't offered any more. Edit that copy first.", naming the first such lot in the bulk table's order. The same for the cap: if a destination lot would pass 9,999, "Nothing moved. <name> (<SET> · <number>) would have more than 9,999 copies in one lot.", naming the first selected lot of an over-cap identity in that order.
8. **No Undo, and the bulk page says what is left behind** (ruled by the maintainer, 2026-12-25). As bulk "Move to…" (spec 041 decision 1) and as spec 139's single lot. No copy is destroyed and the reverse move is the same action, but it doesn't restore source places or deck zones, lots that merged can't be told apart, and Undos that pointed at the moved lots stay spent. So when a selected lot is in a place or a zone, the page adds, under the hint and above any price line, `<p class="c-field__hint">They leave their places and decks here.</p>`.
9. **At most 5,000 lots in one move** (ruled by the maintainer, 2026-12-25). More is refused with "This selection has 8,210 lots. At most 5,000 can move at once. Filter the collection and move it in parts." (its own count): the move page shows it with no move button, and the write answers 422 with that same page. The crossing holds the database's one write lock, so every other write on the instance waits, and fails after 5 seconds; 5,000 lots keeps a move inside spec 006's 2-second bar (Measured) and leaves room for a slower host. Accepted limit: two large moves in a row on a slow machine can still keep a third writer waiting.
10. **After the move** the collector is back on the source's bulk table (303, same filters, sort and page, or the nearest real page) with nothing selected, as after Remove (spec 006 AC-7.3), and the line "Moved 12 items to the household collection, Shelf box." (or "… to your collection, Blue binder."; a zone reads "Atraxa › Main"; with "No location" the line ends at the collection's name; "1 item"). The count is of copies. The session stays in the source collection. Restarting the selection is a second write after the crossing commits; if it is lost, the old selection resolves to no lot.
11. **Offered or not.** When households don't show, the bar is unchanged, a bulk submission that asks for this move is a bulk navigation (the ticks are recorded, nothing moved), and the move page and the move request are 404 (spec 139).
12. **The order of answers,** after the drawn-for rule (spec 123 decision 7):
    1. households don't show: 404;
    2. on the write, a `direction` that is missing or isn't the destination's kind: 404;
    3. a GET with no selection, or one with no lot left: 303 to the bulk table with "Select at least one item.";
    4. a GET of more than 5,000 lots: 200, the page with decision 9's sentence and no move button;
    5. on the write, the crossing refuses (the member left, or the household stamp is stale, missing or altered): nothing written, where the drawn-for rule would land, with "Nothing was changed. Reload the page and try again." (spec 139);
    6. inside the crossing, a selection of no lot: 422 on the move page, "None of the selected items are in your collection any more." (household: "… in the household collection any more.");
    7. a place that is neither blank ("No location") nor the id of a place or zone of the destination: 404;
    8. decision 9's cap, decision 6's changed selection, decision 7's unsaveable lot, then the 9,999 cap: 422.
    Every refusal keeps the selection and changes no lot. A 422 redraws the move page with a fresh count and digest, and with the button except under decision 9's cap.

## User Stories

### Story 1: Choose the action in bulk mode

As a member in bulk mode, I want one action that sends what I ticked to the other collection.

- [ ] **AC-1.1** Given households show and the session in the own collection, which has a place When the bulk bar shows Then it offers "Move to household…" after "Move to…" and before "Remove", in the bar and in the "More bulk actions" menu.
- [ ] **AC-1.2** Given the session in the household collection When the bulk bar shows Then it offers "Move to my collection…" in the same position, and no "Move to household…".
- [ ] **AC-1.3** Given households show and a source with no place or zone When the bulk bar shows Then the action follows "Set condition…".
- [ ] **AC-1.4** Given households don't show (a person alone; a household of one whose household collection holds nothing) When the bulk bar shows and a bulk submission asks for the move Then the bar is as today, the ticks are recorded, the answer is a bulk navigation's and nothing moves; a hand-made request for the page or the move, with `kind` absent or `personal`, is 404.
- [ ] **AC-1.5** Given ticked lots When the action is pressed Then the ticks are recorded and the move page opens (303).
- [ ] **AC-1.6** Given nothing selected, or a selection whose lots are all gone When the action is pressed Then the bulk table re-renders with 422 and "Select at least one item.", or "None of the selected items are in your collection any more." (household: "… in the household collection any more."), nothing changed.

### Story 2: Choose where they go

As a member, I want to see how many items will move, to which collection, and pick their place there.

- [ ] **AC-2.1** Given 4 selected lots holding 12 copies in the own collection When the move page opens Then it reads as decision 2 for the household collection, and the picker lists "No location" (chosen), then the household collection's places and deck zones, and none of the own collection's.
- [ ] **AC-2.2** Given the same from the household collection Then the page reads as decision 2 for "your collection", and the picker lists only the reader's own places and zones, never another member's.
- [ ] **AC-2.3** Given a destination with no place and no zone When the page opens Then the picker offers "No location" alone and the move works.
- [ ] **AC-2.4** Given the two collections have different currencies and a selected lot has a price paid When the page opens Then it says "Prices paid stay as written and are read in GBP there." (the destination's currency); with one currency, or no price paid among the selected lots, it doesn't.
- [ ] **AC-2.5** Given a selected lot in a place or a zone When the page opens Then it shows decision 8's line; given only unplaced lots it doesn't.
- [ ] **AC-2.6** Given the move page When it renders, also as a refusal Then Back and Cancel return to the source's bulk table with its filters, sort and page, and the page shows the collection bar for the source.
- [ ] **AC-2.7** Given no selection in the session When the page is requested Then 303 to the bulk table with "Select at least one item.".

### Story 3: Move the selected lots

As a member filing the shared box, I want every copy of the selected lots moved in one action.

- [ ] **AC-3.1** Given 3 selected lots (2, 5 and 1 copies) whose identities have no lot in the destination place When they move Then the destination holds those 8 copies in that place with each lot's finish, condition and price paid, as new rows stamped with the move's time, the source holds none of them, and the line reads "Moved 8 items to the household collection, Shelf box.".
- [ ] **AC-3.2** Given a selected lot of 2 copies and a destination lot of its identity in the chosen place with 3 When it moves Then that destination lot holds 5 with its id and added time kept, and the source lot is gone.
- [ ] **AC-3.3** Given two selected lots that differ only in their source place (2 and 4 copies) and no lot of the identity in the destination place When both move Then the destination has one lot of 6.
- [ ] **AC-3.4** Given selected lots that differ in finish, condition or price paid When they move Then they stay separate lots.
- [ ] **AC-3.5** Given the same lots When they are moved one at a time with spec 139's page, and from bulk mode Then the source and the destination hold equal lots, ids aside, and each destination row has the same kind of time: the move's for a new row, its own added time for one that gained copies.
- [ ] **AC-3.6** Given every matching lot selected under a name filter and a location filter, with exceptions When the move runs and the selection is what the page counted Then exactly those lots move.
- [ ] **AC-3.7** Given the selection changed after the page opened (a lot added under the filter, or a counted lot removed or its quantity changed) When the move is submitted Then decision 6's refusal, nothing moved, the page showing the new count; submitted again unchanged, it moves.
- [ ] **AC-3.8** Given a move that would leave a destination lot with more than 9,999 copies, or a selected lot whose finish or condition the lot's own validations refuse (a finish no longer offered; an unknown condition) When submitted Then 422 on the move page with decision 7's sentence, neither collection changed and the selection kept.
- [ ] **AC-3.9** Given more selected lots than the cap (a named constant, 5,000, that an example lowers) When the page opens Then 200 with decision 9's sentence and no move button; When the move is submitted Then 422 and nothing moved; given exactly the cap it moves.
- [ ] **AC-3.10** Given a selected lot in a deck zone of the source When it moves Then the deck stays without it, and the deck's proxies are unchanged.
- [ ] **AC-3.11** Given a successful move Then the bulk table shows under the same filters and sort, nothing selected, the header unticked, and the nearest real page if this one is gone.
- [ ] **AC-3.12** Given a household of one whose member moves the household collection's last things to their own When the move succeeds Then the line shows on the household collection's bulk table and the switch stays until they switch away (spec 113 decision 3).

### Story 4: What points at a moved lot

As a member, I want my lists and Undos to say the copies changed, and never to reach into the other collection.

- [ ] **AC-4.1** Given a number-entry line or a scanner sitting entry, of any member, pointing at a moved lot When it is shown Then it reads "Changed in your collection" (household: "Changed in the household collection"), can't be undone, and refers to no row of the destination.
- [ ] **AC-4.2** Given a Got it's Undo pointing at a moved lot When it is used Then it answers that the copies have changed, and no lot of either collection changes.
- [ ] **AC-4.3** Given another session's selection that holds moved lots, ticked one by one or as every matching lot When its bulk table is shown Then its count no longer includes them and no mark of them remains.
- [ ] **AC-4.4** Given a pending bulk removal in the source When a move succeeds Then the removal can still be undone, into the source.
- [ ] **AC-4.5** Given a member's import preview of either collection the move wrote When they apply it Then the plan they looked at is never applied: the stale answer (409), or, when the file now has nothing to change, that answer.

### Story 5: A move is safe

As a member of a shared household, I want a stale page or a hand-made request to move nothing it shouldn't.

- [ ] **AC-5.1** Given a move page or a bulk bar drawn in one collection after the session switched When it is submitted Then nothing is written and spec 123's alert shows on the collection table.
- [ ] **AC-5.2** Given a move page sent twice When the second arrives Then 422, "None of the selected items are in your collection any more." (or the household reading), and no copy has moved twice.
- [ ] **AC-5.3** Given a destination place that is another account's, the source's, a deck's own row, removed since the page opened or not an id (`none` included) When submitted Then 404 and nothing changes anywhere.
- [ ] **AC-5.4** Given a `direction` that is missing, the source's own kind or neither kind When a move is sent Then 404 and nothing changes.
- [ ] **AC-5.5** Given lot ids of another account or of the destination in a bulk submission When the selection moves Then they are ignored and unchanged.
- [ ] **AC-5.6** Given a request carrying an account, household or user value When served Then it is not used.
- [ ] **AC-5.7** Given a member who is removed, or leaves, after the page opened When they submit Then nothing is written: a page drawn in the household collection answers with spec 123's alert, one drawn in their own answers 404, a departure between the request's start and its write gets the reload alert, and a member who has since joined another household gets the reload alert too.
- [ ] **AC-5.8** Given a request marked as a prefetch of the move page Then nothing changes.
- [ ] **AC-5.9** Given a failure after the destination has been written and before the source has When the write ends Then neither collection has changed.
- [ ] **AC-5.10** Given borrowed copies in the household collection and every matching lot selected there When the move page opens and the move is made Then the page counts no borrowed copy, the borrowed lots, their loans and the borrower's deck are unchanged, and every other selected lot moves; and given only borrowed copies match Then "Select at least one item." and nothing moves.
- [ ] **AC-5.11** Given copies of a selected household lot are borrowed after the move page opened When the move is submitted Then decision 6's refusal and nothing moves; submitted again unchanged, what is left of the selection moves and the borrowed copies stay.

### Story 6: Without scripting, on a phone, in one voice

- [ ] **AC-6.1** Given a browser without scripting When the collector ticks lots, presses the action, picks a place and presses the button Then the lots move and the table shows the line.
- [ ] **AC-6.2** Given bulk mode with households showing at 360px, 640px, 800px and 1280px, in both collections Then the action is reachable (in the bar or its menu), and neither the bar nor the move page scrolls the page sideways.
- [ ] **AC-6.3** Given spec 127's standing checks and the form crawl (spec 123 AC-5.2) When the suite runs Then the move page is in `crossing_pages`, so it is crawled and swept only where households show, and its form carries the household stamp; the sweep gains one sentence that names the reader's own collection from inside the household collection, the heading "Move 12 items to your collection" ("Move to my collection…", "Place in your collection", "Only you can see them there.", "Move to my collection" and the line "Moved … to your collection…" are listed already, spec 139); and since a move made in the household collection always goes to the reader's own, its write route is in the result-line check's list of routes with a reason, with its line, "Moved 12 items to your collection, Blue binder.", pinned beside it.

## Functional Requirements

### FR-1: The action and the page

**Must:**
- Offer and perform the move only when households show; record the page's ticks first; resolve "every matching lot" through the source account.
- Choose the destination as the other collection of the pair from the signed-in user, and the place by an id looked up through the destination, inside the crossing.

**Must not:**
- Take an account, household or user from a request; change any lot on a GET or a prefetch.

### FR-2: The move

**Must:**
- Write only through `Household::Crossing.write` and the two accounts it yields, every row read by id inside the block (ADR 0038, spec 139); never rescue inside it.
- Take the source's lots from `BulkSelection#lots` and nowhere else: it leaves borrowed lots out (spec 142), as `Lot::Crossing` does with `source.lots.not_borrowed`.
- Carry and merge as decision 4 says, with every destination key built by `Lot.key_for` (ADR 0025).
- Refuse in decision 12's order, with nothing written.

**Must not:**
- Offer an Undo (decision 8); move a row by changing its account; touch wishes, proxies, decks' rows or locations.

### FR-3: Core stays collectible-agnostic

**Must:** ask each lot's own vocabulary whether its finish is offered and its condition known.

**Must not:** name a collectible or a catalog source in the move's model, controller or views.

## Design and Contracts

### Data Model

No schema change. The export format, its version and the import are unchanged.

### Interface Contracts

- One page (GET) and one write (POST) for the move, and one more value of the bulk form's action (`go`). Names are the plan's and follow spec 139's.
- The write carries `kind` (spec 123 decision 7), `direction` (the destination's kind), `household_stamp` (both spec 139), the place (`move[location_id]`, blank for none, else a place or zone id of the destination) and the counted digest. No account id.
- The counted digest is an opaque SHA-256 of the selected lots' (id, quantity) pairs in id order. The server recomputes it from the source's lots inside the crossing and only compares it, so a client can't use it to move anything else; it is not a record and nothing is stored.
- The page is added to `CollectionLanding` with the bulk pages (spec 113 decision 4): a switch or a refused write or crossing lands where the other bulk pages do, the bulk table.

### Consumed from spec 139

Re-checked against what was built (`main` at `4d06908b`, ADR 0038 Accepted). A change there is traced here.

| What | Used by |
|---|---|
| `Household::Crossing.stamp(household_collection)`, carried as `household_stamp` | decision 12; AC-5.7 |
| `Household::Crossing.write(user:, to:, stamp:) { \|source, destination\| … }`: one transaction, the write lock taken by its first statement, the query cache off, the membership and both accounts read inside, `Household::Crossing::Refused`, rollback on raise | decisions 5, 12; FR-2; AC-5.7, AC-5.9 |
| ADR 0038: only the two yielded accounts are read and written; no lot id crosses; no record of the source refers to a row of the destination; the move fits the busy timeout | decisions 4, 9; AC-4.1 to AC-4.3 |
| Spec 139 decisions 6 to 8: what crosses, what stays, added times, the cap | decisions 4, 7; AC-3.1 to AC-3.5 |
| `Lot::Crossing`, the one-lot mover. **Not looped here** (Measured); it stays the reference for what arrives | AC-3.5 (parity) |
| `CrossesCollections`: 404 unless households show; a write whose `direction` isn't `other_kind` is a 404; `other_kind`, `other_collection` and `household_stamp` for the page; a `Refused` lands by the request's address through `CollectionLanding`, with the reload alert | decisions 11, 12 |
| `Location::Choices.new(other_collection)` as the picker, `locations.find_placeable!` on the destination, and the move page's markup, hints and price condition | decision 2; AC-2.1, AC-2.4 |
| `Lot`'s finish and condition validations, which `Lot::Crossing` refuses by saving. The set-based mover saves no model, so it asks the vocabulary the same two questions | decision 7; AC-3.8 |
| No Undo for one lot | decision 8 |
| `CollectionPagesHelpers#crossing_pages` and `#crossing_write_routes`, the sweep's `allowed_sentences`, the result-line check's two tables | AC-6.3 |

Also built by spec 139 and relied on, not called: `Lot#revise!` and `Lot#remove!` read the lot again inside their write, so a page drawn before a bulk crossing can't put moved copies back.

### Measured

Throwaway specs (not committed) on the development machine, 2026-12-25, moving lots from one account into one place of another: 300 source places, every lot ticked one by one, a quarter merging, 500 number-entry lines and 500 sitting entries pointing at source lots, the unsaveable check, committed. The model's work only, without the request around it.

| Writer | 500 lots | 5,000 lots | 20,000 lots |
|---|---|---|---|
| Set-based, committed, as above | not run | 718 ms | 2,995 ms |
| One lot at a time (`Lot.add!`, `destroy!`), in a rolled-back transaction, no marks or pointers | 409 ms | 5,103 ms | not run |

Measured on an Apple M1. On those figures 5,000 lots meet spec 006's 2-second bar, the cap; 20,000 lots take 3.0 s there, the lock would outlast the 5,000 ms busy timeout at about 33,000, and one lot at a time would pass it at 5,000. The plan's build records a timing through the request (NFR Performance), and if the bar doesn't hold the cap goes back to the maintainer.

## Non-Functional Requirements

### Performance

- Through the request, a committed move of 5,000 ticked lots from 300 places, a quarter merging, takes under 2 seconds of server time. The request's time and the crossing's own (the time the write lock is held) are recorded in `verification.md` with the machine. The move may write one statement per destination lot that gains copies, and otherwise a fixed number per 1,000 lots.
- The move page and the bulk bar run a number of queries independent of the number of selected lots; a person whose households don't show pays no added query.

### Security

Both collections are resolved from the signed-in user; another account's place is a 404, foreign lot ids are ignored (spec 006 AC-8.1). Forgery protection as every write. No admin page changes.

### Reliability

All or nothing across the two collections.

### Cost per account (hosted-door rule 4)

No new storage and no background work. A move's lock time is bounded by decision 9.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| Nothing selected, or the selection's lots gone | AC-1.6; decision 12 (3), (5) |
| The selection changed while the page was open | Decision 6 |
| The destination place removed meanwhile | 404, nothing changed |
| A destination lot would pass 9,999, or a lot can't be saved | 422, decision 7's sentence, selection kept |
| More than 5,000 lots | Decision 9 |
| The session switched in another tab | Nothing written, spec 123's alert |
| Departed from the household, or moved to another | AC-5.7 |
| Sent twice | The second finds no lot: 422, nothing moved |

## Open Questions

None. Ruled by the maintainer, 2026-12-25:

- **P1 (decision 8):** no Undo; the page adds "They leave their places and decks here." when a selected lot has a place. Turned down: no added line, and a single-use Undo.
- **P2 (decision 9):** at most 5,000 lots in one move. Turned down: 20,000, since its 3.0 s is one machine's and a slower host could push other writers toward the 5 s timeout; and no cap.
- **P3 (decision 6):** a selection that changed since the page counted it is refused and the new count shown. Turned down: resolving at the write.

## Supersedes

- [Spec 006](../006-collection-list-view/spec.md) AC-4.4, [spec 041](../041-move-many-lots/spec.md) AC-1.1 and [spec 037](../037-filter-collection-by-location/spec.md)'s lists of bulk actions, in part: the bulk bar gains one action when households show.
- [Spec 113](../113-households-design-system/spec.md) decision 11, in part: the page gains one line (P1).
- [Spec 123](../123-household-shared-collection/spec.md) AC-8.2 and [spec 127](../127-household-collection-wording/spec.md) AC-4.1 and decision 4, in part: inside the household collection the bulk action and its page say "your collection" and "my collection", naming the reader's own as the destination (as spec 139 does for one lot).
- [Spec 127](../127-household-collection-wording/spec.md) AC-2.3 and FR-2, and [spec 123](../123-household-shared-collection/spec.md) decision 14, in part: this write's line names the collection the copies went to (spec 113 decision 8), which from the household collection is "your collection".

## Documents that change

`docs/architecture/collection-and-lots.md` (bulk mode, moving to the other collection), `tenancy-and-accounts.md` (the crossing's second mover), `docs/design-system/components/BulkForm.md` and `MoveBetweenCollections.md`, `docs/specs/README.md`, `docs/roadmap.md`, `CLAUDE.md`'s status sentence. No ADR of its own: ADR 0038 covers the write.

## Out of Scope (Future Considerations)

- Moving borrowed copies: they are returned first (spec 142 Non-Goals).
- Part of a lot in bulk; wishes moved in bulk; a destination place per lot; remembering the source places for a move back.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-25 | First draft from #386, specs 006, 041, 113, 123, 127 and the area doc; spec 139 not yet written |
| 0.2.0 | 2026-12-25 | Review round 1 (Fable, read-only; 3 blocking, 9 major, 8 minor, 5 questions): spec 139's draft and ADR 0038 taken as built on; the unsaveable lot; the three standing checks; the changed-selection refusal (P3); a committed measurement and a cap (P2); every kind of working state; departures; times; parity with the one-lot move; the order of answers; P1 reframed |
| 0.3.0 | 2026-12-25 | Review round 2 (0 blocking, 2 major, 9 minor) and spec 139's draft 0.2.0: the GET over the cap; the counted digest defined; the household stamp closes the changed-household case; crawl and sweep through `crossing_pages`; testable forms of AC-3.5, 3.8, 3.9, 4.3 and 4.5; the lock's duration and stacking; the check and lock order stay in `Household::Crossing` (coordinator) |
| 1.0.0 | 2026-12-25 | Gate A |
| 1.0.1 | 2026-12-25 | The maintainer's rulings on P1 to P3: no Undo with the added line, at most 5,000 lots (was 20,000 as recommended), refuse a changed selection. No new review round |
| 1.0.2 | 2026-12-25 | Re-checked against spec 139 as merged: AC-6.3 matched to the built standing checks (a bulk move in the household collection can't be in the result-line table); keys through `Lot.key_for`; the heading and the document title told apart; spec 142's guard noted |
| 1.1.0 | 2026-12-26 | Spec 142 (borrowing) merged first, so this spec owes the guard (the coordinator): borrowed copies stay, because no selection holds them (AC-5.10, AC-5.11, FR-2). The move is not refused whole, which would contradict spec 142 AC-4.4 and stop "Select all" for as long as anything is lent |
