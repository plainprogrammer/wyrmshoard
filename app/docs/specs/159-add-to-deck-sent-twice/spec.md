# Feature 159: Add to deck sent twice acts once

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round)
**Version:** 1.0.1
**Created:** 2026-12-26
**Branch:** `159-add-to-deck-sent-twice`
**Issue:** [#604](https://github.com/plainprogrammer/wyrmshoard/issues/604)
**Area docs that change:** [collection and lots](../../architecture/collection-and-lots.md)
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

## Problem

Add to deck (`/catalog/entries/:key/deck_additions/new`) sends how many and what to use, and nothing of what its page showed. A second send of one form (two tabs, Back then submit, a double click without scripting) is a second, valid add while enough stay free, so twice as much goes into the deck as was asked for. No copy is created or lost.

All three choices of "What to use" do it, each reproduced with a request example on `712dc380` (2 asked for, sent twice):

| Choice | What a second send does |
|---|---|
| My copies ("Household copies" in the household collection) | moves 2 more free copies into the zone |
| Borrow from the household collection | borrows 2 more |
| A proxy | records 2 more proxies |

## Decisions

1. **The form says what its page showed,** in hidden fields:

   | Field | Sent when | Holds | Judged for |
   |---|---|---|---|
   | `shown_copies` | "My copies" is offered | the free count its label shows | My copies |
   | `shown_household` | "Borrow from the household collection" is offered | the household's free count its label shows | Borrow |
   | `shown_proxies` | always | how many proxies of this card the working collection has, over every deck, zone, printing and finish | each proxy choice |

   Each holds plain digits, with no thousands delimiter (the labels have one), compared as text; `0` is a value and is checked. Only the chosen use's field is judged. The page shows no proxy count; `shown_proxies` is in the form alone (ruling R2).
2. **Judged inside the write,** against the count the write reads, so no other write can come between, two sends that overlap included. A send whose count no longer holds writes nothing and answers 422. It is judged after the lookups that answer 404 and after the two sentences for a blank zone and an unrecognised use, and before every sentence the write itself gives: the number typed (a proxy's too, which is read inside the write), a finish, a cap, a lot that can't be moved.
3. **A send that shows nothing is not checked** (a hand-made request, or a page drawn before the upgrade), as spec 154 decision 3: an absent or blank value is not checked, and any other value that is not the count is refused.
4. **With no free copy left, the page says so as before.** For My copies and Borrow, when the write reads no free copy at all, the answer is today's "no free copy" sentence under What to use, and not the changed sentence.
5. **The refused page is drawn from the collection now,** with the zone, the number and the choice kept, and with the new shown values. So a deliberate second add is one more send, and that send acts once.
6. **The sentences** are existing ones, word for word, under How many (ruling R3), taken from their constants so no text is copied:
   - My copies and Borrow: "Those copies changed. Check the numbers and try again." (Use my copy's, `Deck::Proxy::UseCopies::CHANGED`)
   - a proxy: "This proxy changed. Check the quantity and try again." (Add a new copy's, `Deck::Proxy::AddCopy::CHANGED`)

## Rulings

| # | Question | Ruling | State |
|---|----------|--------|-------|
| R1 | Route | Bounded mini-spec, test-first, no plan, following spec 154; Add a copy stays out of scope and unchanged | Confirmed by the run's coordinator, 2026-12-26 |
| R2 | The proxy guard | Option A: the form sends how many proxies of the card the collection has over all its decks. Not chosen: one number per zone; no guard; a one-time form token | Ruled by the maintainer, 2026-12-26 |
| R3 | The sentences | No new wording: decision 6's two | Ruled by the maintainer, 2026-12-26 |

## Acceptance Criteria

"The copies sentence" and "the proxy sentence" are decision 6's two. "Sent twice" means the form as one page drew it, sent, and sent again after the first answer.

### Story 1: My copies

- [ ] **AC-1.1** Given 5 free copies and an empty deck When 2 of My copies for Main is sent twice Then the first answers 303 as before, and the second answers 422 with the copies sentence under How many; 3 are free and Main holds 2.
- [ ] **AC-1.2** Given the page of AC-1.1's refusal Then it shows 3 free, and keeps the zone, the number 2 and the choice; and When that page's form is sent Then 2 more move, and sending that form again is refused as AC-1.1.
- [ ] **AC-1.3** Given a session in the household collection When "Household copies" is sent twice Then the second is refused as AC-1.1, and the household's copies and deck hold what one send made.
- [ ] **AC-1.4** Given a form whose shown count no longer holds When its number is over what is free now (3 of 5 sent twice) or is not a whole number Then only the copies sentence is shown.
- [ ] **AC-1.5** Given the first send took every free copy (5 of 5) When it is sent again Then 422 with "You have no free copy of <name> to use." under What to use, as before, and not the copies sentence.
- [ ] **AC-1.6** Given a send with no `shown_copies` Then it is judged as before this feature.
- [ ] **AC-1.7** Given a zone that is gone or is another account's Then 404 as before; and given a blank zone or no choice Then the sentences are as before and the copies sentence is not among them.
- [ ] **AC-1.8** Given the other send's write lands after this request has looked up the zone and before its write begins Then this one is refused as AC-1.1 and only the other's copies have moved. This holds for each of the three choices.
- [ ] **AC-1.9** Given the free count is as shown but a free copy has changed place since the page was drawn When the form is sent Then it acts.

### Story 2: Borrow from the household collection

- [ ] **AC-2.1** Given 5 free household copies When a borrow of 2 is sent twice Then the second answers 422 with the copies sentence under How many; the household has 3 free and 2 borrowed.
- [ ] **AC-2.2** Given the page of that refusal Then it shows 3 free in the household collection, and its form borrows 2 more.
- [ ] **AC-2.3** Given the first borrow took every free household copy When it is sent again Then 422 with "The household collection has no free copy of <name> to use.", as before.
- [ ] **AC-2.4** Given one page with own free copies and household ones When a borrow is sent and then, from the same page, My copies Then both act: each is judged against its own count.
- [ ] **AC-2.5** AC-1.4 and AC-1.6 (with `shown_household`) hold for Borrow, and a send the crossing refuses (a stale household stamp) is refused as before.

### Story 3: A proxy

- [ ] **AC-3.1** Given a deck with no proxy of the card When a proxy of 2 for Main is sent twice Then the second answers 422 with the proxy sentence under How many; Main holds 2 proxies.
- [ ] **AC-3.2** Given the page of that refusal Then it keeps the zone, the number 2 and the choice; its form records 2 more (4), and sending that form again is refused.
- [ ] **AC-3.3** Given a page drawn, and then a proxy of this card recorded or removed in another zone, finish or printing When the page's form is sent Then it is refused as AC-3.1, and the refused page's form records it.
- [ ] **AC-3.4** Given only the free copies of the card, proxies of another card, or another account's proxies of this card changed since the page was drawn When a proxy is sent Then it is recorded.
- [ ] **AC-3.5** Given a send with no `shown_proxies` Then it is judged as before this feature.
- [ ] **AC-3.6** Given a shown count that no longer holds, and a number that is not from 1 to 9,999 or a finish the printing doesn't list Then only the proxy sentence is shown.

## Contracts

- **Fields.** Decision 1's three. No new route, schema, export format or wording.
- **A refused send** is a 422 of the same page; its counts and shown values are read after the refused write. Success lines are unchanged.
- **The other writes are unchanged:** `Lot::MoveIntoZone`, `Deck::Proxy.add!`, `Loan::Borrowing`, Use my copy, Use a household copy and the deck page's proxy pages.
- **A crossing's own refusals** (the drawn-for and reload alerts) still come first.

## Accepted limits

- The guard compares counts, not whether a send happened: a count that is back at the shown one before the second send (copies added, or proxies removed, in between) is acted on again, as with spec 154.
- A count that changed for any other reason refuses once too (another tab, another member borrowing, an import): nothing is written and the redrawn page sends.
- **A false refusal for a proxy.** The count is the card's over every deck, so a change to its proxies anywhere refuses a send that would have doubled nothing, the person's own deliberate second proxy sent from a page restored by Back included. The redrawn page sends.
- After a double click without scripting the browser shows the second answer, so the person sees the refusal although the first send wrote. The redrawn free count tells them for copies while any is free; for a proxy the page shows none, and the card page's "In decks" does.
- **When the first send took every free copy** (AC-1.5, AC-2.3), the redrawn page has no radio for them, keeps the number typed, and checks a proxy radio when it is the only choice left (spec 071 decision 9). One more press then records that many proxies. That press is a new send of a new page, as before this feature.
- Only the free count is judged, not where the copies are.

## Supersedes

In part, for a send that shows what its page showed:

- Spec 071 AC-3.3, AC-3.8 and AC-3.9, for My copies: a free count that changed gets the copies sentence in place of "Enter a number from 1 to N.", and a send that would still fit is refused.
- Spec 071 AC-4.4 and AC-4.6, and its error rows "Two submits together" and "A copy moved into a zone in another tab", for a proxy and for copies: a second submission is refused, no longer merged, and a changed count gets the proxy sentence in place of the number's or the finish's.
- Spec 142 AC-1.4, the same way for Borrow ("copies taken or moved since the page was drawn").

Spec 154 left Add to deck out of its scope; this takes it on.

## Documents that change

- [Collection and lots](../../architecture/collection-and-lots.md): the card page's Add to deck paragraph, "Sending a move or return twice" and its pointers, the borrowing paragraph, sources and the distillation log.
- The design system's [AddToDeck](../../design-system/components/AddToDeck.md): the hidden fields and the refusals.
- [The specs index](../README.md): this row, and both directions of the supersession.

## Out of Scope

- **Add a copy** (the card page, quick add): an add creates copies and shows nothing it uses up, so a second send is a second add (ruling R1). Number entry and the scanner already add once for each line key or reading key, and "Add a new copy" for a proxy already refuses a second send (spec 070 decision 10).
- The deck page's own "add a proxy" page: an add, not named by #604.
- Use my copy and Use a household copy, which already send what they showed.
- Disabling a button after a press, or any scripting.

## Build order

Test-first, one commit a task.

1. My copies, both collections (Story 1).
2. Borrow (Story 2).
3. Proxies (Story 3).
4. The documents.

## Changelog

- 1.0.1 (2026-12-26): Out of Scope said number entry and the scanner add again when sent again; they don't (implementation review). No criterion changed.
