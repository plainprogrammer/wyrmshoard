# Feature 113: Design System: Households

**Type:** architectural
**Status:** Draft
**Version:** 0.2.0
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md) (every user has a household), the [households design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md) (decisions 9 to 16), [spec 105](../105-wish-list-design-system/spec.md) (the pattern this spec follows: documents, CSS, previews and a browser proof before any view; and the six-link header)
**Branch:** `113-households-design-system`
**Issue:** [#379](https://github.com/plainprogrammer/wyrmshoard/issues/379), households lane; [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381) to [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389) build from it

---

## Problem Statement

The households lane (#381 to #389) puts a second collection in front of a collector and lets copies move between the two. A write in the wrong collection shows a private card to the family or takes one away from the person who owns it, so the pages have to say which collection they work in, in the same way everywhere, and name the two collections and the people in the same words. The design system has none of it: no switch, no household page, no way to move copies across, no words. Each households issue would invent its own, and the first invention would become the pattern.

This spec draws them with the real CSS before any view exists: component documents, the CSS they need, previews of each screen at 1280px and 390px in both themes, the voice rules, and a browser proof. It builds no household behaviour and changes no view, route, model, query, export or migration.

> **Terms.** *Own collection*: the signed-in member's personal account. *Household collection*: the household's shared account (design decision 9; ADR 0030; #384 makes it). *Households show*: the state in which the app tells the two apart (decision 3).

## Goals

- The collection switch, the household page with its confirmations and refusals, and the moves between collections are documented in `docs/design-system/components/` with the markup an agent copies and the rules it keeps.
- Every page's way of saying which collection it shows is one rule, and every name for a household, its people and its two collections is in the README once.
- A household of one is defined exactly: what it shows, and what it doesn't.
- The CSS is in `wyrms_hoard/additions.css`, in tokens and `c-*` classes, under a heading of its own, and proved in a browser at phone and wide widths in both themes.

## Non-Goals

- Any household behaviour: no view, helper, route, controller, model, table, migration, query or export change. The live header, More page and account menu do not change.
- Borrowing (#388): how a borrowed copy shows is its spec's, and #379 doesn't name it.
- The admin users page's columns (#389). Only the word it uses is settled here (decision 9).
- Plans, limits, billing or anything of the hosted lane.
- Questions the households specs own and this one only draws a place for: an invitation code's format and lifetime (#381), whether a code can create a user (#381), Undo and batch size for bulk moves (#386), who edits the household collection (#384), what the household export holds (#384).
- A token change, a new ADR and a new icon file.

## Users and Context

**Primary users:** the agents and maintainers building #381 to #389.
**Secondary users:** the family on the maintainer's instance, who see these screens once the lane ships.
**Usage context:** read before writing a households view; the previews are compared with the built page.
**User mental model:** "my cards" and "our cards". A household is the people; the household collection is what they keep together.

## Decisions

The maintainer ruled seven choices on 2026-12-24, each as recommended with the [mock-ups](mockups/README.md); a decision that carries one says "ruled". The others are this spec's design calls, for the reviews and Gate A.

1. **The switch is a bar under the header (ruled, choice 1).** `div.c-scope`, after the app header and before `main`, holding one two-way control (`c-seg`) with the buttons "My collection" and "Household collection", the pressed one the collection shown. It is the same markup at every width: full width with two equal-height buttons below 640px, compact and left-aligned from 640px, where the household's name and "Changes here are seen by everyone in it." follow it in the household collection. In the household collection the bar's ground is `brand-tint` and its household button carries Lucide's house icon; words and the pressed state say it too, so colour is never the only signal. The bar is not sticky and is not part of the permanent header. A header button was drawn and rejected: with the six-link header it overflows by 112px at 640px and 105px at 795px.
2. **Which pages carry the bar.** Every signed-in page that reads or writes the working collection (the design's decision 14): the collection and its bulk mode, the card page and printings, search, Decks and a deck, Locations, number entry, import, export's pages, Currency, the Wishlist, and every form and confirmation reached from them. Not the More page, the household page, admin pages, sign-in, sign-up, licences, or a visitor's pages. A focused page has no header and so no bar: it names the collection in its own top bar (the scanner's "Adding to" value begins "Household" or "My collection", and its destination sheet has a read-only Collection line).
3. **When households show (ruled, choices 3 and 6).** Households show when the household has a household collection and either the household has two or more members or that collection holds at least one copy. Otherwise nothing tells the two apart: no bar, no move action, no household name, no role, no changed title. A collector whose households don't show still has one "Household" item, in the account menu (wide) and in More (phone), whose page offers only creating an invitation code and entering one.
4. **Switching.** The choice is the session's and never a URL parameter naming an account (#384), so it is a form with a button, the one piece of page state that isn't in the URL; the README's Mobile and Hotwire rule says so. The switch keeps the collector on a page that means the same in both collections (the collection, Decks, Locations, the Wishlist, search, a card page) and otherwise goes to the section's index: a deck, a lot's forms, bulk mode and number entry belong to one collection.
5. **The words (ruled, choice 2 for the two collections' names).** The README gains a Households section, the one home of them:

   | Thing | Words | Never |
   |---|---|---|
   | The group | "household"; its stored name as a title ("Ada's household") | family, group, team |
   | A person in it | "member", tag "Member" | user |
   | The role that manages it | "manager", tag "Manager" | admin, owner |
   | Own collection | "My collection" in a title or the switch; "your collection" in a sentence | personal, private collection (as a name) |
   | The household's | "Household collection" in a title or the switch; "the household collection" in a sentence | shared collection, house |
   | Moving copies or a deck across | "Move to household collection…", "Move to my collection…" | transfer, share, give |
   | Joining and leaving | "invitation code", "Join household", "Leave household", "Remove", "Make manager", "Stop being a manager" | invite link, kick, hand over |

   The one short form is the bulk bar's "Move to household…". Every confirmation and result line of a write in the household collection, or across the two, names the collection, because the bar scrolls away.
6. **The household page (ruled, choices 3 and 4).** One page, reached from the account menu and More, never from the main navigation. When households show: the household's name as the title (it wraps, up to 100 characters), a stats line ("3 members · 312 copies in the household collection"), "Rename" (manager only: a one-field `Form`; no households issue's outcome names renaming, and spec 090 decision 2 leaves it to a later page, so the issue that builds this page decides whether it ships it), Members (a `c-list`: name, "(you)", the role tag, and for a manager a row menu), Invitation code (manager only: the code large in mono with its expiry and "Withdraw code", or "Create an invitation code"), and Leave ("You keep your own collection." and "Leave household"). Members are listed by name; no email address is on the page. Otherwise: the title "Household", one sentence on what a household is, "Invite someone" and "Join a household".
7. **Roles (ruled, choice 4).** A household may have several managers. A manager's menu on a member holds "Make manager" and "Remove from household"; on another manager, "Remove from household" (whether that is allowed is #382's; a manager is never demoted by someone else, #383 "gives up the role"); on their own row, "Stop being a manager" when another manager exists.
8. **Confirmations and refusals are `ConfirmPage`s.** Leave and Remove are destructive and take `c-btn--danger`; Make manager, Stop being a manager, Join and moving a deck are not, and take the primary button (`ConfirmPage.md` says so). Each states what the person keeps, what they lose sight of, and exact counts. A refusal page has no action that does what was refused: the only manager leaving; joining another household while your household collection holds copies; a deck whose name or whose destination's 500 places and decks refuse it.
9. **The admin users page's "Member" (ruled, choice 7).** It means a user without the admin flag (spec 015). When #389 adds households to that page, it says "User" for that, and "Member" and "Manager" mean the household role everywhere. This spec changes only `AdminUsers.md`'s note.
10. **Moving copies (ruled, choice 5).** A separate action beside Move copies, on a lot's row menu: "Move to household collection…" from your own, "Move to my collection…" from the household's. Its page is a `Form` in Move copies' shape: the heading names the card and the destination, the stats line the lot and its source collection, then Copies and "Place in the household collection" (or "Place in your collection"), the grouped picker of spec 057 over the destination's own places and deck zones only, "No location" first and chosen. A destination with no places still moves, to "No location". The primary button is "Move to household" or "Move to my collection". The result is a `StatusMessage` on the card page of the collection you are in: "Moved 2 × Sol Ring (C21 · 263) to the household collection, Shelf box. 1 still in your collection." (the second sentence only when copies remain). No Undo is drawn: #386 decides it for bulk moves and #385 for one lot.
11. **Bulk and deck moves.** Bulk mode's bar and menu gain "Move to household…" (or "Move to my collection…") after "Move to…", opening the same page over the selection, titled with the exact count. A deck's "…" menu gains "Move to household collection…" (or "…my collection…"), which opens a confirmation naming its copies and proxies; it moves whole and needs no place. Only your own and the household collection are ever offered; another member's never is.
12. **The CSS** is one block in `additions.css`, "Households (spec 113)", before the reduced-motion block: the bar (`c-scope`, `c-scope--household`, `c-scope__note`), the household page (`c-household` on `main`, `c-members`, `c-code`). Everything else reuses `c-seg`, `c-list`, `c-tag`, `c-menu`, `c-form`, `c-confirm` and `c-status__message` unchanged.

## User Stories

### Story 1: Every page says which collection it shows

**As an** agent building #384 **I want** the switch and its rules **so that** every page tells the collector where a write will land.

- [ ] **AC-1.1** Given `CollectionSwitch.md` When read Then it gives the markup for both states, decisions 1 to 4 (where it sits, which pages carry it, when households show, where switching lands, the focused page's form) and links its preview.
- [ ] **AC-1.2** Given the bar's markup in a real page When the viewport is 360px with a classic scrollbar (a 313px content width inside the bar's padding), 390px, 640px and 1280px Then both buttons read in full on one line each, neither is clipped, and the page does not scroll sideways.
- [ ] **AC-1.3** Given the bar in each state in each theme When its computed styles are read Then the ground is `surface-raised` in your own collection and `brand-tint` in the household's, the pressed button is `brand` with `on-brand` text, and each button shows the `focus` ring when focused from the keyboard.
- [ ] **AC-1.4** Given the preview When opened at 1280px and in a 390px frame, in both themes Then it shows both states, and a household of one's page with no bar.

### Story 2: The household page

**As an** agent building #381 to #383 **I want** the page, its states and its confirmations **so that** joining, leaving, removing and roles look and read the same.

- [ ] **AC-2.1** Given `HouseholdPage.md` When read Then it gives the markup and words of the manager's, member's and household-of-one's pages (decisions 3, 6 and 7), and of every confirmation, refusal and result line of decision 8 (the table in the document), and names which issue builds each part.
- [ ] **AC-2.2** Given the preview When opened at 1280px and in a 390px frame, in both themes Then the three pages, the confirmations and the refusals are drawn as parts, with no sideways scroll.
- [ ] **AC-2.3** Given a 100-character household name and member name with no space, and the code When drawn at a 313px content width Then each stays inside its container, breaking inside the word.
- [ ] **AC-2.4** Given `ConfirmPage.md` When read Then it says a change that needs confirming but destroys nothing takes the primary button.

### Story 3: Moving between collections

**As an** agent building #385 to #387 **I want** the move pattern **so that** one card, a selection and a deck move the same way.

- [ ] **AC-3.1** Given `MoveBetweenCollections.md` When read Then it gives the row menu item, the move page, the bulk bar's button and page, the deck's menu item and confirmation, the refusals and the result lines (decisions 10 and 11), for both directions.
- [ ] **AC-3.2** Given the preview When opened at 1280px and in a 390px frame, in both themes Then each of those is drawn, with no sideways scroll.
- [ ] **AC-3.3** Given a result line naming a 60-character place with no space When drawn at a 313px content width Then it stays inside the status message.

### Story 4: One voice

**As a** collector (later) **I want** one name for each thing **so that** I never wonder which collection a sentence means.

- [ ] **AC-4.1** Given the README When read Then its Households section holds decision 5's table and the rule that writes name the collection, its Navigation section says the "Household" item is in the account menu and More and the switch is under the header, and its Mobile and Hotwire section names the switch as the one page state kept in the session.
- [ ] **AC-4.2** Given the four documents and the previews of this spec When read Then they use no word of the table's "Never" column as a name.
- [ ] **AC-4.3** Given `MorePage.md` and its preview, `AppHeader.md`, `AdminUsers.md`, `Scanner.md`, `BulkForm.md`, `DeckPage.md` and `ItemPage.md` When read Then each says in a line or two what households add to it, and names the issue that builds it.

### Story 5: The proof

**As the** maintainer **I want** the screens seen in both themes at both widths **so that** the design is judged before it is built.

- [ ] **AC-5.1** Given `verification.md` When read Then it holds screenshots, light and dark, of every new preview at 1280px and 390px, and the changed More preview.
- [ ] **AC-5.2** Given `additions.css` When `spec/design_system_files_spec.rb` reads it Then the block "Households (spec 113)" is found once, holds no colour literal, no font but a token's and no `!important`, and sits before the reduced-motion block, which stays last.
- [ ] **AC-5.3** Given the branch When its diff against the merge base is read for `app/views app/helpers app/controllers app/models app/javascript config db lib` under `app/` Then it is empty.

## Functional Requirements

### FR-1: The documents and previews

**Must:** add `components/CollectionSwitch.md`, `HouseholdPage.md`, `MoveBetweenCollections.md` and their previews (`CollectionSwitch.html`, `HouseholdPage.html`, `HouseholdPagePhone.html`, `MoveBetweenCollections.html`, `MoveBetweenCollectionsPhone.html`); change the documents of AC-4.3, `ConfirmPage.md` and the README (Navigation, a Households section, Mobile and Hotwire, Components, App additions, Iconography: the house icon); add the Household row to `MorePage.html`; use sample names only and say so.
**Must not:** edit a shipped spec; name a collectible outside a labelled sample; add RSpec over prose (`.claude/rules/testing.md`).

### FR-2: The CSS

**Must:** be decision 12's one block, in tokens; answer the viewport at 640px for the bar (it is part of the shell) and leave the 44px touch floor to the existing `c-seg` rule.
**Must not:** change a rule of the export's or of another spec's block, or add a class where an existing component serves.

### FR-3: The browser proof

**Must:** a system spec, `spec/system/design_system_households_spec.rb`, that injects the markup into a real page and measures AC-1.2, AC-1.3, AC-2.3 and AC-3.3 with `DesignSystemProbe`, each measure with a case that shows it can fail.
**Must not:** need a household route or view.

## Design and Contracts

No data model, route or interface changes. The contracts for later issues are the markup in the three documents. `CollectionSwitch.md` states what #384 must hold: the form posts the choice of kind, never an account id.

## Non-Functional Requirements

### Accessibility

Token colours only (4.5:1 in both themes); the collection is said in words and by the pressed state, not by colour; the control is a `role="group"` named "Collection"; every control takes the `focus` ring and, on a coarse pointer, the 44px floor from existing rules.

### Hosted door

The spec adds no collector-owned data, no per-account state and no admin view. Cost per account: none.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A removed member is working in the household collection | Their next page is their own collection with the alert "You're no longer in Ada's household. You're working in your own collection." (`HouseholdPage.md`, #382) |
| A deck moves to a collection that has its name | The refusal page of decision 8; nothing moves |
| A household collection with no copies and one member | Households don't show (decision 3) |
| A 100-character name | Wraps inside the word (AC-2.3) |

## Rulings

The maintainer, 2026-12-24, on the [mock-ups](mockups/README.md): all seven as recommended.

| Choice | Ruling | Over | Decision here |
|---|---|---|---|
| 1. The switch | A bar under the header with "My collection" and "Household collection" | A header button; a line in the menus | 1, 2, 4 |
| 2. The names | "My collection" and "Household collection" | "Shared collection"; the household's name | 5 |
| 3. A household of one | A "Household" item in the account menu and More | A code entered from a link only | 3, 6 |
| 4. Managers | Several; "Make manager" and "Stop being a manager" | Exactly one, with a hand-over | 7 |
| 5. Moving | A separate "Move to household collection…" action and page | A collection choice inside Move copies | 10, 11 |
| 6. Back to one member | The switch and labels stay until the household collection holds no copies | They go at once | 3 |
| 7. "Member" on the admin users page | The admin page says "User" when #389 changes it | Both say "Member" | 9 |

## Issues the rulings change

For the coordinator to update after the merge.

| Issue | Change |
|---|---|
| [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383) | No single hand-over: a household has several managers, and the outcome is a role toggle, "Make manager" and "Stop being a manager", with the last manager unable to stop (ruling 4 answers its open question) |
| [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389) | Adds: the admin users page's "Member" (a user without the admin flag) becomes "User" (ruling 7) |
| [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381) | Adds: the "Household" item in the account menu and More, and the household of one's page (ruling 3) |
| [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384) | Adds: the switch is a bar under the header (ruling 1); it shows while the household collection holds copies even with one member (ruling 6) |
| [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382) | A household of one whose household collection holds copies still shows it, so the copies can be moved or removed (ruling 6) |

## Out of Scope (Future Considerations)

- Borrowed copies (#388), one view across a household's collections, a read-only member.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.2.0 | 2026-12-24 | The maintainer ruled all seven choices as recommended; the pending marks are cleared, and the rulings and the issues they change are listed |
| 0.1.0 | 2026-12-24 | First draft from #379, the households design and spec 090; decisions on the recommendations put to the maintainer |
