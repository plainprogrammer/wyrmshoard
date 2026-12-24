# Feature 117: Got It, a Wish into Owned Copies

**Type:** architectural
**Status:** Approved
**Approval:** Gate A approved by the coordinator under the maintainer's delegation, 2026-12-24, with Open Questions 1 and 2 ruled as recommended; question 2's answer is open to the maintainer's veto before the merge.
**Version:** 1.1.1
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `117-got-it-wish-to-copies`
**Plan:** retired in `a19e5cc6b5995cef204fdda5debb418b6fab304c`; read it with `git show a19e5cc6b5995cef204fdda5debb418b6fab304c^:./docs/specs/117-got-it-wish-to-copies/plan.md`
**Issue:** [#492](https://github.com/plainprogrammer/wyrmshoard/issues/492), build issue 5 of [spec 094](../094-wish-list/spec.md), for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Builds on:** spec 094 (decisions 2 and 10; Story 3), [spec 110](../110-keep-a-wish-list/spec.md) (the wish list as built) and [spec 105](../105-wish-list-design-system/spec.md), whose design is the design system's [`GotIt`](../../design-system/components/GotIt.md), with `WishRow`, `WishlistPage` and `StatusAction`
**ADR:** none. The Undo record follows a bulk removal's (spec 006); no choice here has an alternative with a cost beyond this feature.
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`catalog-core.md`](../../architecture/catalog-core.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`data-portability.md`](../../architecture/data-portability.md), [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector who gets a card on their wish list has to add the copy, then find the wish and lower it by hand. When they forget the second step, the list asks them to buy what they already own. Spec 094 ruled one action that does both, and spec 105 drew it.

> **Terms.** As spec 110's: *wish*, *any printing*, *printing wish* (a wish that names a printing), *card*, *printing*, *card name* (localized for a non-English printing wish). *Got it*: the action that turns a wish into owned copies. *The Got it record*: what is kept so that one Got it can be undone.

## Goals

- A collector turns a wish, or part of it, into copies in their collection in one step, saying where the copies are kept, their condition and the price paid.
- The copies are added and the wish lowered together or not at all; a wish that reaches zero is gone.
- One Undo, offered right after, puts both back.
- A wish for any printing asks which printing the collector got.

## Non-Goals

- A wish that shrinks from Add a copy, number entry, the scanner, a move or an import (2.0, spec 094 decision 2). Those routes are not touched.
- Got it from anywhere but a wish's row, and Got it for several wishes at once.
- Prices on the list (#491), the export of wishes (#490), Add by number to the list (#494), tracked history (#493).
- The overlapping-save gap in a lot's edit (#548).

## Users and Context

**Primary users:** a collector who has just bought or been given cards on their list, often on a phone, several wishes in a row.
**Secondary users:** the agents who build #490 and #491 beside this.
**User mental model:** "I got it" means it moves from the list to the collection; getting two of four leaves two on the list.

## Decisions

Spec 094 decisions 2 and 10 and the `GotIt` pattern are followed as drawn. These are the calls they leave.

1. **The pages.** "Got it" is the first item of a wish row's menu. A printing wish opens the form at once; a wish for any printing opens the chooser first. Both, and the refusals, are `GotIt`'s pages. Every page keeps the Wishlist's filter, sort and page, and "Cancel" and the back arrow return there.
2. **The chooser** lists the card's searchable printings (not retired, and a card, not a token) that come in the wish's finish when it names one, newest first, 12 to a page as the card's printings page, with a Set select of the sets those printings are in. A set that isn't one of them reads as "All sets".
3. **A printing wish settles the printing**, retired or not: the collector got that card, and owned copies of a retired printing are kept. In three places a non-English printing is written "SET · number · LANG", as `AddProxy` writes it, so two languages of one number can be told apart: the chooser's row, "Choose"'s accessible name and the form's Printing value. The "Wanted:" line is written as the wish's row writes it, and the messages' "(SET · number)" has no language, since the name beside it is already localized.

   **Names.** The form's heading uses the wish's card name. The messages after Got it and after Undo name the printing whose copies were added, as that printing is shown to the collector (localized for a non-English printing), with its set and number.
4. **Finish.** A wish that names a finish the printing lists shows it, read-only; the copies get that finish and a finish sent with the form is ignored. Otherwise the form offers the printing's finishes: none, and there is no Finish field and the copies have no finish; one, and it is chosen; several, and "Choose…" is first. A printing that lists any finish needs one: a blank answers "Choose a finish.". This also covers a printing wish whose named finish a catalog refresh has taken off the printing: a lot can't record it, so the collector picks. Spec 094 decision 10 has finish "required here"; a printing with no finishes has none to require.
5. **Quantity** starts at the wish's quantity and takes 1 up to it. Anything else gets the one sentence "Enter a number from 1 to N."
6. **A wish that changed is not acted on.** The form sends back the wish it showed, in three fields: `shown[quantity]`, `shown[printing]` (the printing's external key, blank for any printing) and `shown[finish]` (blank for any finish). When one is missing, malformed or differs from the stored wish, the wish has changed and nothing is written. This is judged first, before the printing named and before the other fields:
   - when the printing in the address can still be listed for the wish as it now is (for a printing wish: the wish's own), the form is drawn again with a 422 and only the sentence "This wish changed. Check it and try again." under Quantity; Quantity and its limit take the wish's quantity now, and condition, price, location and a finish still offered keep what was typed;
   - else the answer is a 303 to the chooser with that sentence as an alert.

   Every refused form sends back the wish as it was read for that answer, so sending it again is judged afresh. A second submission of one form therefore adds nothing (as spec 070 decision 10 does for a proxy).
7. **One write.** The wish is read again under the write lock before anything is judged or written; then the session's earlier usable Got it record is ended, the copies are added as any add is (merging into a matching lot, the 9,999 cap), the wish is lowered or removed, and the new record is made. All of it happens or none does.
8. **Undo** is for the session's latest Got it only. Using it, or a later Got it in the session, ends it. It reads the record, then the lot and the wish, again under the write lock, and judges everything on those reads, so two requests for one Undo act once. It takes the added copies back out of the lot they went into, removing the lot when none are left, and is refused when that lot is gone or holds fewer (as number entry's Undo, spec 026 decision 5). It puts the quantity back on the wish:
   - on the same wish, when it is still on the list, whatever was edited since (its printing and finish included);
   - else on a wish that now matches what it was (spec 110 decision 1), which keeps its own price and note and takes the old ones only where it has none;
   - else on the wish made again with its card, printing, finish, price, note and the time it was made, so the Newest order is as before.

   A sum over 9,999 refuses the whole Undo. The message gives the wish's quantity after the Undo.
9. **The Got it record is working state, left out of the export**, as a bulk removal's Undo is (the export format's Coverage table says so). What it added is in the lots and what it lowered is in the wishes. A backup holds it with the rest of the database. It goes when its session or account goes.
10. **An import that replaces lots ends the chance to undo**, as it does for bulk removals (spec 028 decision 7): the apply keeps a lot's id and overwrites its quantity, so an Undo afterwards would take copies out of the number the file set. (Open Question 1, ruled 2026-12-24.) Likewise an apply that replaces the wish list: an Undo afterwards would add to, or make again, a wish on a list the file has just set.

    **Owed across this spec and spec 116 (#490).** This pull request ends the chance to undo from `CollectionImport::WorkingState.clear!`, which runs when an apply writes a lot. Spec 116 adds `WorkingState.clear_wish_lists!`, which runs when an apply writes or removes a wish, a lot or none; that method must end it too, by the same call. Whichever of the two pull requests merges second adds the line.

## User Stories

### Story 1: Got it

**As a** collector
**I want** to record that I got a card on my list
**So that** the list and the collection agree

**Acceptance criteria:**

- [ ] **AC-1.1** (spec 094 AC-3.1) Given a wish for 3 of Sol Ring C21 · 263 in Foil and a place "Blue binder" When the collector uses Got it for 2 with a condition, a price paid and that place Then the collection holds a lot of 2 of that printing, finish, condition, price and place, the wish reads "Want 1", and the Wishlist says "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1." with an "Undo" button.
- [ ] **AC-1.2** (spec 094 AC-3.2) Given a wish for 1 When Got it adds 1 copy with no location Then the wish is gone and the message reads "Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done."
- [ ] **AC-1.3** Given a wish for a printing and a finish, for 2 When "Got it" is chosen from its row Then the page is headed "Got it: Sol Ring", reads "Wanted: C21 · 263 · Foil, want 2.", shows, in this order, Printing (a value with no control), Quantity (2, from 1 to 2), Finish (a value with no control), Condition, Price paid per copy in the account's currency, Location (with no place or deck, the hint "Add a location" as Add a copy has), "Got it" and "Cancel". Counts of 1,000 or more are written with a delimiter.
- [ ] **AC-1.4** Given a lot with the same printing, finish, condition, price and place as the form names When Got it is submitted Then that lot's quantity rises and no second lot is made.
- [ ] **AC-1.5** Given a wish for 2 When the quantity sent is 3, 0, blank or not a whole number Then the answer is 422 with "Enter a number from 1 to 2." under Quantity and no other sentence about it, the typed values are kept and nothing is written.
- [ ] **AC-1.6** Given a matching lot of 9,999 When Got it is submitted Then the answer is 422 with "One lot can hold at most 9,999 copies." under Quantity and the wish and the lot are unchanged.
- [ ] **AC-1.7** Given a wish that names no finish When the form opens for a printing with several finishes Then Finish has "Choose…" first, nothing chosen, and a submission without one answers 422 with "Choose a finish."; with one finish that finish is chosen and there is no blank option; with none there is no Finish field and the lot has no finish.
- [ ] **AC-1.8** Given a printing wish whose finish the printing no longer lists When the form opens Then it offers the printing's finishes as AC-1.7 says.
- [ ] **AC-1.9** Given a wish on a retired printing When Got it is submitted Then the copies are added and the wish lowered.
- [ ] **AC-1.10** Given a filtered, sorted Wishlist on its second page When a row's menu opens Then it holds "Got it", "Edit", a separator and "Remove" in that order, and after "Got it" or "Cancel" the collector is on that filter and sort again, on that page or the last one there is.

### Story 2: Which printing did you get?

**As a** collector with a wish for any printing
**I want** to say which printing I got
**So that** my collection records the card I hold

**Acceptance criteria:**

- [ ] **AC-2.1** Given a wish for any printing in Foil, for 2 When "Got it" is chosen Then the page is headed "Which printing did you get?", reads "Wanted: Any printing · Foil, want 2.", and lists the card's searchable printings that come in Foil, newest first, each as "SET · number" (with " · LANG" when not English) with "Choose", under the card's name and "N in Foil" (N counts the listed printings across pages, the set filter applied); a retired printing, a token and a printing without Foil are not listed. For a wish for any finish every searchable printing is listed, counted as "N printings" ("1 printing").
- [ ] **AC-2.2** Given more than 12 listed printings When the page opens Then it shows 12 and "Page 1 of 2"; choosing a set and "Filter" narrows the list to it, and the set, the page and the Wishlist's address are kept from page to page and on to the form.
- [ ] **AC-2.3** Given the chooser When "Choose" is used on a printing Then the form opens with that printing as its Printing value, and submitting it adds that printing and lowers the any-printing wish.
- [ ] **AC-2.4** Given an any-printing wish When the form's address names a printing that the chooser would not list (another card's, retired, without the wish's finish, or unknown) Then the answer is 404. A submitted form is judged the same way only when the wish is unchanged (decision 6).
- [ ] **AC-2.5** Given an any-printing wish with no printing to list When "Got it" is chosen Then the chooser says "No printing of this card can be added." (or, when the wish names a finish, "No printing of this card can be added in Foil. Edit the wish to change its finish.") with "Cancel", and no list, Set select or pager.

### Story 3: Undo

**As a** collector who made a mistake
**I want** to take the last Got it back
**So that** the collection and the list are as they were

**Acceptance criteria:**

- [ ] **AC-3.1** Given AC-1.1's result When "Undo" is used Then the lot Got it made is gone, the wish reads "Want 3", and the same Wishlist page says "Undid 2 × Sol Ring (C21 · 263), and you now want 3."
- [ ] **AC-3.2** Given AC-1.2's result for a wish with a price and a note When "Undo" is used Then the wish is back with its printing, finish, quantity, price and note, in the same place in the Newest order, and the copy is gone.
- [ ] **AC-3.3** Given Got it merged 2 copies into a lot of 1 When "Undo" is used Then the lot holds 1.
- [ ] **AC-3.4** Given the lot Got it added to is now gone or holds fewer copies than were added When "Undo" is used Then the message is the alert "Those copies have changed in your collection, so this can't be undone." and neither the collection nor the list changes.
- [ ] **AC-3.5** Given a Got it that was undone, or followed by a later Got it in the session When its Undo is sent again Then the alert is "This can no longer be undone." and nothing changes; an Undo of another session or account answers 404.
- [ ] **AC-3.6** Given a wish that went at zero and a matching wish added since with its own price When "Undo" is used Then the quantity is added to that wish, which keeps its price, and no second wish is made.
- [ ] **AC-3.7** Given the wish to put back on holds so many that the sum passes 9,999 When "Undo" is used Then the alert is "A wish can hold at most 9,999. You already want N." and the copies stay.
- [ ] **AC-3.8** Given a Got it When an import that writes a lot is applied to the account Then that Got it can no longer be undone (decision 10).
- [ ] **AC-3.13** (owed with spec 116) Given a Got it When an import that writes or removes a wish is applied, with no lot written Then that Got it can no longer be undone. It is proved by whichever pull request merges second.
- [ ] **AC-3.9** Given two requests that each found the same usable record When both run its Undo Then the copies come out once and the quantity goes back once, and the second gets "This can no longer be undone."
- [ ] **AC-3.10** Given the wish was edited after Got it (its quantity or finish) and is still on the list When "Undo" is used Then the added quantity goes back on that wish as edited, and the message gives its quantity now.
- [ ] **AC-3.11** Given the wish was lowered by Got it and then merged away into another wish by an edit When "Undo" is used Then a wish is made again as it was, with only the Got it's quantity, beside the survivor.
- [ ] **AC-3.12** Given a Got it's message When it renders Then its "Undo" button posts to the Got it's own Undo with the Wishlist page shown as `return_to`; a bulk removal's Undo button and address are as before.

### Story 4: Only my wish, only once

**As a** collector
**I want** Got it to act on the wish I saw, mine alone
**So that** nothing is added twice or lost

**Acceptance criteria:**

- [ ] **AC-4.1** Given another account's wish When its chooser or form is requested or a Got it is sent for it Then the answer is 404 and nothing is written; signed out, every one of these sends to sign in.
- [ ] **AC-4.2** Given a form opened for a wish that was since lowered, or edited to another printing or finish When it is submitted Then nothing is written and the answer is decision 6's: the form again (422) with only "This wish changed. Check it and try again.", or a 303 to the chooser with that alert when the printing in the address can no longer be listed; a form sent without its `shown` fields counts as changed; when the wish was since removed the answer is 404.
- [ ] **AC-4.3** Given one Got it form submitted twice Then the copies are added once.
- [ ] **AC-4.4** Given a location that is another account's, missing or a deck's own row When it is sent Then the answer is 404 and nothing is written; a zone of a deck is taken and the message reads "to Deck › Zone".
- [ ] **AC-4.5** Given the lot cap is passed (AC-1.6), or a location removed after it was found When Got it is sent Then no copy is added, the wish is unchanged and no Got it record is made (the removed location answers 404, as Add a copy does, spec 032 AC-6.7).
- [ ] **AC-4.6** Given two requests that each found the same wish before either wrote When both use Got it with the wish they showed Then the copies are added once and the second is refused as changed (or not found, when the wish went at zero).

### Story 5: It works on a phone and keeps the instance's promises

**Acceptance criteria:**

- [ ] **AC-5.1** Given a 360px-wide touch screen When the chooser, the form and the message naming a 60-character location render Then nothing scrolls sideways and every control is at least 44px high.
- [ ] **AC-5.2** Given an account with a Got it record When the session ends or the account is deleted Then the record is deleted; the export format document's Coverage table lists the records' table as left out, and no export holds it.
- [ ] **AC-5.3** Given an instance on the previous release When it boots this build Then the migration adds the records' table and changes no other data.

## Functional Requirements

### FR-1: Got it

**Must:** follow decisions 1 to 7; scope the wish, the location and the record to the signed-in account; take the wish from the address, never from a field; take the printing from the wish, or for an any-printing wish from the address, checked as AC-2.4 says; take only quantity, finish, condition, price paid and location from the form, besides what the wish showed; add copies as every other add does; tell the status message's Undo apart from a bulk removal's by its own flash key; work without JavaScript.
**Must not:** write anything on a refused form; lower a wish by any other number than the copies added; change any wish but the one acted on; touch how any other route adds copies; name a collectible, source, format or zone key in a core file.

### FR-2: Undo

**Must:** follow decision 8 in one write; be a `POST`; be offered once, in the status message after the Got it; end earlier bulk removals' Undo when it removes a lot, as number entry's Undo does.
**Must not:** take out more copies than the Got it added; change anything when refused; be open to another session.

### FR-3: Documents and guards

**Must:** move `WishRow.md`, `WishlistPage.md`, `GotIt.md` (its "no hidden field" and its placeholder route included) and `StatusAction.md` to the page as built; change the layout and `shared/_status_message` so a Got it's Undo renders; update the `collection-and-lots` area doc (the wish list section), `tenancy-and-accounts` (the records' table among the tenant-owned ones), `data-portability` (the lists an apply ends), the export format document's Coverage table and the left-out list its guard holds (`spec/export_format_document_spec.rb`), `CLAUDE.md`'s status paragraph and the specs index; add a Got it record to `script/upgrade/seeds/next.rb`; extend the wish core guard to the new files; add the chooser and the form to the touch-floor audits.

## Design and Contracts

### Data Model

One new table, `wish_acquisitions` (the Got it record), in the primary database.

| Column | Type | Rule |
|---|---|---|
| `session_id` | integer, not null | Foreign key, delete cascades |
| `account_id` | integer, not null | Foreign key, delete cascades |
| `lot_id` | integer, null | The lot the copies went into; cleared when that lot is deleted |
| `wish_id` | integer, null | The wish acted on; cleared when that wish is deleted |
| `quantity` | integer, not null | The copies added, 1 to 9,999 (a check in the database) |
| `wish_data` | json, null | What the wish was before the Got it: `catalog_identity_id`, `catalog_entry_id`, `finish`, `max_price_cents`, `note`, `created_at`. Null once the record can't be used |
| `created_at`, `updated_at` | datetime, not null | |

- At most one usable record per session: a partial unique index on `session_id` where `wish_data` is not null.
- Indexes on `session_id`, `account_id`, `lot_id` and `wish_id`.
- The two cleared references: a deleted lot or wish leaves nothing pointing at it, and a record with no lot can't be undone. A usable record with no wish puts the quantity on a wish that matches, or makes the wish again (decision 8). A wish row that is gone is never an error: the Undo acts so, or refuses because the record is spent.

### Interface Contracts

| Request | Does | Refusals |
|---|---|---|
| `GET /wishlist/:wish_id/acquisition/new?set=&page=&return_to=` | The chooser (any-printing wish), or the form (printing wish) | 404 |
| `GET /wishlist/:wish_id/acquisition/new?printing=&return_to=` | The form for a chosen printing, named by its external key; a printing wish ignores `printing` | 404 (AC-2.4) |
| `POST /wishlist/:wish_id/acquisition?printing=&return_to=` | Got it; 303 to the Wishlist it came from. An unchanged any-printing wish sent no printing answers 303 to the chooser, with no alert | 404, 422 |
| `POST /wishlist/acquisitions/:id/undo` (with `return_to`) | Undo; 303 to `return_to` when it is a Wishlist address on this instance, else to the Wishlist, with the notice or the alert | 404 |

Form fields: `lot[quantity]`, `lot[finish]`, `lot[condition]`, `lot[price_paid]`, `lot[location_id]`, and decision 6's three `shown` fields. A return address is followed only when it is on this instance.

The collectible's vocabulary gains one question: which of a card's searchable printings come in a finish. It answers with something the chooser can still filter by set, order newest first, count and page in the database. Its contract comment is its one home.

## Non-Functional Requirements

### Performance

- The chooser and the form run a fixed number of queries whatever the card's number of printings, and load whole records only for the printings shown.

### Security

- Another account's wish, location or record is a 404 (ADR 0017). Card, location and note text is escaped, in pages and in status messages.

### Reliability

- Got it and its Undo are each one transaction.

### Accessibility

- Each field's error is tied to its field; every control takes the 44px floor on a coarse pointer; "Choose" names its card and printing to assistive technology.

### Hosted-door rules

Source terms: no new source. Operator: no admin page shows Got it records. Collector choices: no setting added. Cost per account: one row of under 1 KB per Got it, emptied by the next one, kept until its session goes (as a bulk removal's rows are); no background work, no files.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| Quantity outside 1 to the wish's | 422, "Enter a number from 1 to N." |
| A finish to choose and none chosen | 422, "Choose a finish." |
| A finish the printing doesn't have | 422, "Finish isn't available for this printing" (as Add a copy) |
| Price paid not a non-negative amount with at most two decimals | 422, Add a copy's sentence |
| The lot would pass 9,999 | 422, "One lot can hold at most 9,999 copies." |
| The wish changed since the form was drawn, or no `shown` fields | 422 (or a 303 to the chooser), "This wish changed. Check it and try again." |
| Another account's or a removed wish; a printing that can't be chosen; a location that isn't the account's | 404 |
| A wish whose collectible the instance no longer registers | 404 for the Got it pages |
| Undo after the copies changed | Alert, "Those copies have changed in your collection, so this can't be undone." |
| Undo used or superseded | Alert, "This can no longer be undone." |
| Undo would put the wish over 9,999 | Alert, "A wish can hold at most 9,999. You already want N." |

## Open Questions

None open. Both were ruled on 2026-12-24 by the coordinator, each as recommended:

1. **Does an applied import end a Got it's Undo?** Yes, by one line in `CollectionImport::WorkingState` in this pull request, though the file is the import's; the coordinator tells #490.
2. **A wish edited to another printing or finish after the Got it:** Undo puts the quantity back on that same wish (decision 8). The maintainer may veto this before the merge, so the rule is kept in one method.

## Out of Scope (Future Considerations)

- The Non-Goals above.
- Undo from anywhere but the status message.

## Supersedes

- [Spec 110](../110-keep-a-wish-list/spec.md) FR-2's "let any route other than these lower or raise a wish": Got it and its Undo do too. FR-3's "Must not show … Got it", and decision 10 and AC-3.1 as far as the row's menu holds only Edit and Remove.
- [Spec 094](../094-wish-list/spec.md) decision 10's finish "required here": a printing with no finishes has no Finish field (decision 4).
- [Spec 105](../105-wish-list-design-system/spec.md) decision 15, as far as `GotIt` draws a read-only finish with no hidden field: the form sends the wish it showed (decision 6); and as far as it gives the messages the lot controller's sentence with the English name: they use the printing's name as shown (decision 3).
- [Spec 028](../028-apply-import/spec.md) decision 7: the lists an apply ends gain the Got it record.
- [Spec 030](../030-backup-restore/spec.md) decision 3 and [spec 031](../031-upgrade-from-previous-release/spec.md) decision 7, FR-4 and AC-6.2, as far as they list the tables a restore empties: the Got it records' table cascades from `sessions`, so a restore empties it too.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | First draft from #492, spec 094 and spec 105's `GotIt`; two review rounds folded in; approved |
| 1.1.1 | 2026-12-24 | From the plan's review: a restore empties the records' table with the sessions, so specs 030 and 031 are superseded as far as they list those tables |
| 1.1.0 | 2026-12-24 | From the #490 worker: an apply that replaces the wish list ends the chance to undo (decision 10, AC-3.13), owed across specs 116 and 117; drops 1.0.0's statement that such an apply does not end it |
