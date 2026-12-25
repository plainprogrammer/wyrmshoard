# Feature 141: Move a deck between my collection and the household's

**Type:** architectural
**Status:** Draft
**Version:** 1.0.0
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Branch:** `141-move-deck-between-collections`
**Issue:** [#387](https://github.com/plainprogrammer/wyrmshoard/issues/387)
**Depends on:** spec 139 (#385, move copies between collections, with ADR 0038), built in parallel and not yet on `main`; [spec 113](../113-households-design-system/spec.md) (the action, the pages and the words, ruled) and its [MoveBetweenCollections](../../design-system/components/MoveBetweenCollections.md) component; [spec 123](../123-household-shared-collection/spec.md) with [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md); [ADR 0028](../../adr/0028-decks-are-locations-with-zones.md) (a deck is a location whose zones are child locations).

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

1. **What moves.** The deck and everything in it, as it is at the moment of the write: what another member or tab added or took out after the confirmation page was drawn goes, or stays gone, with it. Each lot keeps its printing, finish, condition, price paid, quantity, zone and the time it was added; each proxy keeps its printing, finish, quantity and zone. Nothing merges: the destination has no zone of this deck, so no copy limit can be reached.
2. **The destination's two rules hold.** Its places and decks share one name space, compared as `Location::Name` compares, and it holds at most 500 of them (`Location::MAX_PER_ACCOUNT`; zones don't count). Both are judged at the write, in this order: the name, then the limit. A zone's name is never compared with anything outside its deck.
3. **Wishes don't change.** No wish of either collection is added, changed or removed. A wish's "You own" count follows the copies, so it falls in the source and rises in the destination. A wish is never marked as got by a move (spec 117 keeps Got it an explicit act).
4. **Price figures.** A deck has no price figure of its own. A price paid is stored as a number without a currency and is not converted: it reads in the destination's currency, and the confirmation says so when the two collections' currencies differ and a moving lot has a price paid (spec 113 Q3). A market price is never stored with a copy and is read in the destination's currency by the reader's existing rule.
5. **Working state that points at the deck ends or lets go**, for every member who holds some in the source, not only the one moving. Each kind behaves as it already does when its copies or location are removed (Story 4). It is not moved to the destination.
6. **The words are spec 113's** (decisions 8, 9 and 11). This spec adds only the sentence for a deck with no copies and no proxies, which spec 113 does not give: "It moves whole. Its zones are empty."
7. **The other collection is found from the member**, never named by an id in a request (ADR 0036). A move carries a direction.

## User Stories

### Story 1: Move my deck to the household collection

**As a** member of a household
**I want** to move one of my decks into the household collection
**So that** everyone in the household can use it

**Acceptance criteria:**

- [ ] **AC-1.1** Given households show and a member works in their own collection When they open a deck's page Then its "…" menu holds "Change format", "Move to household collection…", a separator and "Remove deck", in that order, and the Decks list's rows are as before.
- [ ] **AC-1.2** Given households don't show to the member (spec 113 decision 3) When they open a deck's page Then the menu has no move item and the page is as before.
- [ ] **AC-1.3** Given a deck "Goblins" holding 74 copies and 2 proxies When the member follows the menu item Then a confirmation page has the heading "Move Goblins to the household collection?", the sentences "It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there.", a "Move deck" button and a "Cancel" link back to the deck, and nothing is written.
- [ ] **AC-1.4** Given decks holding 1 copy and 1 proxy; copies and no proxy; proxies and no copy; and neither When each confirmation page is opened Then the first sentence reads in turn "It moves whole, with 1 copy and 1 proxy in its zones.", "It moves whole, with 74 copies in its zones.", "It moves whole, with 2 proxies in its zones." and "It moves whole. Its zones are empty."; a count of 1,000 or more is written with a separator.
- [ ] **AC-1.5** Given a Commander deck with lots in two zones, proxies in two zones and nothing of its name in the household collection When the member presses "Move deck" Then the household collection holds a deck of that name, collectible type and format, with the same zones by key and name, each holding the same lots (printing, finish, condition, price paid, quantity, time added) and the same proxies (printing, finish, quantity), and the member's own collection holds no location, deck, lot or proxy of it.
- [ ] **AC-1.6** Given the same move When it is done Then the member is on the Decks page of their own collection (303), which says "Moved Goblins to the household collection." and no longer lists the deck; after switching, the household collection's Decks page lists it with the same copy and proxy counts.
- [ ] **AC-1.7** Given a deck with no copies and no proxies, a deck with no zones (left by an import's repair) and a deck whose format the instance no longer registers When each is moved Then each arrives as it was.
- [ ] **AC-1.8** Given other decks, places and unplaced lots in both collections When a deck is moved Then none of them changes.
- [ ] **AC-1.9** Given a moved deck's address in the source collection When the deck page, its edit, format, removal, check, proxy, bulk-mode and move addresses are requested there Then each answers 404.
- [ ] **AC-1.10** Given another member of the household working in the household collection When they open the Decks page after the move Then they see the deck and can change it, move copies out of it and remove it as any household deck.

### Story 2: Take a household deck into my collection

**As a** member of a household
**I want** to move a household deck into my own collection
**So that** it is mine to keep and nobody else sees it

**Acceptance criteria:**

- [ ] **AC-2.1** Given a member (not only a manager) works in the household collection When they open a deck's page Then the menu item reads "Move to my collection…".
- [ ] **AC-2.2** Given that item is followed for "Goblins" Then the page has the heading "Move Goblins to your collection?", and its second sentence is "Only you can see it there."
- [ ] **AC-2.3** Given they press "Move deck" Then the deck is in their own collection with everything it held (as AC-1.5), no other member's collection gains or loses anything, and they are on the household collection's Decks page, which says "Moved Goblins to your collection."
- [ ] **AC-2.4** Given a deck moved to the household collection and back by the same member Then it holds what it held before both moves.
- [ ] **AC-2.5** Given a household of one that has a household collection with a deck in it (its other members left) When that member moves the deck to their own collection Then it moves.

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
- [ ] **AC-3.8** Given a member to whom households don't show, or who has left or been removed from the household since the page was drawn and now has no household collection When the confirmation page or a move into a household collection is requested by hand or from the stale page Then nothing moves (the response is C3's).
- [ ] **AC-3.9** Given a move whose direction names the source, or no direction, or any other value Then nothing moves (the response is C3's).
- [ ] **AC-3.10** Given the deck was removed, or moved by another member, after the confirmation page was drawn When "Move deck" is pressed Then the answer is 404 and nothing changes; a second press of the same button is likewise 404.
- [ ] **AC-3.11** Given a failure partway through the write When the move is attempted Then both collections are as before it: no location, deck row, lot, proxy or working state has changed.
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
- [ ] **AC-4.5** Given a bulk selection with lots of the deck ticked, or "Select all" under a filter for the deck or one of its zones When the deck moves and a bulk action is taken Then no moved lot is changed, moved or removed, and where nothing else is selected the page says the selected items are no longer in the collection.
- [ ] **AC-4.6** Given a bulk removal of copies that were in the deck's zones, not yet undone When the deck moves and Undo is pressed Then the copies come back in the source with no location and the message counts them, as after the deck's removal (spec 032 P5).
- [ ] **AC-4.7** Given a collection, number-entry, lot or scanner address or form that names the deck or one of its zones as a filter or a place When it is requested or sent in the source after the move Then it behaves as for a removed location: nothing is written into the moved deck.
- [ ] **AC-4.8** Given a request in the source that named a zone of the deck and runs at the same time as the move When both have finished Then no lot or proxy of one collection is in a location of the other: the request either finished first, and what it wrote moved with the deck, or it is refused as for a removed location.
- [ ] **AC-4.9** Given an import preview made in either collection before the move When it is applied after it Then nothing is applied and the collector is shown the new preview, as for any change since the preview (spec 028).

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
- Move the deck, its zones, its lots, its proxies and the source's references to them in one transaction; all or none (AC-3.11).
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

No schema change is required by this spec. After a move, for the deck's rows in the destination:

- the deck is a top-level location with a `decks` row, its zones are its child locations, and every lot and proxy of it is in one of those zones, all of the destination account;
- `lot_key` still ends in the id of the zone the lot is in (ADR 0025);
- the source account holds none of them.

Whether rows keep their ids or are made again is the plan's choice, bound by AC-1.5 (time added), AC-4.3 and AC-4.8. No address of the moved deck is promised in the destination.

### Interface Contracts

| Request | Answers |
|---|---|
| The confirmation page of a deck's move (assumed `GET /decks/:deck_id/move/new`) | 200, the page of AC-1.3 or AC-2.2; 404 as AC-3.7; C3 as AC-3.8 |
| The move (assumed `POST /decks/:deck_id/move`, carrying `kind` and `direction`) | 303 to Decks with the result line; 409 with the refusal page; drawn-for refusal; 404; C3 |

### Consumed from spec 139

Spec 139 has no draft on 2026-12-25, so each row is this spec's assumption. Before planning, each is checked against what was built and this table and the criteria that name it are updated.

| Id | What this spec takes from spec 139 | Assumed until then |
|---|---|---|
| C1 | How a move names its destination and finds it | `direction` is `shared` or `personal` (the destination's kind); own is `Current.user.account`, the household's `Current.user.household_collection` |
| C2 | The cross-account write: ADR 0038's lock order, where the two accounts are locked and read again, and the class that holds the rule | One immediate transaction, both accounts and the member's membership read again inside it |
| C3 | The answer to a direction that isn't the other collection, and to a destination the member doesn't have | 404, nothing written |
| C4 | How the standing checks allow "your collection" named as a destination from inside the household collection, in pages and result lines | A listed exception with its reason in each check |
| C5 | How source working state that points at departing lots is ended | A shared step this spec reuses if spec 139 has one, else this spec's own |
| C6 | The address and controller naming of a move, and the currency paragraph's one home | The assumed addresses above; one shared helper for the paragraph |

## Non-Functional Requirements

### Performance

- The number of statements a move runs does not grow with the deck's lots, copies or proxies, and the confirmation page's does not either.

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
| The member lost the household collection | Nothing moves (AC-3.8) |
| A failure partway | Both collections as before (AC-3.11) |

## Open Questions

None for the product. The rows of "Consumed from spec 139" are open until it merges.

## Out of Scope (Future Considerations)

- Offering the move from the Decks list or a removal page.
- Moving a place with its lots.
- Telling the other members that a deck came or went.

## Area docs changed

`docs/architecture/collection-and-lots.md` (the deck's move, beside spec 139's), `docs/architecture/tenancy-and-accounts.md` (a second write across two collections), the design system's `MoveBetweenCollections.md` (the deck confirmation's form, to match C1) and `CLAUDE.md`'s project status. Supersedes nothing.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-25 | Initial spec |
