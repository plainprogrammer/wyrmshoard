# Feature 141: Move a deck between my collection and the household's

**Type:** architectural
**Status:** Approved
**Version:** 1.0.2
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Branch:** `141-move-deck-between-collections`
**Issue:** [#387](https://github.com/plainprogrammer/wyrmshoard/issues/387)
**Depends on:** [spec 139](../139-move-copies-between-collections/spec.md) (#385, move copies between collections, v0.3.5, merged in #587) and its [ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md) (Accepted); [spec 113](../113-households-design-system/spec.md) (the action, the pages and the words, ruled) and its [MoveBetweenCollections](../../design-system/components/MoveBetweenCollections.md) component; [spec 123](../123-household-shared-collection/spec.md) with [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md); [ADR 0028](../../adr/0028-decks-are-locations-with-zones.md) (a deck is a location whose zones are child locations).
**Plan:** retired in `460e5376750cd5337f92ff27041794434f46533d`; read it with `git show 460e5376750cd5337f92ff27041794434f46533d^:./docs/specs/141-move-deck-between-collections/plan.md`
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) and [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A household keeps one collection together beside each member's own (spec 123), but a deck stays in the collection it was made in. A member who built a deck of their own and wants the household to use it, or takes a household deck for their own, has to make it again in the other collection, zone by zone, proxy by proxy, and record its copies a second time. A deck moves whole: its name, format, zones, copies and proxies, in one step.

## Goals

- A member moves a whole deck from their own collection to the household collection, or back, from the deck's page.
- Everything the deck is made of arrives as it left: name, format, zones, copies (with printing, finish, condition and price paid) and proxies.
- A move that the destination can't take is refused with a sentence saying why, and changes nothing.
- Nothing in the collection the deck left still points at it or shows any of it.

## Non-Goals

- Moving single copies or a selection of lots (spec 139, #385), or lending (#386, #388).
- Moving a place, or moving several decks at once.
- Renaming or merging as part of a move: a clash of names is refused, never resolved.
- Converting a price paid between currencies (spec 113 Q3).
- Changing any wish.
- A move from anywhere but the deck's page: the Decks list's rows and the removal pages gain nothing (spec 113 decision 11).
- A record of who moved a deck or when.

## Users and Context

**Primary users:** a member of a household that has a household collection, moving a deck into it or out of it. Any member may do either, as any member may change or remove anything in the household collection (spec 123).
**Secondary users:** the other members, whose household collection gains or loses a deck.
**Usage context:** from a deck's page, on a phone or a computer, working in the collection that holds the deck.
**User mental model:** the deck is a box with its cards in it. Moving the box moves what is in it.

## Terms

- **Source:** the collection the request works in, which holds the deck. **Destination:** the other of the two collections: the member's own, or their household's.
- **The deck:** its name, its format and collectible type, its zones (each with its key and name), the lots in its zones and the proxies in its zones (ADR 0028, spec 068).

## Decisions

1. **What moves.** The deck and everything in it, as it is at the moment of the write: what another member or tab added or took out after the confirmation page was drawn goes, or stays gone, with it. The confirmation's counts and currency paragraph describe the moment it was drawn, and the move doesn't compare. Each lot keeps its printing, finish, condition, price paid, quantity and zone; each proxy its printing, finish, quantity and zone; zones and proxy lines keep their order. The destination's rows are new, added and changed at the time of the move, as a crossing's new lot is (spec 139 decision 7; ADR 0038: what describes the source doesn't cross). Nothing is judged against the catalog or the registrations, so a deck no save would accept today still moves. Nothing merges: the destination has no zone of this deck, so no copy limit can be reached.
2. **The destination's two rules hold.** Its places and decks share one name space, compared as `Location::Name` compares, and it holds at most 500 of them (`Location::MAX_PER_ACCOUNT`; zones don't count). Both are judged at the write, in this order: the name, then the limit. A zone's name is never compared with anything outside its deck.
3. **Wishes don't change.** No wish of either collection is added, changed or removed. A wish's "You own" count follows the copies, so it falls in the source and rises in the destination. A wish is never marked as got by a move (spec 117 keeps Got it an explicit act).
4. **Price figures.** A deck has no price figure of its own. A price paid is stored as a number without a currency and is not converted: it reads in the destination's currency, and the confirmation says so when the two collections' currencies differ and a moving lot has a price paid (spec 113 Q3). A market price is never stored with a copy and is read in the destination's currency by the reader's existing rule.
5. **Working state that points at the deck ends or lets go**, for every member who holds some in the source, not only the one moving. Each kind behaves as it already does when its copies or location are removed (Story 4). It is not moved to the destination.
6. **The words are spec 113's** (decisions 8, 9 and 11). This spec adds two first sentences it does not give: for a deck with proxies and no copies, "It moves whole, with 2 proxies in its zones.", and for an empty deck, "It moves whole. Its zones are empty."
7. **A deck move is a crossing** (ADR 0038): the other collection is found from the member and never named by an id in a request, the move carries a direction, and its form pins the household it was drawn for with a signed stamp (spec 139 decision 4).
8. **The rows are made again.** The destination gets a new deck location, `decks` row, zones, lots and proxies, and the source's are deleted in the same write. This is ADR 0038's rule for a lot's row, applied to every row of the deck. So the deck has a new address, its old one answers 404 everywhere, and everything that held the id of a moved row (a stale request, a stored filter, an Undo, a list line) finds nothing: the existing foreign keys and lookups do what they do when a row is removed. Keeping the ids was rejected: a request that had read a zone, a lot or a proxy before the move could then write across the two collections, and moving a deck back would revive filters and Undos that had ended.
9. **Writes that would break in a race with a move are fixed, each by the spec whose move first exposes it** (the coordinator's ruling at Gate A). A move of one lot already exposes the lot edit, so spec 139 fixes it and this spec consumes the fix (C7): an edit that read the lot before the move and then merges with a twin lot adds the moved copies to the twin, leaving them in both collections. Only a deck move takes away a zone, so this spec fixes the other three, each of which raises a server error today when its location goes between its read and its write: adding a proxy then answers 404, and number entry's add and the scanner's Set answer as for a location that was already gone. The plan review found a fourth that a removed lot raises today and no spec has fixed: bulk mode's ticks, saved for a lot that has gone. This spec fixes it too, since AC-4.8 allows no server error: the gone lot is not ticked.

## User Stories

### Story 1: Move my deck to the household collection

**As a** member of a household
**I want** to move one of my decks into the household collection
**So that** everyone in the household can use it

**Acceptance criteria:**

- [ ] **AC-1.1** Given households show and a member works in their own collection When they open a deck's page Then its "…" menu holds "Change format", "Move to household collection…", a separator and "Remove deck", in that order, and the Decks list's rows are as before.
- [ ] **AC-1.2** Given households don't show to the member (spec 113 decision 3) When they open a deck's page Then the menu has no move item and the page is as before.
- [ ] **AC-1.3** Given a deck "Goblins" holding 74 copies and 2 proxies When the member follows the menu item Then a confirmation page has the heading "Move Goblins to the household collection?", the sentences "It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there.", a "Move deck" button and a "Cancel" link back to the deck; its form carries `kind`, `direction` and `household_stamp`, and nothing is written.
- [ ] **AC-1.4** Given decks holding 1 copy and 1 proxy; copies and no proxy; proxies and no copy; and neither When each confirmation page is opened Then the first sentence reads in turn "It moves whole, with 1 copy and 1 proxy in its zones.", "It moves whole, with 74 copies in its zones.", "It moves whole, with 2 proxies in its zones." and "It moves whole. Its zones are empty."; a count of 1,000 or more is written with a separator.
- [ ] **AC-1.5** Given a Commander deck with lots in two zones, proxies in two zones and nothing of its name in the household collection When the member presses "Move deck" Then the household collection holds a deck of that name, collectible type and format, with the same zones by key and name in the same order, each holding the same lots (printing, finish, condition, price paid, quantity) and the same proxies (printing, finish, quantity) in the same order, every new lot added and changed at the time of the move, and the member's own collection holds no location, deck, lot or proxy of it.
- [ ] **AC-1.6** Given the same move When it is done Then the member is on the Decks page of their own collection (303), which says "Moved Goblins to the household collection." and no longer lists the deck; after switching, the household collection's Decks page lists it with the same copy and proxy counts.
- [ ] **AC-1.7** Given decks each with one of: no copies and no proxies; a format the instance no longer registers; a zone whose key its format no longer lists; a lot or proxy whose finish or condition its printing no longer offers; a retired printing; a proxy of another collectible type than the deck's (spec 068 decision 19) When each is moved Then each arrives as it was.
- [ ] **AC-1.8** Given other decks, places and unplaced lots in both collections When a deck is moved Then none of them changes.
- [ ] **AC-1.9** Given a deck has moved When its old deck page, edit, format, removal, check, proxy, bulk-mode and move addresses are requested, in either collection Then each answers 404.
- [ ] **AC-1.10** Given another member of the household working in the household collection When they open the Decks page after the move Then they see the deck and can change it, move copies out of it and remove it as any household deck.

### Story 2: Take a household deck into my collection

**As a** member of a household
**I want** to move a household deck into my own collection
**So that** it is mine to keep and nobody else sees it

**Acceptance criteria:**

- [ ] **AC-2.1** Given a member (not only a manager) works in the household collection When they open a deck's page Then the menu item reads "Move to my collection…".
- [ ] **AC-2.2** Given that item is followed for "Goblins" Then the page has the heading "Move Goblins to your collection?", and its second sentence is "Only you can see it there."
- [ ] **AC-2.3** Given they press "Move deck" Then the deck is in their own collection with everything it held (as AC-1.5), no other member's collection gains or loses anything, and they are on the household collection's Decks page, which says "Moved Goblins to your collection."
- [ ] **AC-2.4** Given a deck moved to the household collection and back by the same member Then it has the name, format, zones, lots (printing, finish, condition, price paid, quantity) and proxies it had before both moves.
- [ ] **AC-2.5** Given a household of one that has a household collection with a deck in it (its other members left) When that member moves the deck to their own collection Then it moves. If that leaves the household collection empty, households stop showing once they work in their own collection (spec 113 decision 3), and the deck can't be moved back.

### Story 3: A move the destination can't take, or that mustn't happen

**As a** member of a household
**I want** to be told why a deck can't move
**So that** I can fix it and lose nothing

**Acceptance criteria:**

- [ ] **AC-3.1** Given the destination has a place or a deck whose name compares equal to the deck's (case, width and surrounding space aside, as for any new name) When the member presses "Move deck" Then a page (409) has the heading "Goblins can't move yet", one action "Back to Goblins" and the sentence "The household collection already has a place or a deck named “Goblins”. Rename one of them, then move the deck." (to the member's own collection: "Your collection already has a place or a deck named “Goblins”. …"), the name written as the deck's, and neither collection changes.
- [ ] **AC-3.2** Given the destination holds 500 places and decks and none has the deck's name When the member presses "Move deck" Then the same page shape says "The household collection already has 500 places and decks. Remove one, then move the deck." (or "Your collection already has …") and neither collection changes.
- [ ] **AC-3.3** Given the destination holds 499 places and decks, and zones beyond that number When the deck is moved Then it moves.
- [ ] **AC-3.4** Given a destination that both has the name and is at 500 When the move is made Then the page says the name sentence.
- [ ] **AC-3.5** Given the destination gains the name or its 500th place or deck after the confirmation page was drawn When "Move deck" is pressed Then the refusal of AC-3.1 or AC-3.2 is shown and nothing changes.
- [ ] **AC-3.6** Given a confirmation page drawn in one collection and the session switched to the other before "Move deck" is pressed Then nothing moves and the drawn-for alert is shown, as for any write (spec 123 decision 7).
- [ ] **AC-3.7** Given another account's deck id, a place's id, a zone's id or an id that isn't digits only When the confirmation page or the move is requested Then each answers 404 and nothing changes.
- [ ] **AC-3.8** Given households don't show to the member (a member alone with an empty household collection, or one removed since the page was drawn who now has none) When the confirmation page is requested, or a move sent by hand or from the stale page with a `kind` the drawn-for rule accepts Then each answers 404 and nothing changes.
- [ ] **AC-3.8a** Given a confirmation page drawn in one household When the member has left it and joined another, and the form is sent Then no collection changes: in their own collection they land on Decks and read "Nothing was changed. Reload the page and try again." (the drawn-for alert where the session's collection changed). A form with no stamp or an altered one is answered with the same reload alert.
- [ ] **AC-3.9** Given a move whose direction is missing, names the source's own kind or is any other word When it is sent Then it answers 404 and nothing changes.
- [ ] **AC-3.10** Given the deck was removed, or moved by another member, after the confirmation page was drawn When "Move deck" is pressed Then the answer is 404 and nothing changes; a second press of the same button is likewise 404.
- [ ] **AC-3.11** Given a step of the move fails after its first row has been written (the plan names the step a spec makes fail) When the move is attempted Then both collections are as before it: no location, deck row, lot, proxy or working state has changed.
- [ ] **AC-3.12** Given a signed-out visitor When either address is requested Then they are sent to sign in.

### Story 4: Nothing left behind points at the deck

**As a** member with a list, a sitting or a selection that touched the deck
**I want** those to say the copies are gone
**So that** nothing shows or changes a card in a collection it isn't part of

Every criterion here holds for the member who moved the deck and for another member's working state in the household collection.

**Acceptance criteria:**

- [ ] **AC-4.1** Given a scanner sitting whose place is a zone of the deck When the deck moves Then the sitting has no place, keeps its condition and entries, and its next card goes to no location; a sitting left with no entry, place or condition is dropped as after a removed location (spec 040).
- [ ] **AC-4.2** Given sitting entries whose copies are in the deck When it moves Then each reads as changed in the collection, names no place or condition of the moved copy and offers no Undo (spec 009 AC-3.6).
- [ ] **AC-4.3** Given number-entry lines whose copies are in the deck When it moves Then each reads as changed, names no place and offers no Undo (spec 026 AC-3.4); wish lines are as before.
- [ ] **AC-4.4** Given a Got it that added copies to a zone of the deck, not yet undone When the deck moves and Undo is pressed Then it is refused as for copies that have changed (spec 117 decision 8), and neither a wish nor a lot changes.
- [ ] **AC-4.5** Given a bulk selection with lots of the deck ticked, or "Select all" under a filter for the deck or one of its zones When the deck moves and a bulk action is then requested Then no moved lot is changed, moved or removed, and where nothing else is selected the request answers as it does for lots that are gone (an action's page asks to select an item; a submitted action says the selected items are no longer in the collection, spec 127 decision 6).
- [ ] **AC-4.6** Given a bulk removal of copies that were in the deck's zones, not yet undone When the deck moves and Undo is pressed Then the copies come back in the source with no location and the message counts them, as after the deck's removal (spec 032 P5).
- [ ] **AC-4.7** Given any address or form that names the deck or a zone of it (a collection filter, a bulk move, number entry, the lot form, Move copies, Add to deck, Got it, the scanner) When it is requested or sent after the move Then it behaves as for a removed location: nothing is written into the moved deck.
- [ ] **AC-4.8** Given any request, in either collection, that read the deck, a zone, a lot or a proxy of it before the move and writes after it When it writes Then no lot or proxy of one collection is in a location of the other, no copy or proxy the deck held is added to the source, and no moved row is changed or deleted: the request writes nothing of the deck, answering 404, the sentence it gives for a location that is gone, or as it answers today for a record removed under it, or what it writes is in no location. None answers with a server error.
- [ ] **AC-4.9** Given an import preview made in either collection before the move When it is applied after it Then the apply is judged against its collection as that is after the move, by spec 028 decision 13 in its order (refused, nothing to change, stale with the new preview, applied). It writes nothing of the other collection.

### Story 5: The rest of each collection follows

**Acceptance criteria:**

- [ ] **AC-5.1** Given wishes for cards in the deck in both collections When it moves Then every wish has the same quantity, printing, finish, price and note as before, and each "You own" count reflects the copies now in that collection.
- [ ] **AC-5.2** Given the source's currency is USD, the destination's GBP and a moving lot has a price paid When the confirmation page is opened Then it also says "Prices paid stay as written and are read in GBP there."; with the same currency, or no price paid on any moving lot, the paragraph is absent.
- [ ] **AC-5.3** Given that move is made Then each lot's stored price paid is the same number, shown in GBP, and market prices are shown as for any GBP collection.
- [ ] **AC-5.4** Given the move is made When each collection is exported Then the deck, its copies and its proxies are in the destination's file and not in the source's, and the format's version is unchanged.
- [ ] **AC-5.5** Given a card with copies in the deck When its card page is opened in each collection Then Owned, In decks, Free to use and "In decks" reflect the move.

## Functional Requirements

### FR-1: One write

**Must:**
- Make the destination's rows, delete the source's and end the source's references to them in one transaction; all or none (AC-3.11).
- Judge inside that transaction that the deck is still the source's, the destination still the member's, and the name and limit rules.

**Must not:**
- Leave any lot, proxy, location or working-state record of one collection referring to a location or lot of the other (AC-4.8).
- Change any wish, any other deck, any place or any unplaced or placed lot outside the deck.

### FR-2: Tenancy

**Must:**
- Find the deck through the source collection and the destination from the signed-in member.

**Must not:**
- Read an account, a household or a user id from the request.
- Show in the source anything of a moved lot, proxy or zone after the move.

### FR-3: Words and the standing checks

**Must:**
- Use spec 113's words, and pass spec 127's two standing checks, adding to each only the sentences of this move that name the member's own collection from inside the household's, each with its reason.
- Keep the deck's files naming no collectible, format or zone key but `considering` (`spec/deck_core_spec.rb`).

**Must not:**
- Use "transfer", "share" or "give" for a move.

## Design and Contracts

### Data Model

No schema change is required by this spec. After a move (decision 8):

- the destination holds a new top-level location with a new `decks` row, new zones as its child locations, and a new lot or proxy for each one the deck had, all of the destination account;
- each new lot's `lot_key` equals what `Lot.key_for` gives for its new zone's id (ADR 0025);
- the source's deck location, `decks` row, zones, lots and proxies are deleted, so what referred to them is emptied or removed by the foreign keys that exist.

### Interface Contracts

| Request | Answers |
|---|---|
| `GET /decks/:deck_id/crossing/new` | 200, the page of AC-1.3 or AC-2.2; 404 as AC-3.7 and AC-3.8 |
| `POST /decks/:deck_id/crossing` with `kind`, `direction`, `household_stamp` | 303 to Decks with the result line; 409 with the refusal page; 404 as AC-3.7 to AC-3.10; a stale stamp as AC-3.8a; a `kind` that is not the working collection's as spec 123 decision 7 |

The order of the answers is spec 139's: sign-in, the drawn-for rule, households show (404), the direction (404), then inside the write the stamp, the deck (404), the name (409) and the limit (409). Nothing reads the deck before the crossing begins.

### Consumed from spec 139

Checked on 2026-12-25 against what spec 139 merged (v0.3.5, ADR 0038, `main` at `4d06908b`).

| Id | From spec 139 | What this spec does with it |
|---|---|---|
| C1 | `Household::Crossing.write(user:, to:, stamp:) { \|source, destination\| … }`: one transaction that takes SQLite's write lock itself, so also inside a caller's, query cache off; reads the user's own account and their household's shared one; raises `Household::Crossing::Refused` having written nothing; rolls back when the block raises; a caller with its own transaction never rescues inside it | The deck's mover (`Deck::Crossing`, named as `Lot::Crossing` is) reads and writes only inside the block, by id through the two accounts |
| C2 | `Household::Crossing.stamp(household_collection)`, sent as `household_stamp` | The confirmation form carries it (AC-1.3, AC-3.8a) |
| C3 | The controller concern `CrossesCollections`: 404 unless households show; the other kind and collection for the page; 404 for a wrong `direction`; a `Refused` lands by the request's address (Decks, for an address under `decks/`) with the reload alert | The deck's crossing controller includes it |
| C4 | Spec support: `crossing_pages(records)`, `crossing_write_routes` (derived from the controllers that include `CrossesCollections`) and `crossings_show?` in `CollectionPagesHelpers`; the drawn-for crawl expects `household_stamp` on every form that posts to a crossing route | Adds its page to `crossing_pages`, its write to the table of result lines and its sentences that say "your" or "my" to the sweep's list. That table writes from inside the household collection, so its row is the move into the member's own, whose line names no household collection and is excepted there with that reason; the other direction's line is pinned in this move's own request spec |
| C5 | Spec 139 decisions 6 and 7 and ADR 0038 decisions 4 and 5: what crosses, and no source record refers to a destination row afterwards | Decisions 1, 5 and 8 |
| C6 | The address shape `/lots/:lot_id/crossing` | `/decks/:deck_id/crossing` |
| C7 | Its decision 10: `Lot#revise!(attributes, shown_quantity:, shown_location:)` reads the lot again inside its write and answers 404 when it has gone; a lot's removal and a bulk removal's Undo read again too | AC-4.8 relies on it for a lot's edit and removal. A new write of a lot read before its transaction does the same |

## Non-Functional Requirements

### Performance

- A move writes its lots and proxies in batches, so its statements never grow one per lot or proxy; none grows with a lot's quantity. The confirmation page's queries do not grow with the deck. A crossing holds the database's one write lock for its whole length, so the move's work stays well inside the busy timeout (ADR 0038).

### Security

- Signed in only; the tenancy rules of FR-2; no new cross-account read beyond the member's own two collections.

### Reliability

- A busy database or a failed statement leaves both collections as they were, and the member can press again.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The destination has the name, or is at 500 | The refusal page, 409; nothing changes (AC-3.1 to AC-3.5) |
| The session switched collections since the page was drawn | The drawn-for alert; nothing changes (AC-3.6) |
| The deck is gone or moved | 404 (AC-3.10) |
| The member lost the household collection, or changed household | 404 or the reload alert; nothing moves (AC-3.8, AC-3.8a) |
| A failure partway | Both collections as before (AC-3.11) |

## Open Questions

None.

## What spec 142 adds

Spec 142 (borrowing, ADR 0039) lets a member's own deck hold copies borrowed from the household. A deck that holds borrowed copies must not move, and spec 142 adds that refusal to this move. This spec has no borrowed copies to refuse.

## Out of Scope (Future Considerations)

- Offering the move from the Decks list or a removal page.
- Moving a place with its lots.
- Telling the other members that a deck came or went.

## Area docs changed

`docs/architecture/collection-and-lots.md` (the deck's move, beside spec 139's), `docs/architecture/tenancy-and-accounts.md` (a second write across two collections), the design system's `MoveBetweenCollections.md` (the deck confirmation's form, to match C1) and `CLAUDE.md`'s project status.

## Supersedes

As spec 139 does for a lot, for the deck's confirmation and result line:

- Spec 123 AC-8.2, in part, and spec 127 AC-4.1 and decision 4, in part: inside the household collection they say "your collection", naming the member's own collection as the destination.
- ADR 0036, in part, is ADR 0038's: a deck move is a crossing.

The index's rows of specs 123 and 127 record the other direction with the build.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-25 | Initial spec, approved by the coordinator under the maintainer's delegation; the lot edit's race is spec 139's (decision 9, C7) |
| 1.0.1 | 2026-12-25 | Checked against spec 139 as merged (v0.3.5): C4 corrected (the result-lines table writes from inside the household), C7 met, and what spec 142 adds noted. No criterion changed |
| 1.0.2 | 2026-12-25 | Plan review: decision 9 names bulk mode's ticks as a fourth racing write. No criterion changed |
