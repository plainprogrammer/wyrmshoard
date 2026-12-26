# Feature 154: A move or return sent twice acts once

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round)
**Version:** 1.0.0
**Created:** 2026-12-26
**Branch:** `154-move-copies-sent-twice`
**Issue:** [#594](https://github.com/plainprogrammer/wyrmshoard/issues/594)
**Area docs that change:** [collection and lots](../../architecture/collection-and-lots.md)
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

## Problem

Four pages move or return some of a lot's copies, and their forms send only how many. A second send of one form (two tabs, Back then submit, a double click without scripting) is a second, valid move while the lot still holds enough, so twice as many copies move as were asked for. No copy is created or lost.

The four pages:

| Page | Path | Writes |
|---|---|---|
| Move copies | `/lots/:lot_id/move/new` | one collection |
| Move to household, or Move to my collection | `/lots/:lot_id/crossing/new` | both collections |
| Mark returned | `/lots/:lot_id/marked_return/new` | the household collection |
| Return to the household | `/decks/:deck_id/zones/:zone/returns/new` | the household collection, as a crossing |

## Decisions

1. **Each form says what its page showed.** Move copies and Move to the other collection send the lot's quantity and place. Mark returned sends the lot's quantity. Return to the household sends each listed lot's quantity, as Use my copy does.
2. **Judged inside the write,** against the lot as the write reads it, so no other write can come between, two sends that overlap included. A send whose quantity or place no longer holds writes nothing and answers 422. It is judged after the lookups that answer 404 and, on the three pages of one lot, before the number typed and the destination chosen.
3. **A send that shows nothing is not checked** (a hand-made request, or a page drawn before the upgrade), as for Edit copy (spec 139 decision 10). Each shown value is taken by itself: an absent one or a blank quantity is not checked, a shown place of `""` means no location and is checked, and any other value that is not the lot's is refused.
4. **The refused page is drawn from what the lot holds now,** with what the person typed and chose kept, and with the new shown values. So a deliberate second move is one more send, and that send acts once. On Move copies, To is built again from the lot as it is now, and the chosen destination stays listed and chosen even when the lot is now there (a newly opened page leaves the lot's own place out). Sending that says "Those copies are already there." and writes nothing, where a To fallen back to another choice would move copies somewhere nobody picked.
5. **One sentence for what changed.** On the three pages of one lot, under Copies and alone: the changed-quantity sentence when the quantity no longer holds, else the moved sentence when the place no longer holds. On Return to the household, as on Use my copy: the number typed for a lot is read first, and only a lot with a whole number above 0 is judged against what was shown; the return sentence appears once under the lots for any number of changed lots, and each lot's own range sentence still shows under it, saying what that lot holds now.
6. **The sentences** (ruling R2). No new wording:
   - a changed quantity: "This lot changed. Check the quantity and try again." (Edit copy's)
   - a changed place: "This lot was moved. Check its location and try again." (Edit copy's)
   - Return to the household: "Those copies changed. Check the numbers and try again." (Use my copy's)

   The four pages take them from one place, so another choice is one change. Edit copy and Use my copy keep their own.

## Rulings

| # | Question | Ruling | State |
|---|----------|--------|-------|
| R1 | Route and guard | Bounded mini-spec, no plan, all four pages, the guard of decisions 1 to 4 | Confirmed by the run's coordinator, 2026-12-26 |
| R2 | The sentence a refused second send shows | Option A: no new sentence; the Edit copy and Use my copy sentences (decision 6) | Ruled by the maintainer, 2026-12-26 |

## Acceptance Criteria

"The changed sentence", "the moved sentence" and "the return sentence" are decision 6's three. "Sent twice" means the form as one page drew it, sent, and sent again after the first answer.

### Story 1: Move copies

- [ ] **AC-1.1** Given an unplaced lot of 5 When Move copies of 2 to "Long box" is sent twice Then the first answers 303 as before, and the second answers 422 with the changed sentence under Copies; the lot holds 3 and "Long box" holds 2.
- [ ] **AC-1.2** Given the page of AC-1.1's refusal Then it shows ×3, Copies holds 2 and "Long box" is chosen; and When that page's form is sent Then 2 more move, and sending that form again is refused as AC-1.1.
- [ ] **AC-1.3** Given a move of every copy to a place with no lot of that identity, so the lot keeps its row (from a place, or from no location) When it is sent twice Then the second answers 422 with the moved sentence under Copies, in place of "Those copies are already there.", and nothing is written; To still holds the destination chosen, and that page's form sent answers 422 "Those copies are already there."
- [ ] **AC-1.4** Given a form whose shown values no longer hold When its number is out of range for the lot now, or its destination is where the lot now is Then only the sentence of decision 5 is shown.
- [ ] **AC-1.5** Given a send with no shown quantity and no shown place Then it is judged as before this feature.
- [ ] **AC-1.6** Given the lot or the destination is gone Then 404 as before.
- [ ] **AC-1.7** Given a refusal whose redrawn page has nowhere left to move to (the lot is unplaced and there is no place and no deck), so the page has no form Then the sentence is still shown, above the sentence that says so.
- [ ] **AC-1.8** Given the other send's write lands between this request's read of the lot and its write Then this one answers 422 as in AC-1.1 and only the other's copies have moved. This holds on all four pages.

### Story 2: Move to the other collection

- [ ] **AC-2.1** Given an own lot of 5 When Move to the household collection of 2 is sent twice Then the second answers 422 with the changed sentence under Copies; the own lot holds 3 and the household holds 2. The same holds the other way, from the household collection.
- [ ] **AC-2.2** Given the page of that refusal Then it shows the lot's quantity and place now, keeps the number typed and the place chosen there, and its form sent moves 2 more.
- [ ] **AC-2.3** Given the page drawn for a lot in a place When the lot has since been moved to another place with its quantity kept, and the form is sent Then 422 with the moved sentence and neither collection changes.
- [ ] **AC-2.4** AC-1.4 (a stale send with a number out of range, e.g. 3 of 5 twice) and AC-1.5 hold on this page.

### Story 3: Mark returned

- [ ] **AC-3.1** Given a borrowed lot of 5 When Mark returned of 2 is sent twice Then the second answers 422 with the changed sentence under Copies, 3 are still borrowed and 2 are back; the page shows ×3 and Copies holds 2.
- [ ] **AC-3.2** Given every copy of a borrowed lot returned When the form is sent again Then 404, as before.
- [ ] **AC-3.3** Given the page of AC-3.1's refusal Then its form sent returns 2 more, and 1 is still borrowed.
- [ ] **AC-3.4** AC-1.4 (e.g. 3 of 5 twice: only the changed sentence) and AC-1.5 hold on this page.

### Story 4: Return to the household

- [ ] **AC-4.1** Given 5 copies borrowed for a deck zone When a return of 2 is sent twice Then the second answers 422 with the return sentence under the lots, nothing is written and 3 are still borrowed; the number typed is kept and the page's form sent returns 2 more.
- [ ] **AC-4.2** Given two borrowed lots, a number above 0 for each, and one of them changed since the page was drawn Then nothing is returned from either.
- [ ] **AC-4.3** Given a lot left at 0 changed since the page was drawn When copies of another lot are returned Then they are returned.
- [ ] **AC-4.4** Given a send with no shown quantity for a lot Then that lot is judged as before this feature.
- [ ] **AC-4.5** Given 5 borrowed When a return of 4 is sent twice Then the second shows the return sentence under the lots and "Choose from 1 to 1 copies." under the lot, and nothing is written. A number that is not a whole number above 0 gets the sentences it got before and is not judged against what was shown.
- [ ] **AC-4.6** Given a lot with a number above 0 that has since been returned whole Then 404, as before, and nothing is returned from any other lot.

## Contracts

- **Fields.** Move copies and Move to the other collection: `shown_quantity` and `shown_location`, as Edit copy sends them. Mark returned: `shown_quantity`. Return to the household: `shown[<lot id>]`, as Use my copy sends it.
- **No new route, schema, export format or wording.** A refused send is a 422 of the same page. Success lines are unchanged.
- **Code that moves or returns with no page behind it** shows nothing and is unchanged: Use my copy and Add to deck (through `Lot::MoveIntoZone`), the bulk moves, and the returns a deck's removal makes.
- **A crossing's own refusals** (the drawn-for and reload alerts) still come first.

## Accepted limits

- The guard compares what the lot holds, not whether a send happened: a lot that is back at the shown quantity and place before the second send (copies added in between) is acted on again, as with Edit copy.
- After a double click without scripting the browser shows the second answer, so the person sees the refusal although the first send moved the copies. The redrawn count and place tell them.

## Supersedes

In part, for a send that shows what its page showed:

- Spec 139, the error scenarios "The same form sent twice (Back, then submit)", which accepted that the second send may move more copies, as Move copies did, and "Another member moved or removed the lot meanwhile", where the range error on what is left is now the changed or moved sentence.
- Spec 142, the error scenario "The copies were already marked returned", the same way.
- Spec 032 AC-3.7 and P4: a move of every copy sent twice says the moved sentence, not "Those copies are already there."

## Documents that change

- [Collection and lots](../../architecture/collection-and-lots.md): the re-read invariant, moving copies, moving to the other collection, returning, the named constants and the sources.
- The design system's [MoveBetweenCollections](../../design-system/components/MoveBetweenCollections.md) (the form's fields and its refusals) and [BorrowedCopies](../../design-system/components/BorrowedCopies.md) (both return pages).
- [The specs index](../README.md): this row, and both directions of the supersession.

## Out of Scope

- Add to deck and Add a copy sent twice: each takes or adds again. #594 names neither.
- The bulk actions: Move to leaves a lot that is already there, and the move to the other collection already refuses a selection that is not the one it counted (spec 140).
- Use my copy and Use a household copy, which already send what they showed.
- Disabling a button after a press, or any scripting.

## Build order

Test-first, one commit a task.

1. The shared judgement and sentences, then Move copies (Story 1).
2. Move to the other collection (Story 2).
3. Mark returned and Return to the household (Stories 3 and 4).
4. The area doc and the specs index.
