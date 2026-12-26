# Feature 157: A measured capture is filed under the card the page named

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (two review rounds)
**Version:** 1.0.1
**Created:** 2026-12-26
**Branch:** `157-measurement-retake-right-card`
**Issue:** [#419](https://github.com/plainprogrammer/wyrmshoard/issues/419)
**Area docs that change:** [scanner](../../architecture/scanner.md); the [design system](../../design-system/components/Scanner.md)'s Scanner page
**Plan:** retired in `fcdeac8b2ecacb53ffd2a84e04b41c53c1fe90d0`; read it with `git show fcdeac8b2ecacb53ffd2a84e04b41c53c1fe90d0^:./docs/specs/157-measurement-retake-right-card/plan.md`
**Frozen:** the current rules are in [`scanner.md`](../../architecture/scanner.md) (whole spec); see the [specs index](../README.md)

## Problem

In the scanner's measurement mode (development only) a capture can be filed under a card the collector isn't holding. The page moves to the next pending row after each capture, so "Scan again" and a second shot of the same card files it as the next card's measured capture. With every row captured, the select falls back to the first row. The row is also read when the reading finishes, not at the shutter. In spec 082's sitting, 3 such retakes shifted 26 of 40 rows and 26 later captures were filed under C001.

## Decisions

Rulings of the maintainer, 2026-12-26 (put by this work, confirmed through the coordinator):

1. **All three of #419's proposals:** a Retake button beside the main button, a top-bar button naming the row the next capture goes to, and no default row once none is pending.
2. **The words.** The top-bar button reads "Next: ‹file› · ‹captured› of ‹rows› · ‹framing›". The page names a row by its manifest `file`; the expected card's name stays in the run sheet.
3. **Retake arms, it doesn't shoot.** A tap makes the row last captured the target of one capture and returns to the camera.
4. **The collector's scanner is unchanged,** and so is the script it shares with measurement mode.

Rulings of the coordinator, 2026-12-26, open to the maintainer's veto:

5. **Retake is disabled while a card is being read.**
6. **Stores are sent one at a time,** in shutter order.
7. **One failed capture is held** for "Store again".
8. **A Skip drops an armed row,** and any other choice.
9. **A capture with no card chosen is discarded,** not held.

Words used below. The **target** is the row the next capture is filed under. A row is **pending** while it has no capture and isn't skipped. A **store** is the request that files one capture; it is **unanswered** from the moment the reading is done until its request ends, answered or failed. The **default** target is the first row in the manifest's order that is pending and has no unanswered store. The **shutter** is a tap on the main button while it reads "Capture", or a photo picked. A **choice** is a row picked in the sheet's select or armed by Retake.

## Acceptance Criteria

### Story 1: the page names the target before the shutter

- [ ] **AC-1.1** Given a row is pending and no choice stands When measurement mode is shown Then the top-bar button reads "Next: ‹default file› · ‹captured› of ‹rows› · ‹framing›" and the sheet's "Card to capture" select holds that row
- [ ] **AC-1.2** Given measurement mode When the collector chooses a row in the sheet's select Then the top-bar button names that row at once, and the choice stands, also when the panel is redrawn, until a capture taken after it is read or a row is skipped
- [ ] **AC-1.3** Given a capture was just read and its store is unanswered, with no choice made during the read When its result shows Then the top-bar button already names the default (which leaves that row out), or reads "All done" with none, and the Retake button names that row
- [ ] **AC-1.4** Given no row is pending and no choice stands When measurement mode is shown Then the top-bar button reads "All done · ‹captured› of ‹rows› · ‹framing›" and the select holds "Choose a card", an option a collector can't pick
- [ ] **AC-1.5** Given a window 360px wide, measurement mode and the torch button shown When a target with a file of up to 13 characters is named Then the top-bar button shows "Next: ‹file›" uncut (the count and framing give way first), the main button's words are uncut, the Retake button is at least 44px wide with "Retake ‹file›" in full as its accessible name (its shown file may end in an ellipsis), and the stage is the size of the scanner page's

### Story 2: Retake

- [ ] **AC-2.1** Given the framing's run holds no capture and no store is unanswered When measurement mode is shown Then no Retake button shows
- [ ] **AC-2.2** Given the run holds a capture When measurement mode is shown, after a stored capture, after a Skip or after a reload Then a button reading "Retake ‹file›" shows in the bottom bar beside the main button, naming the row of the capture last read while its store is unanswered, else the row whose stored capture is the latest
- [ ] **AC-2.3** Given a result shows When the collector taps "Retake ‹file›" Then the result closes as "Scan again" closes it, nothing is captured or sent, and the top-bar button reads "Next: ‹file› · …"
- [ ] **AC-2.4** Given Retake has armed a row When the next capture is taken and read Then it is stored under that row (as a retake when the row already holds a capture) and the target returns to the default
- [ ] **AC-2.5** Given a shutter whose reading hasn't ended When the collector looks at the Retake button Then it is disabled, until the reading ends

### Story 3: the capture goes where the shutter pointed

- [ ] **AC-3.1** Given the target is row R at the shutter When the collector chooses another row in the select while the card is being read Then that capture is stored under R, and the choice stands for the next one
- [ ] **AC-3.2** Given a shutter whose reading fails ("The card couldn't be read…") When the failure shows Then nothing is stored, the target and any choice are what they were at the shutter, and a choice made during the reading stands
- [ ] **AC-3.3** Given the select holds "Choose a card" at the shutter When the capture is read Then no capture request is made, the scanner shows its answer as for any capture, and the sheet says "No card is chosen, so this capture wasn't stored. Choose one in Measured run."; when the answer opened a pane, the pane says it too (the note never opens one)
- [ ] **AC-3.4** Given a store is unanswered When another capture is read Then its store is sent only after the earlier request has ended, so stores reach the server one at a time, in shutter order, and a failed one holds nothing back
- [ ] **AC-3.5** Given a capture for row R whose store fails (the request fails, or is answered with an error other than 422) When the failure shows Then R isn't counted as captured, it is the default again when pending, the Retake button names the latest stored capture, and "Store again" stores that capture under R whatever the target is by then; it stays offered across a Skip and a redraw until the capture is stored, or a capture read after the failure starts its store. One failed capture is held, the latest to fail; "Store again" sends it in the same queue
- [ ] **AC-3.6** Given a store answered with a refusal (422) When the answer shows Then nothing is offered to store again, and the target and the Retake button follow the run as the server has it

### Story 4: nothing a collector sees changes

- [ ] **AC-4.1** Given the scanner page (`/scanner`), with measurement mode on or off When it is rendered Then `main.c-scan`'s `data-controller` and `data-action` name no `measurement`, and the page has no `data-measurement-*` attribute, no element whose id starts `measurement` and no Retake button
- [ ] **AC-4.2** Given this change When its diff is read Then every file of `app/javascript/` but `controllers/measurement_controller.js` is unchanged, and every new style rule matches only measurement mode's own classes

## Contracts

- **Where the target is decided:** in the page. The captures route, its parameters and its statuses are unchanged; no new route or parameter. A capture is attributed to a manifest row, never to anything read (spec 007 AC-5.2's rule).
- **An answer** is the app's Turbo Stream. A page of any other type, at any status, is a failed store (AC-3.5), not a refusal (AC-3.6).
- **The latest capture:** `Scanner::MeasurementRun` gains a query for the row with the latest capture of the run (nil with none), comparing `captured_at` as times (a tie goes to the later manifest row). `captured_at` gains milliseconds and stays ISO 8601 UTC; older records have whole seconds.
- **Redraws:** the turbo streams of a stored capture, a refused one and a Skip redraw the panel, the top-bar button and the Retake button. The Retake button is always in measurement mode's markup, hidden when there is nothing to name. The page puts its target and the Retake button's row back into the redrawn select and buttons before they paint. A row whose store the page saw answered as stored is never pending to it again, so a redraw that crossed it (a Skip's) can't bring it back.
- **The server's words may lag:** the count, the sheet's hint and its Skip button are the server's and catch up when the store is answered. The hint reads "Next pending: ‹file›, expected ‹card›." so it can't contradict a choice.
- **Skip:** "Skip ‹file›" skips the pending row it names and drops any choice, an armed Retake too. A Skip during a reading doesn't move the target fixed at the shutter.
- **First and later captures** are unchanged: a row's first capture is the measured one, later ones are retakes, however they were armed (spec 007 AC-5.4).
- **The photo replay** (`script/scanner/photo_run.rb`) runs unchanged, so these stay: `#measurement_panel`, replaced by a stored capture's answer; its `select[name=file]`; the `status` and `retry` elements inside it; `.c-empty` inside it when no row is pending; a notice starting "Stored ‹file›". A picked photo takes the target at the pick.

## Supersedes

- Spec 007 AC-5.2 in part: before a capture the page names the target, which may be a chosen row or none, not only the next manifest row.
- Spec 007 AC-5.3 in part: a capture taken with no card chosen is not stored.
- Spec 082 AC-7.1 and decision 5 in part: the top-bar button's words; and decision 8 in part: measurement mode's bottom bar holds a Retake button too.

## Out of Scope

- Checking that the card read is the card named, or naming the expected card outside the run sheet.
- Repairing a run whose captures were filed under the wrong rows.
- Changing which capture of a row is scored.
- Holding a capture taken with no card chosen, or more than one failed capture.
- Two tabs or devices capturing into one run at once.

## Changelog

- 1.0.1 (2026-12-26, PATCH, implementation review): only the app's Turbo Stream answers a store, so a CSRF error page at 422 is a failed store and not a refusal.
