# Feature 113: Design System: Households

**Type:** architectural
**Status:** Draft
**Version:** 0.3.0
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
- Every page's way of saying which collection it shows is one rule, and every name and every household sentence is written down once.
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

The maintainer ruled seven choices on 2026-12-24, each as recommended with the [mock-ups](mockups/README.md); a decision that carries one says "ruled". A point marked **(pending Q*n*)** follows the recommendation now with the maintainer (Open Questions). The others are this spec's design calls, for the reviews and Gate A.

1. **The switch is a bar under the header (ruled, choice 1).** `div.c-scope`, after the app header and before the status line (`div#status`) and `main`, holding one form with a two-way control (`c-seg`): "My collection" and "Household collection", the pressed one the collection shown. Below 640px (viewport) the control is full width; from 640px it is compact and left-aligned, and in the household collection the household's name and "Changes here are seen by everyone in it." follow it. In the household collection the bar's ground is `brand-tint` and its household button carries the house icon (decision 13); words and the pressed state say it too, so colour is never the only signal. The bar is not sticky and is not part of the permanent header. A header button was drawn and rejected: with the six-link header it overflows by 112px at 640px and 105px at 795px. A new session starts in the own collection.
2. **Which pages carry the bar.** Every signed-in page that reads or writes the working collection (the design's decision 14): the collection and its bulk mode, the card page and printings, search, Decks and a deck, Locations, number entry, import and its preview, Currency, the Wishlist, **the More page** (its links act on the collection; the account menu's export, import and currency items act on the collection the page's bar shows), and every form and confirmation reached from them. Not the household page, admin pages, sign-in, sign-up, licences, or a visitor's pages. A focused page has no header and so no bar: it names the collection in its own top bar. The scanner's "Adding to" value is "Household · Atraxa › Main · NM" or "My collection · Blue binder · NM" (the collection first, so the ellipsis cuts the place and condition last), and its destination sheet has a read-only Collection line. Export is a download, not a page: the file is of the collection the bar showed.
3. **When households show (ruled, choices 3 and 6).** Households show when the household has a household collection and either the household has two or more members or that collection holds something: a copy, a deck (with or without proxies), a place or a wish **(pending Q2; copies only if ruled (b) or (c))**. Otherwise nothing tells the two apart: no bar, no move action, no household name, no role, no changed wording. A collector whose households don't show still has one "Household" item, last but one in the account menu (before "Export collection") and in More after Wishlist, before Currency, whose page offers only creating an invitation code and entering one.
4. **Switching.** The choice is the session's and never a parameter naming an account (#384): a `form` whose two submit buttons post the kind, `personal` or `shared`. Like the view switch's saved preference and the bulk selection it is page state that isn't in the URL, and the README's Mobile and Hotwire rule says so. Where it lands:

   | From | Lands on | Carries |
   |---|---|---|
   | The collection (grid, table, bulk) | The collection, same view; bulk mode ends | `q`, `sort`, `dir`, `view`; drops `location`, `page`, the selection |
   | Decks, a deck, a deck's forms | Decks | nothing |
   | Locations and its forms | Locations | nothing |
   | The Wishlist and its forms | The Wishlist | the name filter and sort; drops `page` |
   | Search, a card page, printings | The same page | its own params; `from` kept |
   | A lot's edit, move and removal forms | That card's page | nothing |
   | Number entry, import, Currency | The same page, empty | nothing |
   | More | More | nothing |
5. **Forms drawn in one collection (pending Q4).** Every form that writes, and every confirmation's button, carries the kind it was drawn for (never an account id). If the session works in the other one when it is sent, nothing is written and the page answers with the alert "Nothing was changed. This page was for the household collection, and you're now in your collection." (or the reverse). `CollectionSwitch.md` states it for #384.
6. **The household page (ruled, choices 3 and 4).** One page, reached from the account menu and More, never from the main navigation, with the class `c-household` on `main`, as do the Rename page and every confirmation and refusal of this spec (their headings hold names of up to 100 characters). Its sections are `c-section` with `c-section__title`. It has four states:
   - **A household of one, households not showing.** Title "Household"; "You have a private collection. In a household, each person keeps one, and everyone shares one more."; "Invite someone" ("Create a code and pass it on yourself.", "Create an invitation code"), and "Join a household" (the code field, "Join"). Once a code exists, "Invite someone" shows it in `c-code`, its expiry and "Withdraw code"; still no household name.
   - **One member, households showing** (the household collection holds something). Title the household's name; Members (the one row, no menu), Invitation code, "Join a household" (which leads to the refusal of decision 8); no Leave section.
   - **Two or more members, a manager.** Title the household's name (it wraps), stats "3 members · 312 copies in the household collection", "Rename" (a one-field `Form`, `lots/_form`'s shape; errors "Enter a name." and "A name can be at most 100 characters."; no households issue names renaming, and spec 090 decision 2 leaves it to a later page, so the issue that builds the page says whether it ships it), Members, Invitation code (the code with its expiry and "Withdraw code", or "Create an invitation code"), and Leave ("You keep your own collection." and "Leave household").
   - **Two or more members, a plain member.** The same without Rename, the row menus and the invitation code.

   A member row is the name, "(you)", the role's `c-tag` ("Manager" or "Member"), a muted "joined 12 December 2026" (two members with one name are told apart by it), and for a manager a menu; no email address is on any household page. A code is shown as #381 makes it; the pattern holds up to 32 characters, breaking inside the word.
7. **Roles (ruled, choice 4).** A household may have several managers. A manager's menu on a member holds "Make manager" and "Remove from household"; on another manager, "Remove from household" (whether that is allowed is #382's; a manager is never demoted by someone else, #383 "gives up the role"); on their own row, "Stop being a manager" when another manager exists.
8. **Every confirmation, refusal and result line.** Confirmations and refusals are `ConfirmPage`s. Leave and Remove are destructive and take `c-btn--danger`; the others take the primary button, and `ConfirmPage.md` gains that rule. No page shown to one person states a figure or a name from another member's own collection: counts are of the household collection or of the reader's own.

   | Confirmation | Heading | Sentence | Buttons |
   |---|---|---|---|
   | Leave | Leave Ada's household? | You keep your own collection, 1,204 copies. You will no longer see or change the household collection, 312 copies, which stays with the household. | Leave household (danger), Cancel |
   | Remove | Remove Sam from Ada's household? | Sam keeps their own collection. Sam will no longer see or change the household collection, and nothing in it changes. Sam joined 12 December 2026. | Remove Sam (danger), Cancel |
   | Make manager | Make Sam a manager? | A manager can create invitation codes, remove members, make other members managers and rename the household. You stay a manager. | Make Sam a manager, Cancel |
   | Stop being a manager | Stop being a manager? | You stay in the household as a member. The other managers can still manage it. | Stop being a manager, Cancel |
   | Join | Join Ada's household? | Your collection comes with you and stays private. You will see and change the household collection with its members. | Join household, Cancel |
   | Move a deck | Move Goblins to the household collection? | It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there. (Into your own: "Only you can see it there.") | Move deck, Cancel |

   The Join confirmation shows the household's name and nothing else of it.

   | Refusal | Heading | Sentence | Action |
   |---|---|---|---|
   | The only manager leaving | You're the only manager | Make another member a manager before you leave. | Back to the household |
   | Joining while your household collection holds something | The household collection isn't empty | It still holds 312 copies, 2 decks and 1 place. Move or remove them before you join another household. (Only what it holds is listed.) | Show the household collection (a switch form), Back |
   | Deck name taken | Goblins can't move yet | The household collection already has a place or a deck named "Goblins". Rename one of them, then move the deck. | Back to Goblins |
   | The 500 limit | Goblins can't move yet | The household collection already has 500 places and decks. Remove one, then move the deck. | Back to Goblins |

   Field errors: under the invitation code, "That code isn't valid. Ask for a new one." (unknown, expired and withdrawn read the same) and "That code is for your own household."; under Copies on a move, "Choose from 1 to N copies." and "One lot can hold at most 9,999 copies." (at the destination). A bulk move that would pass 9,999 moves nothing and answers with the existing over-cap sentence, "Nothing moved." first; a selection already gone answers as bulk Move to… does.

   | Result (`StatusMessage`) | Words |
   |---|---|
   | Code made, withdrawn | Created an invitation code. / Withdrew the invitation code. |
   | Renamed, joined, left | Renamed the household to Ada's place. / You joined Ada's household. / You left Ada's household. (and, if you were in the household collection, "You're now in your collection.") |
   | Removed, roles | Removed Sam from the household. / Sam is now a manager. / You're no longer a manager. |
   | A removed member's next page (alert, wherever they were) | You're no longer in Ada's household. (and "You're now in your collection." if they were in the household collection) |
   | Households stop showing while you are in the household collection | The household collection is empty, so you're now in your collection. |
   | A lot moved | Moved 2 × Sol Ring (C21 · 263) to the household collection, Shelf box. 1 still in your collection. (No place: the comma part goes. The second sentence only when copies remain.) |
   | A selection moved | Moved 12 items to the household collection. |
   | A deck moved | Moved Goblins to the household collection. |

   A result lands on the page of the collection you are in: a move leaves you where you were.
9. **The words (ruled, choice 2 for the two collections' names).** The README gains a Households section, their one home:

   | Thing | Words | Not as a name for it |
   |---|---|---|
   | The group | "household"; its stored name as a title ("Ada's household") | family, group, team |
   | A person in it | "member", tag "Member" | user (which the admin pages keep for an account holder) |
   | The role that manages it | "manager", tag "Manager" | admin, owner |
   | Own collection | "My collection" in a title or the switch; "your collection" in a sentence | personal or private collection ("private" may describe it) |
   | The household's | "Household collection" in a title or the switch; "the household collection" in a sentence | shared collection |
   | Moving copies or a deck across | "Move to household collection…", "Move to my collection…" | transfer, share, give |
   | Joining and leaving | "invitation code", "Join household", "Leave household", "Remove", "Make manager", "Stop being a manager" | invite link, kick, hand over |

   The short forms are only these: the bulk bar's and the move button's "Move to household", the scanner's "Household", and the "Household" menu item. **Inside the household collection (pending Q1)** headings and sentences name it and never say "your": "Household copies", "The household collection doesn't have this card yet.", "Search the household collection", "This removes the location from the household collection's list."; the labels Owned, In decks and Free to use stay. Every confirmation and result line of a write in the household collection, or across the two, names the collection, because the bar scrolls away. A page's `<title>` in the household collection ends " · Household" before " · Wyrm's Hoard" ("Decks · Household · Wyrm's Hoard"); the collection page's `h1` and `<title>` are "Household collection" instead of "My collection".
10. **Moving copies (ruled, choice 5).** A separate action beside Move copies on a lot's row menu: "Move to household collection…" from your own, "Move to my collection…" from the household's, shown only when households show. Its page is a `Form` in Move copies' shape: heading "Move copies of Sol Ring (C21 · 263) to the household collection", stats "NM · Blue binder · ×3 · in your collection", "Copies", "Place in the household collection" (or "Place in your collection"), the grouped picker of spec 057 over the destination's own places and deck zones only, "No location" first and chosen; hint "Everyone in the household can see, change and remove them there." (into your own: "Only you can see them there."); "Move to household" or "Move to my collection", and "Cancel". A destination with no places still moves, to "No location". No Undo is drawn (#385 for one lot, #386 for many). **Price paid (pending Q3):** when the two collections' currencies differ and a moving copy has a price paid, the page adds "Price paid stays 4.00 and is read in GBP there." ("Prices paid stay as written and are read in GBP there." for a selection or a deck). What the move does with it, and the merge, is #385's.
11. **Bulk and deck moves.** Bulk mode's bar and menu gain "Move to household" (or "Move to my collection") with an ellipsis, after "Move to…" where that shows and after "Set condition…" otherwise: it shows whether or not the source has places. It opens a page titled "Move 12 items to the household collection" with the place picker and no Copies field. A deck's "…" menu gains "Move to household collection…" (or "Move to my collection…"), which opens the confirmation of decision 8; a deck moves whole and needs no place. The Decks list's row buttons gain nothing. Only your own and the household collection are ever offered; another member's never is.
12. **The CSS** is one block in `additions.css`, "Households (spec 113)", before the reduced-motion block: the bar (`c-scope`, `c-scope--household`, `c-scope__form`, `c-scope__note`; scoped to it, the `c-seg` buttons stay on one line and share the full width below 640px), the household pages (`c-household` with its wrap rules, `c-members` for the rows, `c-code`), and one global rule, `.c-status__message { overflow-wrap:anywhere; }`, so a result line holding a 100-character name stays in its box on every page. Everything else reuses `c-seg`, `c-list`, `c-tag`, `c-menu`, `c-form`, `c-confirm`, `c-section` and `c-status__message` as they are. The 44px floor on a coarse pointer is the `c-seg` rule of spec 075 and `Form`'s.
13. **The house icon** is Lucide's `house` (24px viewBox, `M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8` and `M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z`), in the bar only, at the `c-seg` icon's 14px and stroke 2 (`Iconography`). The README lists it as the household collection's.

## User Stories

### Story 1: Every page says which collection it shows

**As an** agent building #384 **I want** the switch and its rules **so that** every page tells the collector where a write will land.

- [ ] **AC-1.1** Given `CollectionSwitch.md` When read Then it gives the markup for both states, decisions 1 to 5 (where it sits, which pages carry it, when households show, the landing table, the drawn-for rule, the focused page's form) and links its preview.
- [ ] **AC-1.2** Given the bar's markup in a real page (whose `body` keeps its 8px margins) When the viewport is 345px (297px of content), 361px (313px), 390px, 640px and 1280px Then both buttons read in full on one line each, neither is clipped, and the page does not scroll sideways; and from 640px a household name of 100 characters with no space breaks inside the word within the bar.
- [ ] **AC-1.3** Given the bar in each state in each theme When its computed styles are read Then the ground is `surface-raised` in your own collection and `brand-tint` in the household's, the pressed button is `brand` with `on-brand` text, and each button shows the `focus` ring when focused from the keyboard.
- [ ] **AC-1.4** Given the preview When opened at 1280px and in a 390px frame, in both themes Then it shows both states, a household of one's page with no bar, and a result line under the bar.

### Story 2: The household page

**As an** agent building #381 to #383 **I want** the page, its states and its words **so that** joining, leaving, removing and roles look and read the same.

- [ ] **AC-2.1** Given `HouseholdPage.md` When read Then it gives the markup of the four states of decision 6 and of Rename, every confirmation, refusal, field error and result line of decision 8 word for word, and names which issue builds each part.
- [ ] **AC-2.2** Given the preview When opened at 1280px and in a 390px frame, in both themes Then the four states (the household of one with and without a code), the six confirmations and four refusals are drawn as parts, with no sideways scroll.
- [ ] **AC-2.3** Given a household name and a member name of 100 characters with no space, and a code of 32 When drawn in a page at a 361px viewport Then each stays inside its container, breaking inside the word.
- [ ] **AC-2.4** Given `ConfirmPage.md` When read Then it says a change that needs confirming but destroys nothing takes the primary button.

### Story 3: Moving between collections

**As an** agent building #385 to #387 **I want** the move pattern **so that** one card, a selection and a deck move the same way.

- [ ] **AC-3.1** Given `MoveBetweenCollections.md` When read Then it gives the row menu item, the move page, the bulk bar's button and page, the deck's menu item and confirmation, the field errors, refusals and result lines (decisions 8, 10 and 11) for both directions, and that a move names its destination by direction and its place by an id looked up in the destination, never an account id.
- [ ] **AC-3.2** Given the preview When opened at 1280px and in a 390px frame, in both themes Then the row menu, the move page both ways, the bulk bar and page, the deck menu, confirmation and refusals and the three result lines are drawn, with no sideways scroll.
- [ ] **AC-3.3** Given a result line naming a 141-character card with no space and a zone label of two 60-character names When drawn in a page at a 361px viewport Then it stays inside the status message.

### Story 4: One voice

**As a** collector (later) **I want** one name for each thing **so that** I never wonder which collection a sentence means.

- [ ] **AC-4.1** Given the README When read Then its Households section holds decision 9, its Navigation section says the "Household" item is in the account menu and More and the switch is under the header, its Mobile and Hotwire section names the switch as page state kept in the session, "Who it's for" no longer asks only to "show whose item it is" without saying a household member's own collection is never shown, and its Color section allows `brand-tint` as the household collection's bar.
- [ ] **AC-4.2** Given `CollectionSwitch.md`, `HouseholdPage.md`, `MoveBetweenCollections.md` and their previews When read Then no visible word of a preview and no sample in a document uses a word of the table's third column as the name of its thing.
- [ ] **AC-4.3** Given `AppHeader.md` (its avatar line too), `MorePage.md` and its preview, `AdminUsers.md`, `CollectionPage.md`, `CollectionPagePhone.md`, `Scanner.md`, `BulkForm.md`, `DeckPage.md`, `ItemPage.md`, `StatusMessage`'s line in `Form.md` or `StatusAction.md`, and `Menu.md` When read Then each that households change says in a line or two what they add and which issue builds it.

### Story 5: The proof

**As the** maintainer **I want** the screens seen in both themes at both widths **so that** the design is judged before it is built.

- [ ] **AC-5.1** Given `verification.md` When read Then it holds screenshots, light and dark, of every new preview at 1280px and 390px, and the changed More preview.
- [ ] **AC-5.2** Given `additions.css` When `spec/design_system_files_spec.rb` reads it Then the block "Households (spec 113)" is found once by its heading, holds no colour literal, no font but a token's, no quote and no `!important`, names no other spec number that another guard counts (019, 021, 023, 087, 101), and sits before the reduced-motion block, which stays last.
- [ ] **AC-5.3** Given the branch When its diff against the merge base is read for `app/views app/helpers app/controllers app/models app/javascript config db lib` under `app/` Then it is empty.

## Functional Requirements

### FR-1: The documents and previews

**Must:** add `components/CollectionSwitch.md`, `HouseholdPage.md`, `MoveBetweenCollections.md` and their previews (`CollectionSwitch.html`, `HouseholdPage.html`, `HouseholdPagePhone.html`, `MoveBetweenCollections.html`, `MoveBetweenCollectionsPhone.html`); change the documents of AC-4.3, `ConfirmPage.md` and the README (Who it's for, Color, Mobile and Hotwire, Navigation, a Households section, Components, App additions, Iconography); add the Household row to `MorePage.html`. The new previews draw the six-link header of spec 105 with "Household" in the account menu; the other previews are unchanged and show a collector whose households don't show. Sample names only, said so.
**Must not:** edit a shipped spec; name a collectible outside a labelled sample; add RSpec over prose (`.claude/rules/testing.md`).

### FR-2: The CSS

**Must:** be decision 12's one block, in tokens; answer the viewport at 640px for the bar (it is part of the shell).
**Must not:** change a rule of the export's or of another spec's block, or add a class where an existing component serves.

### FR-3: The browser proof

**Must:** a system spec, `spec/system/design_system_households_spec.rb`, that injects the markup into a real page and measures AC-1.2, AC-1.3, AC-2.3 and AC-3.3 with `DesignSystemProbe`, each measure with a case that shows it can fail.
**Must not:** need a household route or view.

## Design and Contracts

No data model, route or interface changes here. The contracts for later issues are the markup in the three documents and these, which each document states:

- The switch and every drawn-for field carry a kind (`personal` or `shared`), never an account id (#384).
- A move names its destination by direction (into your collection or the household's) and its place or zone by an id looked up through the destination account, so another account's id is a 404 (#385).
- A household action names a member by a user id looked up in the signed-in user's household, so another household's is a 404; `.claude/rules/multi-tenancy.md`'s "name none in a request" is amended by the issue that builds it (#382).
- Sample URLs in the previews are not contracts.

## Non-Functional Requirements

### Accessibility

Token colours only (4.5:1 in both themes); the collection is said in words and by the pressed state, not by colour; the control is a `role="group"` named "Collection"; every control takes the `focus` ring and, on a coarse pointer, the 44px floor from existing rules.

### Hosted door

The spec adds no collector-owned data, no per-account state and no admin view. Cost per account: none.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A member is removed, in either collection | Decision 8's alert on their next page |
| A form drawn for one collection is sent in the other | Nothing written; decision 5's alert |
| Households stop showing mid-session | Decision 8's line, on the next page, in your collection |
| A deck moves to a collection that has its name, or is at 500 | A refusal page; nothing moves |
| A household collection with nothing in it and one member | Households don't show (decision 3) |
| A 100-character name in a result line or the bar | Breaks inside the word (AC-1.2, AC-3.3) |

## Supersedes

- [Spec 090](../090-every-user-has-a-household/spec.md) decision 9 (i), AC-4.1 and AC-4.5 (no page says "household"; no request reads `households` or `memberships`), by ruling 3: **from #381**, not from this spec, the account menu and More say "Household", and a signed-in page reads the household to decide whether households show. `spec/requests/households_invisible_spec.rb` changes in that pull request. This spec changes no page and leaves the guard green.
- The design's decision 10 ("a household of one is invisible"): it has a "Household" item and page (ruling 3).
- [Spec 105](../105-wish-list-design-system/spec.md) decision 9, in part: More's order gains Household between Wishlist and Currency.
- No shipped spec's text is edited; `docs/specs/README.md` records both directions.

## Rulings

The maintainer, 2026-12-24, on the [mock-ups](mockups/README.md): all seven as recommended.

| Choice | Ruling | Over | Decision here |
|---|---|---|---|
| 1. The switch | A bar under the header with "My collection" and "Household collection" | A header button; a line in the menus | 1, 2, 4 |
| 2. The names | "My collection" and "Household collection" | "Shared collection"; the household's name | 9 |
| 3. A household of one | A "Household" item in the account menu and More | A code entered from a link only | 3, 6 |
| 4. Managers | Several; "Make manager" and "Stop being a manager" | Exactly one, with a hand-over | 7 |
| 5. Moving | A separate "Move to household collection…" action and page | A collection choice inside Move copies | 10, 11 |
| 6. Back to one member | The switch and labels stay until the household collection is empty | They go at once | 3 |
| 7. "Member" on the admin users page | The admin page says "User" when #389 changes it | Both say "Member" | 9 |

## Issues the rulings change

For the coordinator to update after the merge.

| Issue | Change |
|---|---|
| [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383) | No single hand-over: a household has several managers, and the outcome is a role toggle, "Make manager" and "Stop being a manager", with the last manager unable to stop (ruling 4 answers its open question) |
| [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389) | Adds: the admin users page's "Member" (a user without the admin flag) becomes "User" (ruling 7) |
| [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381) | Adds: the "Household" item in the account menu and More and the household of one's page (ruling 3); spec 090's guard changes with it |
| [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384) | Adds: the switch is a bar under the header (ruling 1), and it shows while the household collection holds something even with one member (ruling 6) |
| [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382) | A household of one whose household collection holds something still shows it, so it can be moved or removed (ruling 6) |

## Verification

Browser criteria are RSpec in headless Firefox (`spec/system/design_system_households_spec.rb`: AC-1.2, AC-1.3, AC-2.3, AC-3.3) and the guard spec (`spec/design_system_files_spec.rb`: AC-5.2). Document and preview criteria (AC-1.1, AC-1.4, AC-2.1, AC-2.2, AC-2.4, AC-3.1, AC-3.2, AC-4.1 to AC-4.3, AC-5.1, AC-5.3) are read against the text and the screenshots, with verdicts in `verification.md`.

## Files

| File | Change |
|------|--------|
| `docs/design-system/components/CollectionSwitch.md`, `HouseholdPage.md`, `MoveBetweenCollections.md` | New |
| `docs/design-system/components/` (AC-4.3, `ConfirmPage.md`) | A line or a few each |
| `docs/design-system/README.md` | FR-1's sections |
| `docs/design-system/previews/` | Five new, `MorePage.html` changed |
| `app/assets/stylesheets/wyrms_hoard/additions.css` | The block of decision 12 |
| `spec/design_system_files_spec.rb`, `spec/system/design_system_households_spec.rb` | AC-5.2; FR-3 |
| `docs/specs/README.md` | One row and the supersession notes |
| `docs/specs/113-households-design-system/` | This spec, the plan, the mock-ups and `verification.md` with `screenshots/` |

## Open Questions

With the maintainer since 2026-12-24 (questions from review round 1); the text above follows each recommendation, marked pending.

- **Q1.** In the household collection, do "your" sentences name the household collection (recommended), stay "your", or change only where they say "your collection"?
- **Q2.** With one member and no copies, do decks, places and wishes keep households showing (recommended; widens ruling 6), or copies only, the rest kept hidden or removed?
- **Q3.** Across currencies, is price paid kept unconverted and said so (recommended), cleared, or the move refused?
- **Q4.** Is a form drawn in the other collection refused (recommended), or does the write follow the session?

## Out of Scope (Future Considerations)

- Borrowed copies (#388), one view across a household's collections, a read-only member.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.3.0 | 2026-12-24 | Review round 1 (Fable; 0 blocking, 14 major, 22 minor, 4 nits, 7 questions) fixed: the household page's four states; the landing table; the drawn-for rule; every confirmation, refusal, error and result line written out; the More page carries the bar; the real page's widths (body margins); the status line's wrap; the request contracts; the Supersedes, Verification and Files sections. Four product questions (Q1 to Q4) sent to the maintainer and followed as recommended, marked pending |
| 0.2.0 | 2026-12-24 | The maintainer ruled all seven choices as recommended; the pending marks are cleared, and the rulings and the issues they change are listed |
| 0.1.0 | 2026-12-24 | First draft from #379, the households design and spec 090; decisions on the recommendations put to the maintainer |
