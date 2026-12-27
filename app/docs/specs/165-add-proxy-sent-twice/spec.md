# Feature 165: Add proxy sent twice acts once

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round)
**Version:** 1.0.0
**Created:** 2026-12-26
**Branch:** `165-add-proxy-sent-twice`
**Issue:** [#613](https://github.com/plainprogrammer/wyrmshoard/issues/613)
**Area docs that change:** [collection and lots](../../architecture/collection-and-lots.md)
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

## Problem

The deck page's Add proxy form (`GET /decks/:deck_id/zones/:zone/proxies/new?entry=…`) sends the printing, the finish and the number, and nothing of what it was drawn with. The write adds the number to the zone's proxy of that printing and finish, so a second send of one form (two tabs, Back then submit, a double click without scripting) is a second, valid add. An empty zone asked for 2, sent twice, holds 4; both sends answer 303.

## Decisions

"The row" is the zone's proxy of the shown printing in one finish: the one row an add writes to. A zone with none has a row count of 0.

1. **The form says how many each row it can write to holds,** in one hidden field for each finish the Finish select offers, `proxy[shown][<finish key>]`. A printing that lists no finish has one field, `proxy[shown][no_finish]` (`no_finish` is reserved: no vocabulary names a finish so). Each holds plain digits, compared as text; `0` is a value and is checked.
2. **Judged inside the write,** for the chosen finish only, against the count the write reads. A send whose count no longer holds writes nothing and answers 422. It is judged after the lookups that answer 404 and before every sentence the write gives (the number, the finish, the cap). A blank finish, or one the page never offered, has no field: no count judges it, and it gets its finish sentence as before. So the proxy sentence comes before a finish sentence only when a finish offered at draw has since left the printing.
3. **A send that shows nothing for the chosen finish is not checked** (a hand-made request, or a page drawn before the upgrade), as spec 159 decision 3: an absent or blank value is not checked, and any other value that is not the count is refused.
4. **The refused page is drawn from the zone now,** with the finish and the number kept. Its hidden fields are always drawn from the counts just read, one for each finish the printing now lists, never from what was sent. So a deliberate second try is one more send, and that send acts once.
5. **The sentence** is Add a new copy's and Add to deck's, word for word, under Quantity, taken from its constant: "This proxy changed. Check the quantity and try again." (`Deck::Proxy::AddCopy::CHANGED`).
6. **The zone is found again inside the write,** through the account, so a zone removed or moved with its deck since the request looked it up is a 404 and is not read as a count that changed.

## Why the count differs from spec 159 ruling R2

Spec 159 (Add to deck) sends how many proxies of the card the collection has, over every deck, zone, printing and finish, and issue #613 suggested the same here. On Add to deck the zone is chosen after the page is drawn, so counting rows would need a count for each zone of each deck and each finish. Here the page's address fixes the zone and the printing, and only the finish is chosen afterwards, so the form can carry the exact rows. A change to another finish, printing, zone or deck then refuses nothing, which the run's brief asks to be checked. The two forms keep their own rules; Add to deck is unchanged.

## Rulings

| # | Question | Ruling | State |
|---|----------|--------|-------|
| R1 | Route | Bounded mini-spec, test-first, no plan, as specs 154 and 159 | The run's coordinator, 2026-12-26 |
| R2 | What the form shows | Option A, decision 1. Not chosen: one count for the printing in the zone over all finishes; spec 159 ruling R2's card-wide count | The run's coordinator, 2026-12-26 |
| R3 | The sentence | No new wording: decision 5's | The run's coordinator, 2026-12-26 |

## Acceptance Criteria

"The proxy sentence" is decision 5's. "The form" is the Add proxy form as one page drew it.

### Story 1: a second send of one form writes nothing

- [ ] **AC-1.1** Given an empty zone When the form is sent with Nonfoil and 2, and sent again after the first answer Then the first answers 303 as before, and the second answers 422 with the proxy sentence under Quantity and no other field sentence; the zone holds one row of 2.
- [ ] **AC-1.2** Given the page of AC-1.1's refusal Then it keeps Nonfoil and 2 and carries 2 for Nonfoil and 0 for Foil; When its form is sent Then 303 and the row holds 4, and that form sent again is refused.
- [ ] **AC-1.3** Given a form drawn while the chosen finish had no row When a row of that zone, printing and finish appears before the send Then it is refused as AC-1.1 and the row is unchanged.
- [ ] **AC-1.4** Given a form drawn while the row held 3 When the row is removed before the send Then it is refused and nothing is written; the refused page carries 0, and its form records the number.
- [ ] **AC-1.5** Given a row count that no longer holds and a number that is not from 1 to 9,999, or a row at the cap that the page did not see Then only the proxy sentence is shown. Given a count that still holds, a blank finish, or a finish never offered Then the number's, the finish's and the cap's sentences are as before.
- [ ] **AC-1.6** Given the other write lands after this request has looked up the zone and before its write begins Then this one is refused as AC-1.1.
- [ ] **AC-1.7** Given a form showing a count above 0 When the deck is removed, or moved to the other collection, after the request has looked up the zone and before its write begins Then 404 and nothing more is written.
- [ ] **AC-1.8** Given a printing that lists no finish Then the form carries one count, and sent twice it records once.
- [ ] **AC-1.9** Given a session in the household collection When the form is sent twice Then the second is refused as AC-1.1, on the household's page, and the household's deck holds one send's number.

### Story 2: nothing else is refused

- [ ] **AC-2.1** Given a form drawn When, before it is sent, a proxy of the printing's other finish, of another printing of the card or of the same printing in another zone or another deck is recorded, or a copy of the card is added Then the send records as before.
- [ ] **AC-2.2** Given one page with two finishes When Nonfoil is sent and then, from the same page, Foil Then both record.
- [ ] **AC-2.3** Given an add has succeeded When the form is opened again and sent Then 303, and the number joins the same row.
- [ ] **AC-2.4** Given a send with no value for the chosen finish, a blank one, or a `proxy[shown]` that is not a set of named values Then it is judged as before this feature. Given any other value that is not the row's count, a set of values included Then it is refused. No shape of `proxy[shown]` answers 500.
- [ ] **AC-2.5** Given the printing's finishes changed in a catalog refresh after the form was drawn When a send is refused Then the refused page carries one count for each finish the printing now lists, or the one for none. A printing retired since the draw is a 404, as before.

## Contracts

- **Fields.** Decision 1's `proxy[shown][…]`. No new route, schema, export format or wording.
- **A refused send** is a 422 of the same page; the success line is unchanged.
- **One transaction around the write.** The zone is found, the count read, the number read and `Deck::Proxy.add!` called inside it. The example of two overlapping sends makes the second write on one connection just before this one opens; between connections the guard rests on SQLite's immediate transactions, as spec 159's does.
- **`Deck::Proxy.add!` is unchanged.** Its callers are this form and Add to deck, which judges its own count (spec 159); the import writes proxies without it.

## Accepted limits

- The guard compares counts, not whether a send happened: a row back at the shown count before the second send (proxies removed or replaced in between) is added to again, as with specs 154 and 159.
- A row changed for any other reason refuses once, and nothing is written: a deliberate add from a page restored by Back, another tab or member adding or changing the count, Use my copy or Add a new copy lowering it, an import, or a change of format merging proxies into it. The redrawn page sends.
- After a double click without scripting the browser shows the refusal although the first send wrote, on a page that keeps the finish and the number and shows no count. One more press then records the number again; the deck page shows what the zone holds.

## Supersedes

In part, for a second send of one form, or a send whose row changed since its page was drawn:

- Spec 068 decision 1's "a second add of the same three merges into it", decision 4, AC-1.6 and FR-1's "merge an add into the proxy of its zone, printing and finish": refused, no longer merged.
- Spec 068 AC-1.8 and AC-1.9: the proxy sentence in place of the number's, the finish's or the cap's. AC-1.9's "never two rows of one zone, printing and finish" stands.
- Spec 068's error row "Two submits of one add together": the second send of one form is refused, not added.

An add from a freshly drawn page merges as before. Spec 159 left this page out of its scope; this takes it on.

## Documents that change

- [Collection and lots](../../architecture/collection-and-lots.md): the proxy table's Add row, a "Sending Add proxy twice" section, the line in "Sending Add to deck twice" that names #613, the re-read invariant paragraph, sources and the distillation log.
- The design system's [AddProxy](../../design-system/components/AddProxy.md): the hidden fields, the "adds the quantities" line and the list of errors.
- [The specs index](../README.md): this row, and both directions of the supersession.

## Out of Scope

- Add to deck, its card-wide count, and what a refused Add to deck page checks when one proxy choice is left (with the maintainer).
- Add a copy and quick add, which show nothing they use up.
- Change proxy count, which sets a number, and Remove proxy, whose second send is a 404.
- Disabling a button after a press, or any scripting.

## Build order

Test-first, one commit a task.

1. The guard and the form's fields (Story 1).
2. The cases that must not be refused (Story 2).
3. The documents.

## Changelog
