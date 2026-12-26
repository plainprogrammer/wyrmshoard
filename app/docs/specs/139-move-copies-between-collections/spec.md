# Feature 139: Move Copies Between My Collection and the Household's

**Type:** architectural
**Status:** Approved (the coordinator, under the maintainer's delegation, 2026-12-25)
**Version:** 0.3.5
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Depends on:** [spec 123](../123-household-shared-collection/spec.md) and [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md) (the household collection, the working collection, the drawn-for rule), [spec 113](../113-households-design-system/spec.md) (the move action, its page and its words; its ruling Q3), [spec 127](../127-household-collection-wording/spec.md) (the words inside the household collection and the two standing checks), [spec 032](../032-lot-in-a-location/spec.md) (Move copies), [ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md)
**Branch:** `139-move-copies-between-collections`
**Issue:** [#385](https://github.com/plainprogrammer/wyrmshoard/issues/385), households lane
**Plan:** retired in `9126594295af94b54466723007d87881f5ddf0ab`; read it with `git show 9126594295af94b54466723007d87881f5ddf0ab^:./docs/specs/139-move-copies-between-collections/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`collection-and-lots.md`](../../architecture/collection-and-lots.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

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
2. **The direction is the destination's kind**, `personal` or `shared`, sent with every crossing write beside the drawn-for `kind`. For a move the source is the working collection, so a direction that is not the other kind is a 404. The page's GET takes no direction. No request names an account.
3. **Who may cross:** the member whose two collections these are, between their own account and the shared account of the household they are a member of when the write runs. Every request passes the signed-in user. Another member's collection is never a source or a destination.
4. **The page pins the household.** The move form carries `household_stamp`, which stands for the household collection the page was drawn for. It is an opaque keyed digest of that collection's id (under a purpose of its own, from `secret_key_base`, never credentials, with no expiry), so the page names no account. It is only compared, inside the write, with the digest of the household collection the member has then; it is never used to find anything. A page drawn in one household and sent after the member moved to another moves nothing and says "Nothing was changed. Reload the page and try again." Without it a private card could land in a household the page never named, since "No location" names no record there.
5. **One write** ([ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md)): it takes the database's write lock first, then reads the membership and the two accounts, the source lot, the destination place and the destination's lot of the same identity. Everything it judges, it reads itself, past the request's query cache.
6. **What crosses** is the copies: the printing, finish, condition, price paid as the number it is, and the count. **What never crosses**, in this or any crossing, is anything that belongs to the source: its bulk selection, its number-entry lines, scanner sitting entries and Got it record (which lose their pointer to the lot as when it is removed), and its wishes. **What this move leaves behind** besides: places (the destination's is picked from its own) and proxies (the source's deck keeps them).
7. **A moved lot's id never crosses.** The destination gains the copies in its lot of that identity, or in a new row; the source's lot shrinks, or is removed when none are left. A new row is added at the time of the move; a merged row keeps the time it was added; a source lot that keeps copies keeps its own. Every lot a crossing writes, in either collection, has its changed time set to the move's.
8. **The cap** is the destination's: a lot there would not pass 9,999, or nothing moves. Identity is the lot's usual one, so copies merge with a destination lot of the same printing, finish, condition, price paid and place.
9. **A bulk removal's Undo stays**, as after Move copies: the copies moved were not removed, and the lots it holds restore into the collection they came from.
10. **No write puts moved copies back** (from spec 141's review). A write that acts on a lot read before it began reads it again inside its own transaction, through the account, and a lot that is gone is a 404. The edit of a copy also states a quantity its page showed, so it is refused when the lot's quantity is no longer the one shown: "This lot changed. Check the quantity and try again.", with the current quantity in the field. The same race exists today against Move copies; both are closed. A send with no shown quantity (a hand-made request, or a page drawn before the upgrade) is not checked (accepted: an edit may set any quantity anyway; confirmed by the coordinator at Gate B, 2026-12-25). A bulk removal's Undo reads its record again inside its write, so two requests restore once. The edit also states the place its page showed, so it is refused when the lot is no longer in it, as after a move of every copy that keeps the row (Move copies or Move to…): "This lot was moved. Check its location and try again.", with the current place in the field; a send with no shown place is not checked, as for the quantity.

## User Stories

### Story 1: Give copies to the household

**As a** member **I want** to move copies of a card into the household collection **so that** everyone has it and it stays listed once.

- [ ] **AC-1.1** Given households show and a session in the own collection with a lot of a card When its row menu on the card page is opened Then it holds "Move to household collection…" after "Move copies"; and given households don't show Then no such item is there.
- [ ] **AC-1.2** Given that item When it is chosen Then the page is headed "Move copies of <name> (<set · number>) to the household collection", its line says the lot, its place, "×N" and "in your collection", "Copies" holds N (1 to N), "Place in the household collection" offers "No location" (chosen), then the household collection's places and deck zones and none of the member's own, the hint reads "Everyone in the household can see, change and remove them there.", and the buttons are "Move to household" and "Cancel".
- [ ] **AC-1.3** Given a lot of 3 copies When 2 are moved to the household's place "Shelf box" Then the own lot holds 1, the household collection has a lot of the same printing, finish, condition and price paid in "Shelf box" holding 2, and the card page of the own collection says "Moved 2 × <name> (<set · number>) to the household collection, Shelf box, and 1 is still in your collection." (for 2 or more left, "and 2 are still in your collection").
- [ ] **AC-1.4** Given the same lot When all 3 are moved to "No location" Then the own collection has no such lot, the household collection has 3 in no location, and the line is "Moved 3 × <name> (<set · number>) to the household collection."
- [ ] **AC-1.5** Given the household collection already holds a lot of that identity in the chosen place When copies are moved there Then one household lot holds the sum, and no second lot is made.
- [ ] **AC-1.6** Given a deck zone of the household's deck is chosen When the move is made Then the copies are in that zone, the line names it "Deck › Zone", and the deck's proxies are unchanged.
- [ ] **AC-1.7** Given a destination with no place and no deck When the move page is opened Then the picker holds only "No location" and the form and its button are drawn.
- [ ] **AC-1.8** Given a source lot in a deck zone When it is moved Then it moves as any lot, and the source deck's proxies are unchanged and none is made.
- [ ] **AC-1.9** Given the move page When the collection switch is pressed Then the member lands on that card's page in the other collection (spec 113 decision 4).

### Story 2: Take copies back

**As a** member **I want** to move a household card into my own collection **so that** it is mine again.

- [ ] **AC-2.1** Given households show and a session in the household collection When the row menu and then the page are opened Then they read "Move to my collection…", "… to your collection", "in the household collection", "Place in your collection", "Only you can see them there." and "Move to my collection", and the places are the member's own.
- [ ] **AC-2.2** Given a household lot of 3 When 2 are moved to the member's "Blue binder" Then the household lot holds 1, the member's collection gains 2 there, and the line reads "Moved 2 × <name> (<set · number>) to your collection, Blue binder, and 1 is still in the household collection."
- [ ] **AC-2.3** Given the household's only copy is taken by a household of one Then the result line is shown, the session stays in the household collection and households still show until they switch.
- [ ] **AC-2.4** Given all of a household lot's 3 copies are moved Then the line reads "Moved 3 × <name> (<set · number>) to your collection." (with a place, "to your collection, Blue binder.").

### Story 3: Refusals move nothing

**As a** member **I want** a refused move to leave both collections as they were **so that** no card is lost or shown by mistake.

- [ ] **AC-3.1** Given a lot of 3 When the copies sent are 0, 4, blank, absent, -1, 2.5 or "x" Then the page answers 422 with "Choose from 1 to 3 copies." under Copies, and both collections are unchanged.
- [ ] **AC-3.2** Given the destination lot of that identity holds 9,998 When 2 copies are sent to it Then 422 with "One lot can hold at most 9,999 copies." under Copies, and both collections are unchanged.
- [ ] **AC-3.3** Given a place id of the source collection, of another account, of a deck's own row, a removed one or one that is not an id When a move names it Then 404 and nothing changes.
- [ ] **AC-3.4** Given another account's lot, another member's own lot, a lot of the other collection of the pair, or a lot removed meanwhile When its move page or move is requested Then 404 and nothing changes.
- [ ] **AC-3.5** Given a move page drawn in one collection When it is submitted after the session switched Then nothing changes, the member lands on the card's page and reads the drawn-for alert (spec 123 decision 7).
- [ ] **AC-3.6** Given households don't show (a person alone with nothing in a household collection) When the move page is requested, or a move is sent with no `kind` or their own, by hand Then 404 and nothing changes; with `kind=shared` the drawn-for rule answers first (spec 123 decision 7) and nothing changes.
- [ ] **AC-3.7** Given a direction that is missing, the source's own kind or a word that is neither When a move is sent Then 404 and nothing changes.
- [ ] **AC-3.8** Given a move page drawn in the own collection while the member was in one household When the member has left it and joined another, and the form is sent Then no collection changes, and the card's page says "Nothing was changed. Reload the page and try again." A form with no stamp, or an altered one, is answered the same way, whatever page the browser says it came from.
- [ ] **AC-3.8a** Given a move page drawn in one household's collection When the member has left it and joined another, and the form is sent Then no collection changes: in their own collection, where a join leaves them, the drawn-for alert answers (spec 123 decision 7); switched into the new household's collection, the reload alert is shown on the collection page, since the lot is not there.
- [ ] **AC-3.9** Given `Household::Crossing.write` When it is called for a user with no household collection, or with the stamp of another household's collection Then it raises `Refused` and writes nothing; and given a block that writes the destination and then raises Then neither account has changed.
- [ ] **AC-3.10** Given a source lot whose finish or condition the catalog no longer offers When it is moved Then 422 with the lot's own message under Copies ("Finish isn't available for this printing", "Condition isn't a known condition"), and nothing changes.

### Story 4: Price paid crosses as it is

**As a** member whose collections use different currencies **I want** to be told what my price becomes **so that** I'm not surprised.

- [ ] **AC-4.1** Given the own collection in USD, the household's in GBP and a lot with a price paid of 4.00 When the move page is opened Then it says "Price paid stays 4.00 and is read in GBP there." (the number as the lot shows it, with no thousands separator: "1234.50"); given equal currencies or no price paid Then it says nothing of the price.
- [ ] **AC-4.2** Given that lot When it is moved Then the destination lot's price paid is 400 minor units, and it merges only with a lot of the same price paid.

### Story 5: What stays behind

**As a** member **I want** the source's lists and Undos to say the copies changed **so that** nothing reaches into the other collection.

- [ ] **AC-5.1** Given a number-entry line and a scanner sitting entry that point at a lot When the whole lot is moved away Then each shows as changed in the collection and can't be undone, and neither refers to a row of the destination.
- [ ] **AC-5.2** Given a Got it's Undo that points at a lot When the lot's copies are moved so that fewer remain than were added Then the Undo answers that the copies have changed, and no row of the destination is touched.
- [ ] **AC-5.3** Given a wish for the card in either collection When copies are moved Then no wish changes.
- [ ] **AC-5.4** Given a pending bulk removal's Undo in the source When copies are moved and the Undo is used Then it restores what was removed, into the source.
- [ ] **AC-5.5** Given lots added and changed days ago When some copies move into a new destination lot Then that lot's added time is now and the source lot keeps its own; when they merge into a destination lot Then it keeps its added time; and every lot the move writes has a changed time of now.

### Story 6: An older page puts nothing back

**As a** member **I want** an edit or a removal that began before a move to see it **so that** no copy ends up in two places.

- [ ] **AC-6.1** Given an edit page of a lot of 3 When 2 of its copies are moved (to the household collection, or with Move copies) and the page is then saved, its quantity unchanged, with a change that would merge it into a twin lot Then 422 with "This lot changed. Check the quantity and try again.", the field shows 1, and no lot's quantity changes.
- [ ] **AC-6.2** Given an edit or a removal that read a lot before all its copies moved away When it writes Then 404, nothing changes, and no line says it was saved or removed.
- [ ] **AC-6.3** Given a removal page of a lot of 3 When 2 copies are moved and the removal is then sent Then the copy left is removed and the line says 1.
- [ ] **AC-6.4** Given two requests that both read one bulk removal before either restored it When both Undo Then the lots are restored once and the second is told it can no longer be undone.
- [ ] **AC-6.5** Given an edit page of a lot of 3 in a location When all 3 are moved to another location and the page is then saved with another price Then 422 with "This lot was moved. Check its location and try again.", the field shows the new location, and the lot stays there.

## Functional Requirements

### FR-1: One way across

**Must:** every write that touches both collections goes through one object that opens the write, reads the membership and both accounts inside it and refuses anyone else.
**Must not:** take an account, household or user id from a request; write a source or destination row, or judge a write by one, through anything but the two accounts that object hands over; read `Current` inside a model. A page reads the other collection's places, decks and currency to draw itself, outside any crossing.

### FR-2: The design system and the words

**Must:** use spec 113's markup, words and `c-household`, with no new CSS. The pages and lines pass spec 127's two standing checks and spec 123's crawl of drawn-for forms (`drawn_for_forms_spec.rb`). Each sentence that says "your" or "my" inside the household collection names the member's own collection, the destination, and is listed in the sweep with that reason. The table of result lines holds a partial move, which names the household collection; the whole-lot line of AC-2.4 is pinned beside it, since a crossing's line names the collection the copies went to.
**Must not:** offer the action where households don't show.

### FR-3: Core stays collectible-agnostic

**Must not:** name a collectible, a finish or a zone key in the crossing, the move or its page.

## What specs 140 to 142 build on

| Name | Contract |
|---|---|
| `Household::Crossing.stamp(household_collection)` | The opaque digest a crossing page's form carries as `household_stamp` (decision 4). The same collection always gives the same text, so a spec builds one with it |
| `Household::Crossing.write(user:, to:, stamp:) { \|source, destination\| … }` | Opens one transaction, or joins the caller's, and runs the whole block with the query cache off. Its first statement is a write that touches no row, so it holds SQLite's write lock from there even inside a transaction that had not taken it (one made stale by another's commit fails instead of going on). Inside, it reads the user's own account and the shared account of the household they are now in. Raises `Household::Crossing::Refused`, having written nothing, unless both exist, `to` is `"personal"` or `"shared"` and `stamp` is that shared account's. Yields the source (the other of `to`) and the destination, returns the block's value, and rolls back if the block raises. The block reads every row it judges itself, by id, through the two accounts, and never takes a record read before the call. A caller that has its own transaction lets an error leave the outermost one: it never rescues inside it and never raises `ActiveRecord::Rollback`, since no savepoint is taken |
| `Lot::Crossing.new(user:, to:, stamp:, lot_id:, location_id:, copies:).call!` | Moves one lot's copies. `location_id` is the destination's place or zone, nil for none; `copies` nil means all the lot holds when read inside the write, and is for callers in code: a controller passes its field as text, so an absent one is blank. Returns itself, with the count moved, the copies left, the destination lot and its place. Raises `ActiveRecord::RecordInvalid` (itself, with the message under `copies`), `ActiveRecord::RecordNotFound` (a lot or place not of that collection) or `Refused`; writes nothing on any of them. Joins a caller's transaction under the rule above |
| `CrossesCollections` (controller concern, for a move out of the working collection) | 404 unless households show; the other kind and collection, for the page's picker, currency and stamp; 404 for a `direction` that isn't the other kind; a `Refused` lands by the request's own address (`collection_landing(request.fullpath, account: Current.account)`: the card's page when the card is found through the working collection, else the collection), with the reload alert, in a method a controller may override. The write reads no record before `Household::Crossing`, so `Refused` comes before any 404 of a record |
| `CollectionPagesHelpers` (spec support) | `crossing_pages(records)` and `crossing_write_routes` (the routes of controllers that include `CrossesCollections`). `pages(records)` adds the crossing pages only when households show for the member of `records[:account]`, asked on each call, since they are 404 otherwise; `write_routes` still lists crossing routes, and `drawn_for_forms_spec.rb`'s crawl subtracts `crossing_write_routes` when households don't show; the wording spec's route guard adds `crossing_pages(records)` always. The drawn-for crawl also expects `household_stamp` on every form that posts to a crossing route. A later crossing adds its page to `crossing_pages`, its write to the table of result lines and its sentences to the sweep's list |
| The rule of what crosses | Decisions 6 and 7 and ADR 0038's: after a crossing, no record of the source refers to a row of the destination |

**The lot writes that a move races are closed here** (decision 10), and specs 140 to 142 rely on it: `Lot#revise!(attributes, shown_quantity:, shown_location:)` reads the lot again inside its write and refuses a stale quantity or place, the removal of a lot reads it again inside its write, and `BulkRemoval#undo!` reads its record again. A new write of a lot read before its transaction does the same.

A feature that moves many rows writes its own mover inside `Household::Crossing.write` and need not loop `Lot::Crossing`: the membership check, the stamp and the write lock stay in that one place. A feature that moves a row in place rather than making a new one (a deck's locations) removes every source pointer to it itself. Borrowing (#388) keeps a lasting tie between the two collections, which this spec does not rule: it amends ADR 0038.

A change to one of these contracts is told to the coordinator, since three features build on it.

## Design and Contracts

### Data Model

No schema change. No new collector-owned data, so no export change.

### Interface Contracts

| Request | Answer |
|---|---|
| `GET /lots/:lot_id/crossing/new` | 200, the move page, titled "Move copies · Wyrm's Hoard"; 404 as AC-3.4 and AC-3.6 |
| `POST /lots/:lot_id/crossing` with `kind`, `direction`, `household_stamp`, `move[copies]`, `move[location_id]` | 303 to the card page (with `from` as the other lot pages carry it) and the result line; 422 with the field error; 404 as AC-3.3, AC-3.4, AC-3.6 and AC-3.7; a stale stamp as AC-3.8; a `kind` that is not the working collection's as spec 123 decision 7 |

- The order of the answers: sign-in, the drawn-for rule, households show (404), the direction (404), then the write (the stamp, the lot, the place).
- A crossing's refused or switched request lands on the card's page (spec 113 decision 4): `CollectionLanding` learns the new route.

## Non-Functional Requirements

### Performance

The card page's menu item costs no query of its own. A move runs a fixed number of statements, whatever either collection holds.

### Security

Decisions 2 to 4; another account's record is a 404, never a 403; forgery protection as for every write. No admin page reads more than the counts it reads today.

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
| The member left or was removed meanwhile | The drawn-for alert, the reload alert, or 404 (AC-3.6, AC-3.8, AC-3.8a); nothing moves |
| The destination's currency was changed after the page was drawn | The move goes through; the price is read in the currency the collection has then (accepted: the hint said what was true when drawn) |
| The same form sent twice (Back, then submit) | The second is judged on what is left and may move more copies, as Move copies does (accepted) |

## Open Questions

None.

## Out of Scope (Future Considerations)

- An Undo of a move, a move from the collection table, and a mark of who moved a card.

## Supersedes

- [Spec 123](../123-household-shared-collection/spec.md) AC-8.2, in part, and [spec 127](../127-household-collection-wording/spec.md) AC-4.1 and decision 4, in part: the move page, the row menu item and the result lines say "your collection" and "my collection" inside the household collection, naming the member's own collection as the destination.
- [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md) and `.claude/rules/multi-tenancy.md`, in part: a request still works in one collection, and a crossing is the one write of two.

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the crossing and who may cross; the page's read of the other collection among the reads outside `Current.account`; "What a departure does" says a running request may finish its write, and a crossing can't), [collection and lots](../../architecture/collection-and-lots.md) (the move; the edit's and the removal's re-reads), the [design system](../../design-system/README.md)'s `MoveBetweenCollections` and `ItemPage`, `.claude/rules/multi-tenancy.md`.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-25 | First draft from #385, specs 113, 123, 127 and 032 |
| 0.2.0 | 2026-12-25 | Review round 1 and spec 140's notes: the household stamp; the block's reads past the query cache; `Lot::CollectionMove` renamed `Lot::Crossing` with its full contract; what never crosses split from what this move leaves behind; added times; criteria AC-1.7 to 1.9, 2.4, 3.8 to 3.10, 5.5; supersessions corrected |
| 0.3.0 | 2026-12-25 | Review round 2 and spec 140's notes: the outcomes of a change of household by direction (AC-3.8, 3.8a); the order of the answers and AC-3.6 for `kind=shared`; the stamp's definition; an absent copies field; changed times; how the standing crawls learn crossing pages |
| 0.3.1 | 2026-12-25 | Approved. The coordinator's note at approval: the crossing takes the write lock itself, so a joined transaction can't be without it |
| 0.3.2 | 2026-12-25 | From spec 141's review and the coordinator's audit request: decision 10 and Story 6, the writes a move races. No new review round, by the coordinator's instruction |
| 0.3.3 | 2026-12-25 | From the plan review: a send with no shown quantity is accepted unchecked |
| 0.3.4 | 2026-12-25 | Gate B: both calls of decision 10 confirmed; the reason an unchecked send is accepted restated |
| 0.3.5 | 2026-12-25 | From the final review: the edit also refuses a shown place that is no longer the lot's |
