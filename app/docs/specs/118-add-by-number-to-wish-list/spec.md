# Feature 118: Add by Number to the Wish List

**Type:** architectural
**Status:** Approved
**Approval:** Gate A approved by the coordinator under the maintainer's delegation, 2026-12-24. The coordinator ruled Open Questions 1 to 4; the rulings are open to the maintainer's veto before the merge.
**Version:** 1.0.0
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `118-add-by-number-to-wish-list`
**Plan:** retired in `2db24e49c8de5f9de7dd07ba59caea171d2a2a99`; read it with `git show 2db24e49c8de5f9de7dd07ba59caea171d2a2a99^:./docs/specs/118-add-by-number-to-wish-list/plan.md`
**Issue:** [#494](https://github.com/plainprogrammer/wyrmshoard/issues/494), build issue 7 of [spec 094](../094-wish-list/spec.md), for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Builds on:** spec 094 (decisions 4 and 7; Story 6), [spec 026](../026-typed-entry/spec.md) (Add by number, its list and Undo) and [spec 110](../110-keep-a-wish-list/spec.md) (the wish list as built)
**ADR:** none. The list gains two columns of working state; no choice here has a cost beyond this feature.
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A set completer knows the numbers they are missing, and today puts them on the wish list one card page at a time. Add by number already turns a set and a run of numbers into cards without leaving the keyboard, but it only adds to the collection.

> **Terms.** *Destination*: where a line goes, **Collection** or **Wishlist**. *Line*, *list*, *line key*: as spec 026 defines them; a **wish line** is a line added with Wishlist chosen. *Wish*: as spec 110 defines it.

## Goals

- A collector chooses Wishlist on the Add by number page, and each line becomes a wish on that printing and finish, merged into a matching wish.
- Each wish line has an Undo that takes back only what that line added.
- Add by number to the collection behaves as it does today.

## Non-Goals

- Choosing a price, a note, "Any printing" or "Any finish" for a wish line. A wish is changed on the Wishlist.
- A link to Add by number from the Wishlist page, a set checklist, or a change to the wish row, the Wishlist page, Got it (#492) or the export and import (#490).
- Any change to `Wish`: `Wish.add!` already merges as spec 110 decision 1 says.

## Users and Context

**Primary users:** a collector completing a set, at a keyboard.
**Secondary users:** the builders of #490 and #492, who also touch wishes.
**Usage context:** a list of missing numbers in hand; a sitting of tens of lines for one set.
**User mental model:** "Same page, same typing, but these are cards I want." Undo means "take back what I just typed".

## Decisions

Spec 094 decision 4 rules the destination, the printing and finish, the merge and the per-line Undo. These are the calls it leaves.

1. **The destination is a two-way control, "Add to": Collection or Wishlist,** above the form, on both the set form and the line form, in the design system's `c-seg` pattern. It is a form of its own that reloads the page from its address (set, language, finish and location kept), so it works without scripting and a number typed but not added is not kept.
2. **The destination is remembered for the sitting by the page's address** (`to=wishlist`; Collection, the default, adds nothing to it), as the finish and location are after an add (spec 026 decision 3; spec 034 decision 2). It survives an add, an Undo, a change of language, a change of set and a reload. "Change set" and the set form carry the destination only; finish and location are dropped there, as today. A link into the page starts at Collection, so nothing is stored (Open Question 1).
3. **A wish line takes the line's finish** (spec 094 decision 4): the type's first by default, carried over as today. A printing that lists no finishes makes a wish with none, which the Wishlist reads as "Any finish", the only wish such a printing can have. The wish has no price and no note, so a merge keeps the ones the wish has (spec 110 decision 1).
4. **A wish has no place,** so with Wishlist chosen no Location field shows. The location chosen before is kept in the address, so switching back to Collection doesn't silently unplace the next cards. With Wishlist it is passed along unread: never validated, and never a reason to refuse a wish line. One that is no longer the account's shows as "No location" back on Collection, as a page link's does today.
5. **What can be wished is what the card page offers** (spec 110 decision 4): a card of a registered collectible, not a token or another kind. Number entry still matches entries of every kind (spec 026 decision 9); with Wishlist, one that can't be wished is refused once the line's printing is known (the only match, or the chosen one). A choice between matches lists them all. Retired printings never match, and number entry already needs the type registered, so the kind is the one reason left.
6. **Undo takes back only what the line added:** the wish's quantity falls by the line's quantity, and the wish is removed when that leaves none. Its price and note are not touched.
7. **A wish line can be undone while its wish still exists, still names the line's printing and finish, and wants at least the line's quantity.** Otherwise it reads "Changed in your wishlist". A wish edited to another printing or finish keeps its identity but is a different want, so the line leaves it alone (Open Question 2).
8. **The list stays one list and stays out of the export.** Collection lines and wish lines share it, its counts and Done. It is working state, "Left out" of the export as today (spec 026 decision 6): what a line added is in the lots or on the wish list. Done deletes the list and returns to the collection, as today. An import apply that writes a lot still ends the whole list, wish lines too (spec 028 decision 7). (Open Question 3).

## User Stories

### Story 1: Choose where the lines go

**As a** collector on the Add by number page
**I want** to choose Wishlist once
**So that** the numbers I type become wishes

**Acceptance criteria:**

- [ ] **AC-1.1** Given a signed-in collector opening Add by number from any of its links When the page renders Then an "Add to" control offers "Collection" and "Wishlist" with Collection chosen, and the set field has focus as before (spec 026 AC-1.1).
- [ ] **AC-1.2** Given the line form with a set, language and finish When the collector chooses Wishlist Then the same set, language and finish are shown, Wishlist is chosen, there is no Location field, the address holds `to=wishlist` and the number field has focus.
- [ ] **AC-1.3** Given Wishlist chosen When the collector adds a line, undoes one, changes the language, uses "Change set" and chooses another set, or reloads Then Wishlist is still chosen.
- [ ] **AC-1.4** Given a place chosen in Location When the collector switches to Wishlist, adds a line and switches back Then Location shows that place.
- [ ] **AC-1.5** Given an address with `to` holding anything but `wishlist` When the page renders Then Collection is chosen.
- [ ] **AC-1.6** Given scripting off When the collector chooses Wishlist, chooses a set, adds a line and undoes it Then each step works through full page loads.
- [ ] **AC-1.7** Given a 360px-wide phone When the page renders with either destination Then it doesn't scroll sideways and, on a coarse pointer, both choices are at least 44px high (the number entry rows of the small controls' touch floor audit gain them).
- [ ] **AC-1.8** Given Wishlist chosen and, in the address, a location that has since been removed When a wish line is submitted Then it is added.

### Story 2: Add lines to the wish list (spec 094 Story 6)

**As a** set completer
**I want** to type a set and its numbers into the wish list
**So that** I don't add each card by hand

**Acceptance criteria:**

- [ ] **AC-2.1** (spec 094 AC-6.1) Given Wishlist chosen, a set and no wishes When the collector adds three numbers Then three wishes exist, each on that printing and finish with the line's quantity and no price or note, no lot is written, and the list shows three lines, each saying "on your wishlist" with its own Undo. `<name>` here and below is the line's name as number entry writes it today.
- [ ] **AC-2.2** Given Wishlist chosen When a line of 2 makes a new wish Then the notice reads "Added 2 × <name> (<SET> · <number>, <finish>) to your wishlist."
- [ ] **AC-2.3** Given a wish for a printing and finish with quantity 2, a price and a note When a line adds 1 of them Then one wish remains with quantity 3 and the same price and note, and the notice ends "You now want 3." (A notice ends so whenever the line's wish wants more than the line added.)
- [ ] **AC-2.4** Given an any-printing wish for the card, or a wish for the printing in another finish or any finish When a line adds the printing in a finish Then those wishes are unchanged and the line has its own wish.
- [ ] **AC-2.5** Given a printing that lists no finishes When a wish line adds it Then the wish names the printing and no finish, and merges with a wish for that printing in any finish.
- [ ] **AC-2.6** Given Wishlist chosen and a number that matches a printing that isn't a card When the line is submitted Then nothing is written, the number field says "<name> isn't a card, so it can't go on your wishlist.", and the line stays as typed. With Collection it is added as before (spec 026 AC-2.14).
- [ ] **AC-2.7** Given a finish the printing doesn't offer, a quantity outside 1 to 9,999, or a number that matches nothing When a wish line is submitted Then nothing is written and the page answers as it does for a collection line (spec 026 AC-4.1 to AC-4.3; an empty number adds nothing and says nothing, AC-4.5).
- [ ] **AC-2.8** Given a wish of 9,998 When a line adds 2 more of it Then nothing is written, no line is listed, and a page alert, as spec 026 AC-4.4's, says "A wish can hold at most 9,999. You already want 9,998."
- [ ] **AC-2.9** Given the same wish line submitted twice with one line key When both requests arrive Then the wish is raised once, the list shows one line and both answers carry the same notice.
- [ ] **AC-2.10** Given two printings match a number with Wishlist chosen When the collector chooses one Then the wish is for the chosen printing.
- [ ] **AC-2.11** Given Collection chosen When a line is added or undone Then no wish is written or changed (spec 110 AC-6.2).

### Story 3: Take a line back

**As a** collector who typed a wrong number
**I want** Undo to remove only what that line added
**So that** the wishes I already had stay

**Acceptance criteria:**

- [ ] **AC-3.1** Given a line of 2 that made its wish When the collector activates its Undo Then the wish is gone, the line leaves the list and the page says "Undid 2 × <name> from your wishlist."
- [ ] **AC-3.2** Given a wish of 2 with a price and a note, and a line that raised it by 1 When the line is undone Then the wish wants 2, with the same price and note, and the page says "Undid 1 × <name> from your wishlist. You now want 2."
- [ ] **AC-3.3** Given two lines that went into one wish When both are undone, in either order Then each takes its own quantity and the wish ends as it was before them.
- [ ] **AC-3.4** Given a wish line whose wish was removed, merged into another by an edit, changed to another printing or finish, or lowered below the line's quantity When the page shows the line Then it keeps its text and reads "Changed in your wishlist" with no Undo, and an undo request for it answers 422, "That wish has changed, so this can't be undone here.", and changes nothing.
- [ ] **AC-3.5** Given a wish line whose wish has since had its quantity raised, or its price or note edited When the line is undone Then the quantity falls by the line's quantity and the price and note stay.
- [ ] **AC-3.6** Given another account's wish line, or a line cleared by Done When this collector requests its Undo Then the answer is 404, "That line is no longer in your list.", and nothing changes.
- [ ] **AC-3.7** Given a list holding collection lines and wish lines When the page shows it Then they are one list, newest first, counted together in "This list: N lines, M cards", with either destination chosen.
- [ ] **AC-3.8** Given a list with wish lines When the collector activates Done Then the list is cleared, the wishes stay and the collector is on their collection page.
- [ ] **AC-3.9** Given lines written before this migration When it runs Then they read as collection lines and can be undone as before (a migration spec; the upgrade seed gains a wish line).
- [ ] **AC-3.10** Given the session can still undo a bulk removal When a wish line is undone Then the bulk removal can still be undone.

## Functional Requirements

### FR-1: The destination

**Must:** follow decisions 1, 2 and 4; read the destination from `to`, on a line's submission too, taking only `wishlist` and reading anything else as Collection; skip the location's check for a wish line.
**Must not:** store the destination, or change what a collection line does.

### FR-2: Adding a wish line

**Must:** add through `Wish.add!` with the line's printing, finish and quantity, and record the line with its wish in the same transaction, at most once per line key; hold decisions 3 and 5.
**Must not:** write a lot; set a price or a note; change `Wish`.

### FR-3: Undo

**Must:** follow decisions 6 and 7, in one transaction, through the signed-in account's wishes.
**Must not:** take more than the line's quantity, undo a line twice, touch another account's lines or wishes, or end the session's bulk Undo for a wish line (only a lot removed does, spec 026 decision 5).

## Design and Contracts

### Data Model

`number_entry_lines` gains, by a migration that only adds:

| Column | Type | Rule |
|---|---|---|
| `destination` | string, not null, default `collection` | `collection` or `wishlist` (model, and the check `number_entry_lines_destination_known`). Existing rows are `collection` |
| `wish_id` | integer, null | The wish a wish line went into. Foreign key to `wishes`, set null on delete; indexed |

A wish line has no `lot_id`; a collection line has no `wish_id` (the model). `catalog_entry_id`, `quantity`, `finish` and `line_key` are as for any line.

### Interface Contracts

| Request | Change |
|---|---|
| `GET /collection/number_entry` | Takes `to`. |
| `POST /collection/number_entry/lines` | Takes `to`; with `wishlist`, adds a wish, 303 back with `to=wishlist`. 422 as today, and for AC-2.6 and AC-2.8 |
| `POST /collection/number_entry/lines/:line_id/undo` | Takes `to` only to come back to the same page. A wish line: 303, 422 (AC-3.4) or 404 (AC-3.6) |

No route is added. No wish id comes from a form.

### For the other wish list issues

- #492 (Got it) needs no hook here. A Got it that removes a wish clears the line's `wish_id`, and its Undo makes a new wish, so the line stays "Changed in your wishlist".
- #490 (import): an apply that writes or removes a wish should end the list as one that writes a lot does, or a line could take back from an imported quantity. That change is #490's.

## Non-Functional Requirements

### Accessibility

- The control is a group named "Add to" whose chosen button is pressed. A wish line's Undo is named "Undo <n> × <name> (<SET> · <number>, <finish>) on your wishlist", so it differs from a collection line's for the same card.

### Performance

- A wish line runs a fixed number of queries whatever the list's length, and showing the list runs the same number for one line as for twenty.

### Security

- Every read and write of lines and wishes goes through `Current.account`; another account's line answers 404 (ADR 0017). Card names are escaped in pages and status messages.

### Reliability

- The wish and its line are written together or not at all.

### Hosted-door rules

Source terms: no new source. Operator: no admin page shows the list or a wish. Collector choices: nothing stored. Cost per account: the list's rows as today, until Done; no background work.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The number matches a printing that isn't a card | 422, the sentence of AC-2.6, line kept |
| The wish would pass 9,999 | 422, the sentence of AC-2.8 |
| Finish, quantity or number refused | As for a collection line (AC-2.7) |
| The line's wish changed | Read "Changed in your wishlist"; an Undo is 422 (AC-3.4) |
| Another account's or a cleared line | 404 (AC-3.6) |
| An import apply writes a lot | The list goes, wish lines too; the wishes stay |
| The printing retires after the wish line | The wish stays (spec 110); the line can still be undone |

## Documents that change

- [`collection-and-lots.md`](../../architecture/collection-and-lots.md): Number entry (the destination, wish lines, their Undo) and The wish list (a third way to add).
- `docs/design-system/components/NumberEntry.md`: the control, the wish line.
- `docs/specs/README.md`, and `CLAUDE.md`'s sentence on Add by number.
- Not this spec: `docs/export-format/README.md` and `data-portability.md` are #490's (Open Question 4).

## Supersedes

- [Spec 094](../094-wish-list/spec.md) decision 2, "Got it is the only thing that lowers it": the Undo of a wish line lowers a wish too, as decision 4's "same per-line Undo" needs.
- [Spec 110](../110-keep-a-wish-list/spec.md) FR-2, "let any route other than these lower or raise a wish": a wish line raises a wish and its Undo lowers it.
- [Spec 026](../026-typed-entry/spec.md) FR-3 ("Add through `Lot.add!`") and FR-4: for a wish line, `Wish.add!` and this spec's Undo.
- [Spec 034](../034-location-in-typed-entry/spec.md) decision 1 and [spec 065](../065-deck-zones-in-pickers/spec.md) AC-4.1, the Location field on every line: not with Wishlist chosen.

## Open Questions

None open. The coordinator ruled all four on 2026-12-24, open to the maintainer's veto before the merge. They are kept as asked; the decisions above are where each ruling takes effect.

1. **How long is the destination remembered?** In the page's address, for the sitting, as recommended (decision 2). Not stored on the list.
2. **A wish edited to another printing or finish after the line:** the line reads "Changed in your wishlist", with no Undo, as recommended (decision 7).
3. **Done with Wishlist chosen** returns to the collection, as today, as recommended (decision 8).
4. **The export format document's reason text** for `number_entries` and `number_entry_lines` ("What it adds is already in the lots."): left to #490, which adds the wish list to the two rows and ends the list on an apply that writes or removes a wish.

## Out of Scope (Future Considerations)

- "Any printing" from a number; a link from the Wishlist to Add by number; returning to the Wishlist after Done.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | First draft from #494, spec 094 and spec 110; review round 1 (Fable: 0 blocking, 1 major, minors and nits) folded in; approved at Gate A with the rulings on Open Questions 1 to 4 |
