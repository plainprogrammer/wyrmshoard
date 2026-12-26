# Feature 142: Borrow Copies From the Household's Collection

**Type:** architectural
**Status:** Approved (the coordinator, under the maintainer's delegation, 2026-12-25)
**Version:** 0.2.6
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Depends on:** [spec 139](../139-move-copies-between-collections/spec.md) and its ADR 0038 (merged as PR #587: see [Consumed from spec 139](#consumed-from-spec-139)), [spec 123](../123-household-shared-collection/spec.md) and [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md), [spec 122](../122-leave-or-be-removed/spec.md) (departure), [spec 127](../127-household-collection-wording/spec.md) (the words and the two standing checks), [ADR 0028](../../adr/0028-decks-are-locations-with-zones.md) (it planned a `loan` kind of location), [ADR 0039](../../adr/0039-a-borrowed-copy-is-in-a-loan-location.md)
**Branch:** `142-borrow-household-copies`
**Issue:** [#388](https://github.com/plainprogrammer/wyrmshoard/issues/388), households lane; in 1.0 by ruling 47
**Plan:** retired in `671654b65f4839fc28a1a5484a0941027c308b1d`; read it with `git show 671654b65f4839fc28a1a5484a0941027c308b1d^:./docs/specs/142-borrow-household-copies/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`collection-and-lots.md`](../../architecture/collection-and-lots.md) and [`data-portability.md`](../../architecture/data-portability.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A family keeps its shared cards in the household collection, and each member builds decks of their own. Today a member can only move a card into their own collection (spec 139), which changes who owns it: the household loses sight of it and nothing says it should come back. A member needs to put a household card in their own deck while it stays the household's, everyone can see who has it, and it comes back.

> **Terms.** *Own collection*, *household collection*, *households show*: spec 123's. *Borrower*: the member whose deck the copies are in. *Borrowed copies*: household copies lent to a member. *Linked*: a loan that still names its borrower's deck zone. *Source place*: the household place a copy was borrowed from.

## Goals

- A member puts 1 or more free household copies of a card into a zone of a deck of their own, and returns them.
- A borrowed copy stays in the household collection, shows "Borrowed by <name>" there, and is not free to use until it is returned.
- The borrower's deck counts it as a card of the deck and never as owned.
- No page shows one member another member's deck, and no request names an account.

## Non-Goals

Ruled out of 1.0 by the maintainer, 2026-12-25:

- Lending to anyone outside the household (#259, 2.0).
- Dates, due dates and reminders.
- Requests or approval: any member borrows.
- Borrowing into anything but a deck of one's own, or from another member's own collection.
- Moving borrowed copies between zones (return and borrow again).
- Borrowing a whole deck or in bulk, or from the scanner or number entry.
- Moving a borrowed copy between collections until it is returned (#385, #386, #387).

## Users and Context

**Primary users:** the maintainer's family; children building decks from the house's cards.
**Secondary users:** the member who looks after the household collection; agents building specs 140 and 141.
**Usage context:** at the table, on a phone or a laptop, while building a deck or putting cards away.
**User mental model:** "borrow it from the house", "who has the Sol Ring?", "give it back".

## Decisions

1. **A borrow is a loan location in the household collection** (ruled by the maintainer, 2026-12-25; [ADR 0039](../../adr/0039-a-borrowed-copy-is-in-a-loan-location.md)). Borrowed copies are household lots in a location of kind `loan`. A `loans` row for that location holds the borrower and a nullable key to their deck zone. The copies are not free to use because a loan location is neither a place nor a deck zone. "In decks" means in a deck zone, no longer "not free".
2. **A loan location is for one borrower, deck zone and source place.** A borrow adds to the one that matches (the oldest, should a removed source place make two match); an unlinked loan never matches. It exists only while it holds copies: the write that takes its last copy removes it and its `loans` row.
3. **Borrowed copies return to their source place,** or to no location when they had none or the place was removed (coordinator ruling, 2026-12-25; the maintainer may veto before merge): a return asks nothing but how many.
4. **No lot row moves.** A borrow or a return writes the destination's own lot row (a new one, or the lot of that identity) and shrinks or removes the source's. So no number-entry line, scanner entry, Got it record or bulk mark can ever point at a borrowed lot. As in spec 139, a new row takes the time of the write and a merged row keeps its own, so copies borrowed and returned as a whole lot read as added then.
5. **A borrowed lot changes only by a return** or with its household. Edit, Remove, Move copies, the move between collections, Set condition and bulk actions never touch it. The one other change is a change of format joining one loan's copies to another's (decision 12). A return never judges the finish or condition, so a copy whose finish the catalog no longer offers still comes back.
6. **In the borrower's deck** (ruled by the maintainer, 2026-12-25): its own Borrowed count beside Owned and Proxy. It counts in the deck's cards, in Check deck and in the shape panel, and never in Owned, anywhere.
7. **In the household collection** it reads "Borrowed by <name>". No household page, file or message names the borrower's deck or zone. Accepted limit (coordinator ruling, 2026-12-25; the maintainer may veto before merge): one card borrowed into two zones shows as two rows that read alike.
8. **In exports** (ruled by the maintainer, 2026-12-25): the household's file records each borrowed lot with the borrower's name, an exception to spec 123's ruling Q3 that the file names no member; the borrower's own file leaves borrowed copies out. Format version 5, which no release has written (v0.4.0 writes 4), is amended.
9. **Departure** (ruled by the maintainer, 2026-12-25): when the borrower leaves, is removed or is deleted, the copies stay "Borrowed by <name>" and not free until any member marks them returned. The link to the borrower and their deck is cut, and rejoining does not restore it. The name kept is the one they had when the link was cut.
10. **The name** is the user's own, up to 100 characters, not reshaped as a place's name is. While a loan is linked, the write that renames a user renames their loan locations with it; the admin who renames is shown nothing of them.
11. **Who may:** borrowing and returning from a deck are the borrower's alone, from their own collection. Any member marks borrowed copies returned from the household collection. No approval (ruled by the maintainer, 2026-12-25).
12. **Removing a deck returns its borrowed copies,** in the same write, and the confirmation says how many (ruled by the maintainer, 2026-12-25). A change of format that drops a zone re-points that zone's loans to Considering; where Considering already has a loan of the same borrower and source, the copies join its lot and the emptied loan goes.
13. **An import never destroys a loan by the side** (coordinator ruling, 2026-12-25; the maintainer may veto before merge). Applying a file to the household collection is refused while any copy is borrowed: a household cannot import while anything is borrowed. Applying one to an own collection is refused when it would remove a deck or zone that holds borrowed copies.
14. **A file with borrowed lots applies only to a household collection** (coordinator ruling, 2026-12-25; the maintainer may veto before merge). In an own collection it is refused: a person's collection has no borrowed copies.
15. **The household collection gains a "Borrowed" choice** in the location filter, shown while a copy is borrowed, so "what is out, and with whom" is one look (coordinator ruling, 2026-12-25; the maintainer may veto before merge).
16. **The cap** (coordinator ruling, 2026-12-25; the maintainer may veto before merge): the copies borrowed of one identity (printing, finish, condition, price paid), whoever has them and wherever they came from, don't pass 9,999. Lots that the export folds into one therefore always fit.

The pull request's body lists the choices ruled by the coordinator (decisions 3, 7's limit and 13 to 16), decision 13 first with its consequence in plain words.

## User Stories

### Story 1: Borrow from Add to deck

**As a** member **I want** to add a household card to my deck **so that** I can play it without taking it over.

- [ ] **AC-1.1** Given households show, a session in the own collection, a deck of the card's collectible type and 3 free household copies of the card (2 in "Binder", 1 in no location) When the card page's "Add to deck" is opened Then "What to use" holds "Borrow from the household collection" with "3 free" and the places they are in, listed as "My copies" lists places.
- [ ] **AC-1.2** Given no free household copy (none, or every one in a deck zone or borrowed), or households that don't show, or a session in the household collection When "Add to deck" is opened Then there is no such choice.
- [ ] **AC-1.3** Given 2 is chosen for the deck's Main zone When it is saved Then 2 copies leave the household lots in "My copies" take order (the shown printing first), the household collection holds them as "Borrowed by <borrower>", the deck shows 2 borrowed, and the line reads "Borrowed 2 × <name> (<set · number>) for <deck> › Main." The third copy stays free.
- [ ] **AC-1.4** Given a count of 0, 4 or "x", or copies taken or moved since the page was drawn When it is saved Then 422 with "Enter a number from 1 to 3." (the number free now) or "The household collection has no free copy of <name> to use.", and nothing changes.
- [ ] **AC-1.5** Given the same borrower already borrowed that card, finish, condition and price from the same place for the same zone When more are borrowed Then one borrowed lot holds the sum.
- [ ] **AC-1.6** Given 9,999 copies of one identity are borrowed in the household collection When one more of it is borrowed Then 422 with "One lot can hold at most 9,999 copies." and nothing changes.

### Story 2: Use a household copy for a proxy

**As a** member **I want** to swap a proxy in my deck for a household copy **so that** the real card is in the deck.

- [ ] **AC-2.1** Given households show, a proxy in a deck of the own collection and a free household copy of its card (any printing) When the proxy's row menu is opened Then it holds "Use a household copy" after spec 070's items; and with no free household copy, households not showing or a session in the household collection Then it does not.
- [ ] **AC-2.2** Given that item When it is chosen Then the page lists the household's free lots of the card with a count each, grouped "This printing" and "Other printings", as Use my copy does.
- [ ] **AC-2.3** Given a proxy of 2 When 1 household copy is used Then the proxy holds 1, the deck shows 1 borrowed, and both happen or neither does; and given 2 are used Then the proxy is gone.
- [ ] **AC-2.4** Given more than the proxy's count, a lot whose quantity changed, or a lot no longer free When it is saved Then 422 with spec 070's sentences and nothing changes.

### Story 3: My deck with borrowed cards

**As a** member **I want** to see which cards in my deck are borrowed **so that** I know what goes back.

- [ ] **AC-3.1** Given a zone with 1 owned, 2 borrowed and 1 proxy of a card When the deck page is opened Then its row shows the three counts apart, the zone's and the deck's totals are 4, and the Owned totals count 1.
- [ ] **AC-3.2** Given a deck with borrowed copies When the Decks page is opened Then its row counts them in the deck's cards and apart from owned.
- [ ] **AC-3.3** Given borrowed copies in a zone When the shape panel is drawn or Check deck is run Then size, copy limits and legality judge them as they judge owned copies; the panel's splits and legend say "borrowed" beside "owned" and "proxy", only while there are any.
- [ ] **AC-3.4** Given one zone with 2 borrowed and 1 proxy of a card When Check deck is run Then the line has the status "Copies and proxy" and reads "<name> in <zone>: 2 borrowed, 1 proxy." (with owned copies too, "1 owned, 2 borrowed, 1 proxy."); given a deck with borrowed copies and no such card Then the pass line reads "No card has both copies and proxies in one zone."; and given a deck with no borrowed copies Then every line reads as it does today.
- [ ] **AC-3.5** Given borrowed copies of a card in the member's decks When the card page is opened in the own collection Then Owned, In decks and Free to use count none of them, and the "In decks" table lists those decks and zones with a Borrowed column; and given none are borrowed Then the column is absent.
- [ ] **AC-3.6** Given a member who has borrowed copies When they open their collection table, grid or bulk mode, or export their collection Then no borrowed copy is there, and no total of their collection counts one.

### Story 4: The household sees who has it

**As a** member **I want** the household collection to show what is borrowed **so that** nobody looks for a card that is in someone's deck.

- [ ] **AC-4.1** Given borrowed copies When the household collection's table, grid or card page is opened Then they read "Borrowed by <name>" where a place is written, sorted as that text among places, and nowhere show the borrower's deck or zone.
- [ ] **AC-4.2** Given borrowed copies of a card When the household card page is opened Then Owned equals Free to use plus In decks plus a "Borrowed" count (absent at 0), and no "Add to deck" or "Use my copy" of the household collection offers a borrowed copy.
- [ ] **AC-4.3** Given a borrowed lot When its row menu is opened Then it holds "Mark returned…" and none of Edit, Move copies, Move to my collection or Remove; and when any of those is requested by hand Then 404 and nothing changes.
- [ ] **AC-4.4** Given borrowed lots under the filter When bulk mode is used in the household collection Then they have no checkbox, "Select all" and every bulk action leave them out, and the bar says "N borrowed copies can't be selected."; and given a loan location's id sent by hand as the filter Then nothing is selected.
- [ ] **AC-4.5** Given a borrowed copy When the location filter's "Borrowed" is chosen Then exactly the borrowed lots show; and given any location picker or the Locations page Then no loan location is in it; and given a search under "Borrowed" that matches nothing Then it reads `No borrowed cards in the household collection match "<q>".` (coordinator ruling on wording at Gate B, 2026-12-25; the maintainer may veto before merge); and given a household collection at its limit of 500 places and decks When a member borrows Then it lends, a loan neither counted toward the limit nor refused by it.
- [ ] **AC-4.6** Given a household with borrowed copies When the admin users page or a "household collection isn't empty" page is opened Then they are counted as the household's copies, and no admin page names a borrowed card.
- [ ] **AC-4.7** Given a household collection with no place and no deck and a borrowed copy When its table is opened Then the place column shows "Borrowed by <name>" and the location filter offers "Borrowed".

### Story 5: Give it back

**As a** borrower **I want** to return copies **so that** the household has them again.

- [ ] **AC-5.1** Given a deck row with borrowed copies When "Return to the household…" is chosen from its menu Then a page lists the borrowed lots of that printing in that zone with a count each, prefilled with all, and the button "Return to the household".
- [ ] **AC-5.2** Given 2 copies borrowed from "Binder" When 1 is returned Then 1 is free in "Binder" again (merged with a lot of the same identity), 1 stays borrowed, and the line reads "Returned 1 × <name> (<set · number>) to the household collection."; and given "Binder" was removed meanwhile Then it returns to no location.
- [ ] **AC-5.3** Given any member in the household collection When "Mark returned…" is chosen on a borrowed lot and saved Then a page has asked how many (all, prefilled), the copies return as in AC-5.2 and the borrower's deck shows them no more.
- [ ] **AC-5.4** Given a count out of range, or a source lot that would pass 9,999 When the return is sent Then 422 with "Choose from 1 to N copies." or "One lot can hold at most 9,999 copies." and nothing changes.
- [ ] **AC-5.5** Given a deck that holds borrowed copies and no owned ones When its removal is asked Then the confirmation says "3 borrowed copies go back to the household collection." and removing it returns them and removes the deck in one write; and given a deck that holds owned copies too Then it is refused as today, its borrowed copies untouched.
- [ ] **AC-5.6** Given a zone holding borrowed copies When a change of format drops it Then they are in Considering, still borrowed, joined to the lot of a loan of the same borrower and source already there, and the notice's count includes them.
- [ ] **AC-5.7** Given a loan location with 1 copy When that copy is returned Then the location and its `loans` row are gone.
- [ ] **AC-5.8** Given a borrowed lot whose finish or condition the catalog no longer offers When it is returned Then it returns.

### Story 6: Leaving, removal and deletion

**As a** member **I want** borrowed cards to stay accounted for when someone goes **so that** the household doesn't lose sight of them.

- [ ] **AC-6.1** Given a member who has borrowed 3 copies When they open "Leave household" Then the confirmation says "You've borrowed 3 copies from the household collection. They stay marked as borrowed by you until someone marks them returned."; when a manager opens "Remove" for them Then it says "<name> has borrowed 3 copies. They stay marked as borrowed until someone marks them returned."; and given none borrowed Then neither says anything more.
- [ ] **AC-6.2** Given that member has left or been removed When the household collection and the member's deck (which went with them) are opened Then the copies still read "Borrowed by <name>" and are not free, the deck shows no borrowed card, and no record links the loan to them or their deck.
- [ ] **AC-6.3** Given borrowed copies When an admin deletes the borrower Then the household reads "Borrowed by <the name they had>" until a member marks the copies returned.
- [ ] **AC-6.4** Given a linked borrower When an admin renames them Then the household shows the new name; and given an unlinked loan When its former borrower is renamed Then it keeps the old one.
- [ ] **AC-6.5** Given loans cut by a departure When the person joins the household again Then the loans stay unlinked and any member can mark them returned.
- [ ] **AC-6.6** Given a deck of my own that holds borrowed copies When I move it to the household collection (spec 141) Then it is refused with "Return the borrowed copies first." and nothing changes; and once they are returned it moves.

### Story 7: Export and import

**As a** household **I want** our export to say what is borrowed **so that** a restore doesn't call those cards free.

- [ ] **AC-7.1** Given borrowed copies When the household collection is exported Then each such lot's `location` is `{ "borrowed_by": <name>, "from": <source place's name or null> }`, lots of one identity, one comparison key of the borrower's name and one source are one lot with the summed quantity, the earliest `added_at`, the latest `changed_at` and the name as the oldest of them spells it, and the file validates against the version 5 schema.
- [ ] **AC-7.2** Given borrowed copies When the borrower exports their own collection Then the file holds none of them; and when that file is applied to it Then no loan changes.
- [ ] **AC-7.3** Given that household file When it is applied to an empty household collection and exported again Then the two are the same collection by the format's rule, the copies show "Borrowed by <name>" and are not free, and their loans have no borrower and no zone.
- [ ] **AC-7.4** Given a file with a borrowed lot When it is previewed, or an apply is sent, in an own collection Then it is refused with "This file has borrowed copies, which only a household collection can hold." and nothing changes.
- [ ] **AC-7.5** Given any copy is borrowed When a file is previewed in the household collection, or one previewed before is applied Then it says "3 copies are borrowed. Mark them returned before applying a file." and nothing changes.
- [ ] **AC-7.6** Given a file whose apply to an own collection would remove a deck or zone holding borrowed copies When it is applied Then it is refused inside the apply's write, naming the deck, and nothing changes; and given any other file Then it applies and leaves loans as they were.
- [ ] **AC-7.7** Given a household file whose borrowed copies of one identity (printing, finish, condition, price paid), over every borrower and source, sum past 9,999 When it is previewed or applied Then it reads "This file has more than 9,999 borrowed copies of one card in the same finish, condition and price paid." and nothing changes (decision 16; wording added while building, the maintainer may veto before merge).

### Story 8: Nobody reaches what isn't theirs

**As a** member **I want** borrowing to open nothing else of mine **so that** my own collection and decks stay private.

- [ ] **AC-8.1** Given a zone, deck, proxy or lot id of another account, or a household lot that isn't free When a borrow, return or "Mark returned" names it Then 404 (or AC-1.4's and AC-2.4's refusals for a lot that stopped being free) and nothing changes.
- [ ] **AC-8.2** Given the member leaves or is removed after the page was drawn When a borrow or a return from a deck is sent Then it is refused inside its write, and neither collection changes.
- [ ] **AC-8.3** Given a borrow or return page drawn in one collection When it is submitted after the session switched Then nothing changes and the drawn-for alert shows (spec 123 decision 7).
- [ ] **AC-8.4** Given a member of the household who is not the borrower When they use the app Then no page of theirs shows the borrower's deck, and a return from that deck is a 404.
- [ ] **AC-8.5** Given a failure part way through any borrow, return or deck removal When the write ends Then neither collection has changed.
- [ ] **AC-8.6** Given a page drawn while the member was in one household When they have joined another and it is sent Then nothing changes and it reads "Nothing was changed. Reload the page and try again."
- [ ] **AC-8.7** Given a deck's removal or format page When it is sent after the deck came to hold more borrowed copies than it held when the page was drawn, none included Then nothing changes and it reads that line: both forms carry the borrowed count the page was drawn with (coordinator ruling at Gate B, 2026-12-25).

### Story 9: The upgrade keeps every location

**As a** self-hoster **I want** the upgrade to change nothing I have **so that** I can run it unattended.

- [ ] **AC-9.1** Given an instance with places, decks, zones, proxies, placed lots and a scanner sitting's place When it upgrades Then every row and every pointer to a location is as it was, the foreign-key check is empty, foreign keys are on, and both partial unique indexes and every check of `locations` are present.
- [ ] **AC-9.2** Given a migration run that stopped part way When the app boots again Then it finishes.
- [ ] **AC-9.3** Given a loan exists When the migration is reversed Then it refuses, saying how many; and given none Then the old checks are back and `loans` is gone.

## Functional Requirements

### FR-1: One write across

**Must:** every write that touches both collections (borrow, return from a deck, "Use a household copy", removing a deck or changing its format while it holds borrowed copies) runs inside spec 139's crossing, which reads the membership inside the write. Whether a deck holds borrowed copies is judged inside that write. "Mark returned", a departure and a rename write the household collection only.
**Must not:** take an account, household or user id from a request; read anything of a borrower's account from a household page.

### FR-2: A borrowed lot is closed

**Must:** one spec lists every write route on a collection's lots and every writer of many lots (bulk move, condition change, bulk removal, import apply, the crossing movers) with what each does with a borrowed lot, and fails when a route is not listed.
**Must not:** add a borrowed lot to "free to use", a picker, a selection or an owned count of the borrower.

### FR-3: The borrower is shown, the deck is not

**Must:** the household reads a borrower's name only. A deck reads only loans linked to its zones, of the borrower signed in, in the household collection they belong to now.
**Must not:** show a loan of a former household in a deck.

### FR-4: Core stays collectible-agnostic

**Must:** take finishes, conditions, zone names and deck rules from the collectible's registrations.
**Must not:** name a collectible, a finish or a zone key other than `considering` in the loan, its pages or its file form.

### FR-5: Design system and words

**Must:** the new pieces are design-system patterns (below); every page passes spec 127's two standing checks.
**Must not:** say "you" of the borrower on a page of the household collection.

**What spec 113 did not draw.** Spec 113 names borrowing a non-goal and puts "Borrowed copies (#388)" out of scope. It drew nothing for them: no Borrowed count or tag on a deck row, no borrow choice in Add to deck, no household-copy page, no return or "Mark returned" page, no "Borrowed by" text, no filter choice and no confirmation sentence. This feature adds each to the design system, reusing the Proxy count's shape, Use my copy's list, Move copies' form and the place column's plain text, with any new CSS in `additions.css` and a component doc.

## Design and Contracts

### Data Model

- `locations.kind` gains `loan`: it has no parent, and is never a place, placeable or free; the 500 limit neither counts it nor applies to it. Its `name` is the borrower's name (decision 10; up to 100 characters, other kinds keep 60). Its `name_key` is the case fold of "borrowed by <name>" followed by U+0001 and a random token: unique per row, sorting with its label, and equal to no typed name, which can't hold a control character.
- New table `loans`: `account_id` (the household collection), `location_id` (unique; cascades), `borrower_id` (a user; nullable, nulled on delete), `zone_id` (a `deck_zone` of the borrower's account; nullable, nulled on delete), `from_location_id` (a household place; nullable, nulled on delete), timestamps. A linked loan has both `borrower_id` and `zone_id`.
- `zone_id` is the one key from one account's row into another's (ADR 0039).
- A departure nulls `borrower_id` and `zone_id` of the leaver's loans in the household they leave, inside the departure's write (`Household::Leaving`, the one place for what a departure does about the household collection). Neither the user nor the zone is deleted, so no foreign key does it.

### Where the new kind is read

| Reader of a location or a lot's place | With `loan` |
|---|---|
| `Location`'s scopes (`places`, `placeable`, `top_level`) and the check of room for a new one | none holds it; the check neither counts a loan nor runs for one |
| `Location#label`, `Location::Placement` | "Borrowed by <name>"; the file form below; its identity value is tagged, so nothing that reads an Array as a deck's zone reads it as one |
| `Lot.free` | unchanged: leaves it out |
| Card page (`Catalog::CardOverview`) | In decks counts lots in deck zones; Borrowed is its own |
| Collection table and grid | a loan opens the place column and the filter with no place or deck; the tile counts borrowed places by their label |
| `BulkSelection#lots` | leaves borrowed lots out, whatever the filter holds |
| Deck page's rows and what reads them (Decks page, `Catalog::DeckChecks`, `Catalog::DeckShape`) | a row gains `borrowed`; its total is owned, borrowed and proxy |
| Export, import preview and apply | the file form; the household refusal is judged before the held lots are read and again inside the apply's write |
| Deck removal and format change | decision 12 |

### Migration

Widening the `kind` and name-length checks makes SQLite rebuild `locations`, which other tables point at (lots restrict; decks, proxies and zones cascade; a scanner sitting's place is nulled). It runs outside a transaction with foreign keys off, so none of those fires (`AddDecks`' `down` is the precedent; its `up` copied no table). The widened constraints take new names, which is the guard of each step, so a stopped run finishes on the next boot. Lots are not rewritten.

Measured on 2026-12-25 with Rails 8.1.4's own rebuild (four rebuilds, one per constraint removed or added), on the development machine under load: 0.04 s with 1,000 locations and 10,000 lots; 3.5 s with 100,000 locations, 1,000,000 lots and 10,000 each of decks, proxies and sitting places. Every pointer was kept and the foreign-key check was empty. **Reversal:** `down` refuses (`IrreversibleMigration`, saying how many) while any loan exists; with none it drops `loans` and restores the checks at the same cost.

### Interface Contracts

| Action | Where | Answer |
|---|---|---|
| Borrow | Add to deck's form, the choice "household" | 303 with the line; 422 as AC-1.4 and AC-1.6; 404 as AC-8.1 |
| Use a household copy | a page and a write under the deck's proxy | as above, AC-2.4 |
| Return from a deck | a page and a write under the deck, naming zone and printing | 303; 422 as AC-5.4; 404 as AC-8.1 and AC-8.4 |
| Mark returned | a page and a write under the household lot | 303; 422; 404 for a lot that isn't borrowed |

Every form of a write that crosses carries the drawn-for `kind`, `direction=shared` and `household_stamp` (spec 139 decisions 2 and 4). A deck's removal and format pages carry them whenever households show.

### Export format (version 5, amended)

- A lot's `location` may also be `{ "borrowed_by": <string, not blank, at most 100 code points>, "from": <a name of the file's locations, or null> }`. The writer writes it in a household collection's file only.
- For lot identity its place is its own kind of value: borrowed, the comparison key of `borrowed_by`, and `from`'s comparison key or null. It equals no location's and no zone's. The comparison key is the one a location's name has (NFC, White_Space collapsed, case folded), though `borrowed_by` is written as the user's name is stored.
- `from` not among the file's locations is `unknown_location`.
- Two files are the same collection when such lots agree on `borrowed_by` and `from` as written.
- The coverage tables list `loans`: the borrower is carried as a name and `from` as `from`; `borrower_id` and `zone_id` are not carried.

### Consumed from spec 139

Spec 139 as merged (PR #587, `main` at 4d06908b) and ADR 0038, checked against the code on 2026-12-25 before planning.

| Consumed | Use here |
|---|---|
| `Household::Crossing.write(user:, to:, stamp:) { \|source, destination\| … }` and `Household::Crossing::Refused` | every write of FR-1, `to: "shared"`: source is the member's own account, destination the household's |
| Its block's rules: it reads every row it judges itself, by id, through the two accounts; no rescue inside and no `ActiveRecord::Rollback`; it joins a caller's transaction | the borrow, return and household-copy objects; a refusal is raised out of the block or decided before any write |
| `Household::Crossing.stamp`, the form field `household_stamp`, the field `direction` | every crossing form here |
| The lock: SQLite's one write lock, taken by the crossing's first statement (one that touches no row), also inside a caller's transaction; no row locks, and ADR 0038 states no order of rows | two borrows of the last copy are serialized |
| `CrossesCollections`: 404 unless households show, 404 for a wrong `direction`, a `Refused` lands by the request's own address with the reload alert, in `refuse_crossing`, which a controller may override; its views get `other_kind`, `other_collection` and `household_stamp` | the return and household-copy controllers include it. Add to deck, deck removal and the format change also serve a person with no household showing, so they take only the `Refused` landing |
| ADR 0038 decision 4 (what never crosses) and decision 5 (a lot's id never crosses; "a lasting tie … is for the feature that needs it to add here") | decision 4 here; ADR 0039 adds the tie |
| `Lot::Crossing`, `GET /lots/:lot_id/crossing/new`, `POST /lots/:lot_id/crossing` and the row menu item | the move has no guard of its own for a borrowed lot; this feature adds it, and all refuse or omit one (AC-4.3) |
| `CollectionPagesHelpers` (`crossing_pages`, `crossing_write_routes`, the crawl that expects `household_stamp`) and `CollectionLanding` | this feature adds its pages, writes, result lines and sentences to them. `crossing_pages` lists its page for either collection, and this feature's crossing pages exist for one's own only, so the list goes by the collection's kind. The crawl covers forms that post to a crossing route, so a spec of this feature holds the stamp on the three mixed forms while households show |
| "Nothing was changed. Reload the page and try again." | AC-8.6, AC-8.7 |
| `Lot#revise!(attributes, shown_quantity:, shown_location:)` and `Lot#remove!`, which read the lot again inside their writes, as `Lot::Move` and the bulk removal's Undo do | unchanged: no existing lot row becomes borrowed (decision 4), so a borrowed lot's edit, move and removal are refused where the lot is found |

**Asked of the specs built beside this one.** #386 (spec 140) takes its lots from the bulk selection, which leaves borrowed lots out here; if it reads lots another way it leaves them out too. #387 (spec 141) refuses to move a deck that holds borrowed copies ("Return the borrowed copies first."). This feature merges after both (the coordinator, 2026-12-25): for whichever of them has merged before it, its loan guards are this feature's to add; one that has not adds its own. As built (2026-12-25): spec 141 had merged, and its guard is AC-6.6; spec 140 had not, so **the guard that keeps borrowed lots out of its bulk move is owed by spec 140**.

## Non-Functional Requirements

### Performance

The deck page, the Decks page and the card page read loans in a fixed number of queries, whatever the number of loans. A borrow or return writes a fixed number of rows per lot picked.

### Security

Decisions 7 and 11; another account's record is a 404, never a 403. A deleted or departed person's name stays in the household collection while copies are marked borrowed by them, and in files it exports; marking the copies returned removes it.

### Reliability

Each borrow and return is one write under SQLite's single write lock; of two members borrowing the last copy, the second is judged on what the first left.

### Hosted door

Cost per account: per borrower, deck zone and source place holding borrowed copies, one `locations` row and one `loans` row, and at most one extra `lots` row per borrowed identity; all are removed on return. No job, no stored file, no admin view beyond the copy counts admins already see. Choices are the account's and the household's.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The last free copy was taken meanwhile | AC-1.4 or AC-2.4; nothing moves |
| The deck or zone was removed meanwhile | 404; nothing moves |
| The borrower left or was removed meanwhile | the drawn-for alert, the reload line or 404; nothing moves |
| The copies were already marked returned | the return is 404, or the range error on what is left |
| Removing a deck would push a household lot past 9,999 | refused with the cap sentence; deck and loans unchanged |

## Open Questions

None.

## Out of Scope (Future Considerations)

- #259's loan to a person outside the household: a loan with a name and no borrower or deck.
- Saying on the own collection's card page that the household has a free copy.
- A history of who borrowed what.

## Supersedes

- [Spec 123](../123-household-shared-collection/spec.md) decision 12 and ruling Q3, in part: the household's file names a member who has borrowed copies. Decision 13, in part: a file holding borrowed lots applies only to a household collection, and decision 13's refusals.
- [Spec 041](../041-move-many-lots/spec.md) and [spec 006](../006-collection-list-view/spec.md), in part: "Select all" leaves borrowed lots out.
- [Spec 073](../073-card-page-deck-stats/spec.md), in part: "In decks" counts lots in deck zones, not every lot that isn't free.
- [Spec 079](../079-deck-checks/spec.md), in part: the copies-and-proxies lines of a deck with borrowed copies.
- [Spec 070](../070-replace-proxy-with-copy/spec.md) and [spec 071](../071-add-to-deck-from-card-page/spec.md), in part: each gains the household as a source.
- [Spec 141](../141-move-deck-between-collections/spec.md), in part: a deck that holds borrowed copies is refused a move (AC-6.6), the refusal spec 141 left to this one.

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the loan, departure, the one cross-account key), [collection and lots](../../architecture/collection-and-lots.md) (the loan kind, borrowed lots, decks), [data portability](../../architecture/data-portability.md), `docs/export-format/`, the design system, `.claude/rules/multi-tenancy.md`.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-25 | First draft from #388, ruling 47 and the maintainer's rulings on Q1 to Q4 |
| 0.2.2 | 2026-12-25 | Approved at Gate A; the spec's choices recorded as coordinator rulings; who adds the loan guards of specs 140 and 141 |
| 0.2.1 | 2026-12-25 | Review round 2 (no Blocking or Major): the room check, the folded name in a file, spec 139 0.3.1, the check's status word, the format change as the one other change of a borrowed lot |
| 0.2.0 | 2026-12-25 | Review round 1: spec 139's draft 0.2.0 consumed (the household stamp, `direction`, `Lot::Crossing`); where the new kind is read; the name rules and the departure's write; format change and loans; the cap by identity; the migration claim corrected and re-measured; AC-4.7, AC-5.8, AC-8.6, AC-8.7 and Story 9 |
| 0.2.3 | 2026-12-25 | Spec 139 merged: the names it gives were checked against the code. Added: the move to the other collection has no borrowed guard of its own, the crawl's list of crossing pages goes by the collection's kind, and `Lot#revise!` and `Lot#remove!` stay as they are |
| 0.2.4 | 2026-12-25 | Gate B: AC-8.7 refuses whenever the deck holds more borrowed copies than the page was drawn with; AC-4.5 gains the sentence of a "Borrowed" search that matches nothing |
| 0.2.5 | 2026-12-25 | Built: AC-7.7 added, so that a hand-made household file cannot break decision 16's cap |
| 0.2.6 | 2026-12-25 | Spec 141 merged: AC-6.6 refuses a move of a deck that borrows; the bulk move's guard is owed by spec 140 |
