# Feature 127: One Voice Inside the Household Collection

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-25 (two review rounds, no third); the maintainer may veto the three rulings before merge (Gate A rulings)
**Version:** 1.2.1
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Depends on:** [spec 123](../123-household-shared-collection/spec.md), whose decision 14 and Story 8 this builds, [spec 113](../113-households-design-system/spec.md) decision 9 (the words, ruled) and [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md)
**Branch:** `127-household-collection-wording`
**Issue:** [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384), which this pull request closes
**Plan:** retired in `02c5163f71ce7d9afd18b6083b695952ebc4ba55`; read it with `git show 02c5163f71ce7d9afd18b6083b695952ebc4ba55^:./docs/specs/127-household-collection-wording/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`data-portability.md`](../../architecture/data-portability.md), [`scanner.md`](../../architecture/scanner.md), [`catalog-core.md`](../../architecture/catalog-core.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

Spec 123 gave a household its own collection, and most pages still speak as if it were the reader's: "Your copies", "Search your collection", "Removed 2 items from your collection." In the household collection that is wrong, and a person can't tell from a sentence which collection they just changed. Spec 123 owes the wording to this spec, and no release is cut until it ships.

## Goals

- Inside the household collection, no sentence calls what it holds "yours".
- Every confirmation and result line of a write there names the household collection, but for those decisions 4 and 5 leave as they are.
- The own collection reads exactly as before.
- The release hold is lifted.

## Non-Goals

- Any change to what a page or a write does, to data, to the export format or to the schema.
- New pages, controls or layout.
- Moving copies between collections (#385 to #387) and roles (#383).

## Users and Context

**Primary users:** members of a household working in its collection.
**Secondary users:** a person alone, for whom nothing changes.
**Usage context:** every page that reads or writes the working collection (spec 123 decision 5), while the session works in the household collection.
**User mental model:** "My collection" and "Household collection" (spec 113 decision 9); "you" is the person reading.

## Decisions

1. **The words are spec 123 decision 14's table,** which is their one home; this spec doesn't repeat it. In the household collection each sentence of its second column reads as its third. The rule behind it decides anything the table doesn't list: the collection is named where "your", "my" or "you" means what a collection holds or wants, and on every confirmation and result line of a write; "you" stays where it means the reader acting or choosing.
2. **Readings the table doesn't spell out,** from the sweep of the code:

   | Where | Now | In the household collection |
   |---|---|---|
   | The limit on places and decks | You can have at most 500 places and decks together. | The household collection can have at most 500 places and decks together. |
   | Got it's result, a placed copy | Added 1 × X (C21 · 263) to Shelf box, and you still want 2. | Added 1 × X (C21 · 263) to Shelf box in the household collection, and the household still wants 2. |
   | Got it's Undo | Undid 1 × X (C21 · 263), and you now want 3. | Undid 1 × X (C21 · 263) in the household collection, and the household now wants 3. |
   | Got it's Undo, changed | Those copies have changed in your collection, so this can't be undone. | Those copies have changed in the household collection, so this can't be undone. |
   | Add by number, no card for the wish list | X isn't a card, so it can't go on your wishlist. | X isn't a card, so it can't go on the household wishlist. |
   | A proxy swapped for a new copy | Added 1 × X (…) to Deck › Main, replacing 1 proxy. | Added 1 × X (…) to Deck › Main in the household collection, replacing 1 proxy. |
   | The sitting's end, on the scanner | Added 3 cards in this sitting. | Added 3 cards to the household collection in this sitting. |

3. **Where "in the household collection" goes.** A result line names the collection once, in the words of the write itself, before any second clause or sentence: "Saved in the household collection.", "Added “Binder” in the household collection.", "Moved 2 × Sol Ring (C21 · 263) to Shelf box in the household collection.", "Set the condition of 3 items to Near Mint in the household collection.", "… came back without a location." gaining nothing when the sentence before it named the collection. "the household collection" and "the household wishlist" name it, and a line that names it already gains nothing. In a line whose first clause is a write that names no collection, as Got it's Undo is, a later "the household wants" doesn't stand in for it. A line that is only such a clause reads as the table has it: "The household now wants 3." Two lines read better another way and are written so (Supersedes): "Imported into the household collection: 1 lot added, …" and "Prices in the household collection are now shown in EUR."
4. **What stays.** A sentence stays as it is, in either collection, when it speaks of:
   - a member's own working state, "Your list" (the number-entry list) and "Your preview" (spec 123 decision 9);
   - the reader acting or choosing: "You'd pay" (spec 113's example), and by this spec's own reading of the same rule "Price you'd pay" and "At or under your price"; "You can undo this", "You added this card", "Which printing did you get?", "Check it against your capture";
   - the reader as a person: a name, an email address, a password, an account, a connection, a browser, a session;
   - a refusal that names no collection, since nothing was written, "The collection or the file changed since you looked." among them;
   - a line that says nothing was written: "“X” is already Commander.";
   - the person's own collection, seen from outside both: the household's pages and the join and leave confirmations (spec 123 decisions 10, 15);
   - which collection, already: the drawn-for alerts and "You're now in your collection." (spec 123 decisions 7, 15).

   The labels Owned, In decks, Free to use, "N owned" and "Not owned" stay. The exact sentences the standing check allows are listed in the check, each with its reason, which is their one home.
5. **Two running lines of the scanner stay** (Gate A ruling 1; Supersedes): the line under the camera for a card just added ("Added Sol Ring C21 · 263, foil") and "Cards you scan now: …". Decision 14 names a write because the collection bar scrolls away; the scanner has no bar and its top bar, which names the household (spec 123 decision 6), is fixed and never scrolls away. The sentences of decision 14's Scanner row, and the sitting's end, do change.
6. **Which collection a sentence speaks of.** It is the one the request works in, which for a write is the one written (spec 123 decision 7). A result line keeps the words of the collection it was written in, the sitting's end among them, though that one is put together on the next request; the link beside it opens the working collection and is worded by it. A model's sentence is chosen by its record's account, or by an account it is given; a model never asks the request. With no account, as for a visitor, the own reading.
7. **Only pages and writes of a collection change.** A controller that acts on no collection (spec 123 decision 7: admin, household, sessions, password reset and the rest) says what it says today, whichever collection the session works in: "Saved." of the admin's user form stays.

## Supersedes

- Spec 113 decision 9, in part: its "Every confirmation and result line of a write in the household collection … names the collection", for the scanner's two running lines (decision 5).
- Spec 123 decision 14, in part: its last row's "the same sentence with 'in the household collection'" for "Imported: …" and "Prices are now shown in X." (decision 3), and "every confirmation and result line of a write there" for the scanner's two running lines (decision 5). Nothing else of either changes.

## User Stories

### Story 1: Pages name the household collection

**As a** member **I want** every page of the household collection to say whose cards it shows **so that** I never take them for mine.

**Acceptance criteria** (each "the row" is a row of decision 14's table):

- [ ] **AC-1.1** Given a session in the household collection When the collection page is opened empty, filtered to no match by each of its five "no match" sentences, and in bulk mode Then the "Empty collection" and "bulk: search field" rows read as their third column, the search field's placeholder and accessible name among them.
- [ ] **AC-1.2** Given the same When a card's page is opened with and without copies, decks and a wish Then the "Card page" and "Card page, decks and wish" rows read as their third column.
- [ ] **AC-1.3** Given the same When the wishlist is opened empty and with a wish, and the add, edit and remove pages of a wish Then the "Wishlist page, row" and "Wish pages" rows read as their third column, their titles among them.
- [ ] **AC-1.4** Given the same and no location, deck or free copy When a lot's Move copies page, Add to deck, and the removal confirmations of a lot, a selection, a deck, a location and a proxy are opened, and a bulk move is asked for (which answers with an alert) Then the "Lot move and removal", "Add to deck" and "Deck, location and lot removals" rows read as their third column.
- [ ] **AC-1.5** Given the same and a deck with a proxy When its page, its row menu, the Use my copy page with and without a free copy, and the proxy's forms are opened Then the "Proxies" row reads as its third column, and so does the "My copies (…)" choice of "Adding and filing".
- [ ] **AC-1.6** Given the same When Add by number shows lines for each destination, changed and unchanged, and the scanner shows a changed entry and the sitting's end Then the "Number entry", "Scanner" and "End of a sitting" rows read as their third column, the Undo buttons' accessible names among them.
- [ ] **AC-1.7** Given the same When the import page, a preview of each kind (a file that changes lots, one older than each part, a refused one, one with nothing to change, and a person's own file), a failed apply and the currency page are opened Then the "Import and preview" and "Prices and preview" rows read as their third column.

### Story 2: Results and refusals name it

**As a** member **I want** what I just did to say where it happened **so that** I notice a change to the household's cards.

- [ ] **AC-2.1** Given a session in the household collection When each write that says a result succeeds (adding, saving, moving and removing copies, the card search's quick add, a bulk move, condition change, removal and its Undo, locations, decks and their format, proxies, Add to deck, wishes, Got it and its Undo, number entry and its Undo, the scanner's Undo and sitting's end, an applied import, the currency) Then its line names the household collection as decisions 1 to 3 say.
- [ ] **AC-2.2** Given the same When each refusal or field error of decision 14's table and decision 2 is raised Then it reads as the household column.
- [ ] **AC-2.3** Given the check's table, keyed by write route (`controller#action`), of the writes it performs in the household collection and the line each answers with When the suite runs Then each line names the collection, and a write route of a controller that acts on a collection that is in neither the table nor the list of routes with a reason (it says no result, or only a scanner running line) fails it.

### Story 3: Your own collection reads as before

- [ ] **AC-3.1** Given a person alone, and a member whose session works in their own collection while households show When the pages and writes of Stories 1 and 2 are used Then every sentence is what it was before this spec, a household's file previewed there among them.
- [ ] **AC-3.2** Given an open catalog and no sign-in When the card search, a card page and its printings are opened Then they render as before.
- [ ] **AC-3.3** Given an admin working in the household collection When they add and save a user Then the lines are "Added Ada." and "Saved.", as before.

### Story 4: Nothing slips through

- [ ] **AC-4.1** Given every signed-in page of spec 123 decision 5, over data of every kind, in the household collection of a household of two and of a household of one that has one When rendered Then none of the app's own words in text, accessible names, placeholders or titles says "you", "your", "yours" or "my" beyond the listed sentences (decision 4) and the switch's "My collection" (the check's own data uses none of the four). A new page or sentence on such a page that does fails this.
- [ ] **AC-4.2** Given the household collection at a 360px viewport When the collection page in bulk mode, a card page, the wishlist with a wish, a deck page with a proxy, an Add by number line for the wish list and the scanner after an Undo are opened Then none scrolls sideways and no changed control or line is clipped.

### Story 5: A release can be cut

- [ ] **AC-5.1** Given `docs/releasing.md` When read Then it holds no release hold for this work.
- [ ] **AC-5.2** Given the documents of "Documents this changes" When read Then each says what is built.

## Documents this changes

- `docs/architecture/tenancy-and-accounts.md` (the accepted limit that the household collection's sentences say "your" goes; where the words are), `collection-and-lots.md`, `data-portability.md` and `scanner.md` where they quote a changed sentence or name a changed constant.
- `docs/design-system/README.md` (the words' home: decision 3's two lines and decision 5's exception) and the component pages that quote a changed sentence.
- `docs/releasing.md` and `docs/specs/README.md` (rows 113, 123 and 127, the supersessions in both directions).

## Functional Requirements

### FR-1: Words by collection

**Must:**
- choose each changed sentence by decision 6, on pages, in result lines, in field errors and in messages a model builds;
- keep one definition of a sentence's two readings, where the sentence is used in more than one place.

**Must not:**
- change any sentence shown in an own collection, to a visitor, or by a controller that acts on no collection;
- choose by anything a request names (a parameter, a cookie); what the server itself kept in the flash at a write is not the request naming it;
- put the household's name into these sentences.

### FR-2: The sweep stays

**Must:** leave two checks in the suite: one that renders the pages of AC-4.1 in the household collection and fails on a "you" or "my" sentence that isn't listed, and the table of AC-2.3.

**Accepted limit:** neither check finds a new refusal, field error or scanner stream that says "your", nor a second sentence a listed route gains; AC-2.2 pins today's, and review catches the next.

## Design and Contracts

### Data Model

No change.

### Interface Contracts

No new or changed route, parameter or status. Only the words of pages and of flash messages change.

## Non-Functional Requirements

### Performance

No added query on a page of an own collection (spec 123's budget for the working collection stands).

### Security

No change to who can read or write anything.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A result line is written in the household collection and the session is switched before the next page | It reads as written, naming the collection that was written |
| A member is removed while a household page is open, and writes | The drawn-for rule answers (spec 123 decision 7); nothing here changes it |
| The session changes collection between a sitting's end and the scanner page that says it | The summary names the collection the sitting was in; its link is worded by the working collection, which it opens |

## Open Questions

None.

## Gate A rulings

By the coordinator under the maintainer's delegation, 2026-12-25; the maintainer may veto each before the merge.

1. The scanner keeps its two running lines (decision 5), superseding spec 113 decision 9 and spec 123 decision 14 in part.
2. "Imported into the household collection: …" and "Prices in the household collection are now shown in X." (decision 3).
3. "Price you'd pay" and "At or under your price" stay (decision 4).

## Out of Scope (Future Considerations)

- The words of a move between collections (spec 113 decision 8, #385 to #387).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-25 | Draft for review |
| 1.1.0 | 2026-12-25 | Review round 1 (Fable; 2 blocking, 7 major, 6 minor, 5 questions) fixed: one placement rule, the limit is 500, the sitting's end fixed at its write, models choose by account, only collection controllers change, the stays list and two standing checks, a Supersedes section and the documents |
| 1.2.0 | 2026-12-25 | Review round 2 (Fable; 0 blocking, 2 major, 6 minor) fixed, not re-reviewed: a line that is only "The household now wants N.", the already-chosen format stays, the refusal about a changed file, what the two checks judge and miss, spec 113 superseded in part, the flash |
| 1.2.1 | 2026-12-25 | Gate A: approved, with the three rulings recorded. No behaviour changes |
