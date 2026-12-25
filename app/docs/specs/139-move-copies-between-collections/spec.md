# Feature 139: Move Copies Between My Collection and the Household's

**Type:** architectural
**Status:** Draft
**Version:** 0.1.0
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Depends on:** [spec 123](../123-household-shared-collection/spec.md) and [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md) (the household collection, the working collection, the drawn-for rule), [spec 113](../113-households-design-system/spec.md) (the move action, its page and its words; its ruling Q3), [spec 127](../127-household-collection-wording/spec.md) (the words inside the household collection and the two standing checks), [spec 032](../032-lot-in-a-location/spec.md) (Move copies), [ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md)
**Branch:** `139-move-copies-between-collections`
**Issue:** [#385](https://github.com/plainprogrammer/wyrmshoard/issues/385), households lane

---

## Problem Statement

A family that shares cards has two places to keep them, a member's own collection and the household's, and no way to carry a card from one to the other but to remove it and type it in again, losing its price paid on the way. This feature moves some or all of one lot's copies from a member's own collection to the household's, or back, into a place the destination already has.

It is the first write that touches two accounts. A wrong one shows a private card to the family, or takes a card away from the person who owns it, so what may cross, who may cross it and what never crosses are stated once and reused by the specs that move many lots ([#386](https://github.com/plainprogrammer/wyrmshoard/issues/386)), a deck ([#387](https://github.com/plainprogrammer/wyrmshoard/issues/387)) and borrow ([#388](https://github.com/plainprogrammer/wyrmshoard/issues/388)).

> **Terms.** *Own collection*, *household collection*, *working collection*, *households show*: spec 123's. *Source*: the collection the copies leave. *Destination*: the other of the two. *Crossing*: a write to both.

## Goals

- A member moves 1 to all of a lot's copies to the other collection, choosing a place or a deck zone there, or none.
- The move is one write: all of it happens or none of it.
- No request can name a collection the member may not edit, and no record of the source is left pointing at a row of the destination.

## Non-Goals

- Moving many lots from bulk mode (#386), moving a deck (#387), borrowing (#388).
- A row action on the collection table or a deck page: neither offers Move copies today.
- Undo. The reverse move is one switch and one more move away, and Move copies has none.
- Converting a price paid between currencies (spec 113 Q3).
- A record of who moved a card, live refresh of another member's page, and moving proxies, wishes or places.
- A schema or export-format change.

## Users and Context

**Primary users:** the maintainer's family, on a phone or a laptop.
**Secondary users:** agents building specs 140 to 142.
**Usage context:** from a card's page, after filing cards: "this one is the house's", or "I'm taking this one".
**User mental model:** "give it to the household" and "take it back".

## Decisions

1. **The action** is spec 113's: on a lot's row menu on the card page, after "Move copies", "Move to household collection…" in the own collection and "Move to my collection…" in the household's. It shows only when households show. It is a page of its own beside Move copies, in the design system's [`MoveBetweenCollections`](../../design-system/components/MoveBetweenCollections.md) shape.
2. **The direction is the destination's kind**, `personal` or `shared`, sent beside the drawn-for `kind`. The source is always the working collection. A direction that is not the other kind is a 404. No request names an account.
3. **Who may cross:** a signed-in user, between their own account and the shared account of the household they are a member of when the write runs. The membership is read inside the write. Another member's collection is never a source or a destination.
4. **One write** ([ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md)): it takes the database's write lock first, then reads, in this order, the membership and the two accounts, the source lot, the destination place and the destination's lot of the same identity. Everything it judges, it judges on those reads.
5. **What crosses** is the copies: the printing, finish, condition, price paid as the number it is, and the count. **What never crosses** is a place (the destination's is picked from its own), and anything that belongs to the source: its bulk selection, its number-entry lines, scanner sitting entries and Got it record, which lose their pointer to the lot as they do when it is removed, its wishes and its proxies.
6. **A lot's id never crosses.** The destination gains its copies in the lot of that identity, or in a new row; the source's lot shrinks, or is removed when none are left.
7. **The cap** is the destination's: a lot there would not pass 9,999, or nothing moves. Identity is the lot's usual one, so copies merge with a destination lot of the same printing, finish, condition, price paid and place.
8. **A bulk removal's Undo stays**, as after Move copies: the copies moved were not removed, and the lots it holds restore into the collection they came from.

## User Stories

### Story 1: Give copies to the household

**As a** member **I want** to move copies of a card into the household collection **so that** everyone has it and it stays listed once.

- [ ] **AC-1.1** Given households show and a session in the own collection with a lot of a card When its row menu on the card page is opened Then it holds "Move to household collection…" after "Move copies"; and given households don't show Then no such item is there.
- [ ] **AC-1.2** Given that item When it is chosen Then the page is headed "Move copies of <name> (<set · number>) to the household collection", its line says the lot, its place, "×N" and "in your collection", "Copies" holds N (1 to N), "Place in the household collection" offers "No location" (chosen), then the household collection's places and deck zones and none of the member's own, the hint reads "Everyone in the household can see, change and remove them there.", and the buttons are "Move to household" and "Cancel".
- [ ] **AC-1.3** Given a lot of 3 copies When 2 are moved to the household's place "Shelf box" Then the own lot holds 1, the household collection has a lot of the same printing, finish, condition and price paid in "Shelf box" holding 2, and the card page of the own collection says "Moved 2 × <name> (<set · number>) to the household collection, Shelf box, and 1 is still in your collection." (for 2 or more left, "and 2 are still in your collection").
- [ ] **AC-1.4** Given the same lot When all 3 are moved to "No location" Then the own collection has no such lot, the household collection has 3 in no location, and the line is "Moved 3 × <name> (<set · number>) to the household collection."
- [ ] **AC-1.5** Given the household collection already holds a lot of that identity in the chosen place When copies are moved there Then one household lot holds the sum, and no second lot is made.
- [ ] **AC-1.6** Given a deck zone of the household's deck is chosen When the move is made Then the copies are in that zone, the line names it "Deck › Zone", and the deck's proxies are unchanged.

### Story 2: Take copies back

**As a** member **I want** to move a household card into my own collection **so that** it is mine again.

- [ ] **AC-2.1** Given households show and a session in the household collection When the row menu and then the page are opened Then they read "Move to my collection…", "… to your collection", "in the household collection", "Place in your collection", "Only you can see them there." and "Move to my collection", and the places are the member's own.
- [ ] **AC-2.2** Given a household lot of 3 When 2 are moved to the member's "Blue binder" Then the household lot holds 1, the member's collection gains 2 there, and the line reads "Moved 2 × <name> (<set · number>) to your collection, Blue binder, and 1 is still in the household collection."
- [ ] **AC-2.3** Given the household's only copy is taken by a household of one Then the result line is shown, the session stays in the household collection and households still show until they switch.

### Story 3: Refusals move nothing

**As a** member **I want** a refused move to leave both collections as they were **so that** no card is lost or shown by mistake.

- [ ] **AC-3.1** Given a lot of 3 When 0, 4 or "x" copies are sent Then the page answers 422 with "Choose from 1 to 3 copies." under Copies, and both collections are unchanged.
- [ ] **AC-3.2** Given the destination lot of that identity holds 9,998 When 2 copies are sent to it Then 422 with "One lot can hold at most 9,999 copies." under Copies, and both collections are unchanged.
- [ ] **AC-3.3** Given a place id of the source collection, of another account, of a deck's own row, a removed one or one that is not an id When a move names it Then 404 and nothing changes.
- [ ] **AC-3.4** Given another account's lot, another member's own lot, a lot of the other collection of the pair, or a lot removed meanwhile When its move page or move is requested Then 404 and nothing changes.
- [ ] **AC-3.5** Given a move page drawn in one collection When it is submitted after the session switched Then nothing changes, the member lands on the card's page and reads the drawn-for alert (spec 123 decision 7).
- [ ] **AC-3.6** Given households don't show (a person alone with nothing in a household collection) When the move page or a move is requested by hand, with either direction Then 404 and nothing changes.
- [ ] **AC-3.7** Given a direction that is missing, the source's own kind or a word that is neither When a move is sent Then 404 and nothing changes.
- [ ] **AC-3.8** Given the member leaves or is removed after the page was drawn and before the write reads the membership When the write runs Then it is refused, and neither the household collection nor the member's own changes.
- [ ] **AC-3.9** Given a failure after the destination has been written and before the source has When the write ends Then neither collection has changed.

### Story 4: Price paid crosses as it is

**As a** member whose collections use different currencies **I want** to be told what my price becomes **so that** I'm not surprised.

- [ ] **AC-4.1** Given the own collection in USD, the household's in GBP and a lot with a price paid of 4.00 When the move page is opened Then it says "Price paid stays 4.00 and is read in GBP there."; given equal currencies or no price paid Then it says nothing of the price.
- [ ] **AC-4.2** Given that lot When it is moved Then the destination lot's price paid is 400 minor units, and it merges only with a lot of the same price paid.

### Story 5: What stays behind

**As a** member **I want** the source's lists and Undos to say the copies changed **so that** nothing reaches into the other collection.

- [ ] **AC-5.1** Given a number-entry line and a scanner sitting entry that point at a lot When the whole lot is moved away Then each shows as changed in the collection and can't be undone, and neither refers to a row of the destination.
- [ ] **AC-5.2** Given a Got it's Undo that points at a lot When the lot's copies are moved so that fewer remain than were added Then the Undo answers that the copies have changed, and no row of the destination is touched.
- [ ] **AC-5.3** Given a wish for the card in either collection When copies are moved Then no wish changes.
- [ ] **AC-5.4** Given a pending bulk removal's Undo in the source When copies are moved and the Undo is used Then it restores what was removed, into the source.

## Functional Requirements

### FR-1: One way across

**Must:** every write that touches both collections goes through one object that opens the write, reads the membership and both accounts inside it and refuses anyone else.
**Must not:** take an account, household or user id from a request; read a source or destination row through anything but the two accounts that object hands over; read `Current` inside a model.

### FR-2: The design system and the words

**Must:** use spec 113's markup, words and `c-household`, with no new CSS. The pages and lines pass spec 127's two standing checks; each sentence that says "your" or "my" inside the household collection names the member's own collection seen from outside it, and is listed in the sweep with that reason.
**Must not:** offer the action where households don't show.

### FR-3: Core stays collectible-agnostic

**Must not:** name a collectible, a finish or a zone key in the crossing, the move or its page.

## What specs 140 to 142 build on

| Name | Contract |
|---|---|
| `Household::Crossing.write(user:, from:, to:) { \|source, destination\| … }` | Opens one transaction (SQLite takes the write lock at its start), or joins the caller's. Inside it, past the query cache, reads the user's own account and the shared account of the household they are now in. `from` is an account, `to` a kind (`"personal"` or `"shared"`). Raises `Household::Crossing::Refused`, having written nothing, unless `from` is the user's account of the other kind and both exist. Yields the two accounts read again, returns the block's value, and rolls everything back if the block raises. The block reads and writes only through the two accounts, and looks up every id from a request inside them. Takes its user and accounts explicitly |
| `Lot::CollectionMove` | One lot: the user, the source account, the lot's id, the destination's kind, a location id of the destination (blank for none) and the copies. Joins a caller's transaction, so a caller can keep several all or nothing |
| `CrossesCollections` (controller concern) | 404 unless households show; the destination kind and account (for the picker); 404 for a `direction` that isn't the destination's kind; a `Refused` is a 404 |
| The rule of what crosses | Decision 5's, and ADR 0038's: after a crossing, no record of the source refers to a row of the destination. A spec that moves a row in place rather than making a new one (a deck) clears every source pointer to it itself |

A change to one of these contracts is told to the coordinator, since three features build on it.

## Design and Contracts

### Data Model

No schema change. No new collector-owned data, so no export change.

### Interface Contracts

| Request | Answer |
|---|---|
| `GET /lots/:lot_id/collection_move/new` | 200, the move page; 404 as AC-3.4 and AC-3.6 |
| `POST /lots/:lot_id/collection_move` with `kind`, `direction`, `move[copies]`, `move[location_id]` | 303 to the card page with the result line; 422 with the field error; 404 as AC-3.3, AC-3.4, AC-3.6 to AC-3.8; a `kind` that is not the working collection's as spec 123 decision 7 |

- The switch on the move page, and a refused write, land on the card's page (spec 113 decision 4).
- A lot the app can no longer save (a finish or condition the catalog no longer lists) does not move, and the page says the lot's own message under Copies.

## Non-Functional Requirements

### Performance

The card page's menu item costs no query of its own. A move reads and writes a fixed number of rows, whatever either collection holds.

### Security

Decisions 2 and 3; another account's record is a 404, never a 403; forgery protection as for every write. No admin page reads more than the counts it reads today.

### Reliability

One database write; concurrent moves of one lot are serialized, and the second is judged on what the first left.

### Hosted door

No new data, per-account state or admin view. Cost per account: none.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| Copies out of range, or past 9,999 at the destination | 422, the field error; nothing moves |
| Another member moved or removed the lot meanwhile | 404, or the range error on what is left |
| The destination place was removed meanwhile | 404 |
| The member left or was removed meanwhile | The drawn-for alert, or 404; nothing moves |
| The same form sent twice (Back, then submit) | The second is judged on what is left and may move more copies, as Move copies does (accepted) |

## Open Questions

None.

## Out of Scope (Future Considerations)

- An Undo of a move, a move from the collection table, and a mark of who moved a card.

## Supersedes

- [Spec 123](../123-household-shared-collection/spec.md) decision 9, in part: its accepted limit that a request already running at a removal may still finish its write does not apply to a crossing, which reads the membership inside its write.
- [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md) and `.claude/rules/multi-tenancy.md`, in part: a request still works in one collection, and a crossing is the one write of two.

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the crossing, its order and who may cross), [collection and lots](../../architecture/collection-and-lots.md) (the move), the [design system](../../design-system/README.md)'s `MoveBetweenCollections` and `ItemPage`, `.claude/rules/multi-tenancy.md`.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-25 | First draft from #385, specs 113, 123, 127 and 032 |
