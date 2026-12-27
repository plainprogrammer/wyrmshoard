# Feature 167: A refused Add to deck leaves the choice to the collector

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round)
**Version:** 1.0.0
**Created:** 2026-12-26
**Branch:** `167-pick-the-proxy-yourself`
**Issue:** [#619](https://github.com/plainprogrammer/wyrmshoard/issues/619)
**Area docs that change:** [collection and lots](../../architecture/collection-and-lots.md)
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

## Problem

When Add to deck (`/catalog/entries/:key/deck_additions/new`) is refused and one choice is left under "What to use", the page checks that choice itself, also when the collector had chosen something else (spec 071 decision 11). The number stays filled in. So after "My copies" sent twice for a printing with one finish or none, where the first send took every free copy, one more press records proxies the collector never chose (spec 159 recorded this as an accepted limit).

## Decisions

1. **On a refused page the only radio ever checked is the one the collector sent,** while it is still offered. When it is not, nothing is checked, even when one option is left (the maintainer's ruling, 2026-12-26). The radios are `required`, so the collector picks before the form goes.
2. **A blank or unrecognised choice draws nothing checked** too, on a one-option page as well. Both are answered by "Choose what to use.", which asks the collector to choose, so checking one beside that sentence would choose for them. A page as this app draws it sends a blank choice only when nothing was checked and the browser did not stop it, and never an unrecognised one. Not chosen: treating a blank or unrecognised send as a page opened fresh, which would put a second rule on refused pages and bring back one press from a proxy nobody chose.
3. **A page opened fresh is unchanged:** with one option it is checked (spec 060 decision 14; spec 071 decision 9).
4. **The one option is checked only when nothing was sent and nothing refused,** so the rule does not depend on whether `#save` ran. Not chosen: checking it whenever nothing was refused, which leaves an unsaved addition holding a choice that is not offered with another one checked.

## Acceptance Criteria

"Sent twice" means the form as one page drew it, filled in, sent, and sent again after the first answer. "A one-proxy printing" is one that lists one finish or none; AC-1.1, AC-1.2 and AC-2.1 hold for both.

- [ ] **AC-1.1** Given an own collection and a one-proxy printing with free copies When "My copies" for all of them is sent twice Then the second answers 422 with "You have no free copy of <name> to use." under "What to use", the only radio is the proxy and it is not checked, and the zone and the number are kept.
- [ ] **AC-1.2** Given the page of AC-1.1 When its form is sent as drawn Then 422 with "Choose what to use." under "What to use", no proxy is recorded and no copy moves.
- [ ] **AC-1.3** Given a member with no free copy of their own of a one-proxy printing and a household that has some When a borrow of all of them is sent twice Then the second answers 422 with "The household collection has no free copy of <name> to use.", and the only radio, the proxy, is not checked.
- [ ] **AC-1.4** Given the household collection and a one-proxy printing with free copies there When "Household copies" for all of them is sent twice Then the second answers 422 with "The household collection has no free copy of <name> to use.", and the only radio is not checked.
- [ ] **AC-1.5** Given a one-option page When a send has no choice, or a choice of no recognised shape Then 422 with "Choose what to use." and the radio is not checked.
- [ ] **AC-1.6** Given a one-option page When a send names a proxy that is not offered Then 422 with that case's sentence, as before, and the radio is not checked: "That finish isn't available for this printing." for an unlisted finish or a finish on a printing that lists none, "Choose a finish." for a bare proxy on a printing with one finish.
- [ ] **AC-1.7** Given a one-option page When a send with no zone names "My copies" and none is free Then 422 with "Choose a deck and zone." and the radio is not checked.
- [ ] **AC-2.1** Given a one-proxy printing with no free copy When the page is opened Then its one radio is checked.
- [ ] **AC-2.2** Given a refused send whose choice is still offered, a lone proxy included Then the redrawn page has that radio checked.

## Contracts

- **`Deck::Addition#chosen`** returns the sent choice while it is offered; else the only option when nothing was sent and nothing refused; else nothing. Its comment says so.
- **No change** to a route, a field, a sentence, what a send writes or refuses, the schema or the export format. The markup differs only in which radio is `checked`.

## Supersedes

- Spec 071 decision 11, in part: after "You have no free copy of <name> to use.", the only option left is no longer "chosen as at first".
- Spec 071 decision 9, in part: "With one option ... it is chosen" holds for a page opened fresh only.
- Spec 159's accepted limit that the redrawn page checks a lone proxy radio after the first send took every free copy: closed.

Spec 060 decision 14 stands, for a page opened fresh.

## Documents that change

- [Collection and lots](../../architecture/collection-and-lots.md): the card page's Add to deck paragraph, "Sending Add to deck twice" (its accepted limits), sources and the distillation log, where spec 165's row also gets its pull request's number (#618).
- The design system's [AddToDeck](../../design-system/components/AddToDeck.md), and `ChoicePage`'s pointer line to it.
- [The specs index](../README.md): this row, and both directions of the supersession.

## Out of Scope

- The deck page's Add proxy form (#613, done), and the Use my copy and Use a household copy pages.
- Emptying or changing the number on a refused page.
- New wording and any scripting.

## Build order

Test-first: the request examples and `#chosen`, then the documents. Two existing examples expect the old behaviour and change on purpose:

- `spec/requests/deck_additions_spec.rb`, "offers only the proxy once nothing is free any more, chosen, after the refusal (decision 11)";
- `spec/models/deck/addition_spec.rb`, "keeps what was submitted as the chosen option, unless it is no longer one (decision 11)", whose last line expects the lone proxy for a sent "copies" that is not offered.
