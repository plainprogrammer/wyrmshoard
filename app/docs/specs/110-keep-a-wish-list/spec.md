# Feature 110: Keep a Wish List

**Type:** architectural
**Status:** Approved
**Approval:** Gate A approved by the coordinator under the maintainer's delegation, 2026-12-24. The maintainer ruled Open Questions 1 to 4 on 2026-12-24, each as recommended.
**Version:** 1.0.2
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `110-keep-a-wish-list`
**Plan:** retired in `021ca82b1be724d32bb9b96b9e1bc10884d39612`; read it with `git show 021ca82b1be724d32bb9b96b9e1bc10884d39612^:./docs/specs/110-keep-a-wish-list/plan.md`
**Issue:** [#489](https://github.com/plainprogrammer/wyrmshoard/issues/489), build issue 2 of [spec 094](../094-wish-list/spec.md), for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Builds on:** spec 094 (decisions 1, 2, 5, 7 and 10; Story 1) and [spec 105](../105-wish-list-design-system/spec.md), whose design is in the [design system](../../design-system/README.md): `WishlistPage`, `WishRow`, `AddToWishlist`, `ItemPage`, `AppHeader`, `MorePage`
**ADR:** none. A wish is one more account-owned table; no choice here has an alternative with a cost beyond this feature. Decision 9's departure from "back every rule in the database" is recorded in the area doc.
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`catalog-core.md`](../../architecture/catalog-core.md), [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`data-portability.md`](../../architecture/data-portability.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector has no place in Wyrm's Hoard to keep the cards they want and don't have, unless the card is for a deck. They keep that list somewhere else, where it can't see what they own. Spec 094 ruled the wish list and spec 105 drew it; this spec builds its first slice.

> **Terms.** *Wish*: one row of the wish list, a card the collector wants, with how many more they want. *Any printing*: a wish that names the card and no printing. *Card*: a `Catalog::Identity`. *Printing*: a `Catalog::Entry`. *Shown printing*: the printing whose image and card page a row uses (decision 5). *Card name*: the name a row and every sentence about a wish use (decision 5).

## Goals

- A collector adds a card to their wish list from its card page or its printings page, by card or by printing and finish.
- The list shows each wish with "Want N" and "You own M", and a collector edits and removes wishes.
- A wish added twice becomes one wish with the quantities added.
- The card page says when the card is on the list.
- Each account has its own list, and no one else can read or change it.
- The model leaves room for #490 to #494 without a change to the table.

## Non-Goals

- Wishes in the export and import (#490), prices on the list and the "At or under your price" tag (#491), Got it (#492), tracked price history (#493), Add by number to the wish list (#494). None of them is built here.
- Everything in spec 094's Non-Goals.
- A wish from a search result, a tile or the scanner.
- A limit on how many wishes an account holds. The catalog bounds it (one per card, printing and finish); a plan limit, if ever, belongs to #394.

## Users and Context

**Primary users:** a collector completing a set, who wants exact printings; a player, who wants the card in any printing.
**Secondary users:** the household's members, whose lists stay their own (spec 094 decision 5); the agents who build #490 to #494.
**Usage context:** looking at a card, on a phone or a wide screen; reading the list before buying.
**User mental model:** a list of cards with "how many more I want". Only the collector changes that number.

## Decisions

Spec 094's decisions are ruled or followed as drafted (spec 105, Open Question 1). These are the calls they leave.

1. **Adding a matching wish merges.** A wish for any printing matches on the card and the finish (or none). A wish that names a printing matches on the printing and the finish (or none), whatever card the stored wish names, and takes the printing's present card. The quantities are added. Every write to a wish that names a printing sets its card to the printing's present card. A price or a note that is given replaces the wish's; a blank one keeps it. A sum over 9,999 is refused and nothing changes.
2. **An edit that makes two wishes match, as decision 1 matches, merges them.** A printing wish edited to "Any printing" names the printing's present card. The other wish stays (it keeps its age), takes the summed quantity, and takes the edited form's price and note when given, else keeps its own; the edited wish is removed. A sum over 9,999 is refused and both stay. This follows editing a lot (`Lot#revise!`). An edit that merges nothing writes what the form holds: a blank price or note clears it.
3. **The printings page adds the card, any printing.** Its page head gains a "More actions" menu with "Add to wishlist", for a signed-in collector, at every width (the head's actions are hidden below 640px by default, so this page's are kept, as the deck pages keep theirs). The form it opens has no printing choice: it shows "Any printing" and the hint "To ask for one printing, open it and choose Add to wishlist there." The tiles are unchanged. **This narrows the text of issue #489** (maintainer, 2026-12-24), which asked for adding by printing and finish from the printings page: that page adds any printing, and one printing is added from its card page.
4. **What can be wished.** A printing can be wished when it is not retired, is a card (not a token or other kind) and its collectible is registered: the rule "Add to deck" follows. The card page offers "Add to wishlist" for such a printing; its "More actions" menu is drawn when it has that item or a source link, the wishlist item first. The printings page offers it when the card has a printing that can be wished. Otherwise the add form's address answers 404. A wish whose printing retires later stays, tagged "Retired".
5. **The shown printing and the card name.** A wish that names a printing shows that printing. An any-printing wish shows the first of these that exists, "newest" being the catalog's newest-first order: the newest English searchable printing; the newest searchable printing; the newest of any printing; none. With none, the row has the empty thumbnail slot, the name as text with no link, and Edit offers "Any printing" only. An any-printing row never carries "Retired": the wish names no printing. The card name is the printing's name for a printing wish (localized for a non-English printing, as elsewhere) and the card's name for an any-printing wish.
6. **"You own" is an exact match.** It counts the account's copies of the card (or, when the wish names a printing, of that printing), narrowed to the finish when it names one. A copy whose finish was never specified doesn't count towards a wish that names a finish. Copies in decks count; proxies never do.
7. **Finishes offered.** The add and edit forms offer "Any finish" and then every finish the card's searchable printings come in, in the collectible's order, plus the wish's own finish on Edit if none of them lists it. A named printing takes only its own finishes. With any printing, only a finish one of the card's searchable printings comes in is taken. Reading a card's finishes doesn't load each printing's whole record: the collectible's vocabulary gains that one question.
8. **A stored wish is not revalidated.** The printing and finish rules are checked when a wish is made and when its printing or finish changes, so a catalog refresh never makes a stored wish uneditable (as for proxies). On Edit, the wish's own printing and finish can always be kept, retired or not.
9. **The database holds what a refresh can't break.** Not-null columns, the quantity range, the price and note limits, the unique index and the foreign keys are in the database. "The printing belongs to the card" and "the finish is one of the printing's" are model rules only: a source may move a printing to another card, and the stored wish must survive that (Error Scenarios). Because of that, the unique rule of spec 094 decision 7 is held as two partial indexes, one for printing wishes that leaves the card out and one for any-printing wishes, so the database holds exactly decision 1's match. **Deviation from spec 094 decision 7, 2026-12-24** (accepted by the coordinator): a catalog refresh can move a printing to another card, and with the single index, which includes the card, two wishes could then name one printing and finish, and a later add of it would fail.
10. **The interim screens are spec 105's (decision 17):** a row shows "You'd pay $X" when there is one and no market line, "No market price" or tag; the row menu holds Edit and Remove; the sort offers Name (default) and Newest.
11. **The list's order, filter and pages.** Name sorts by the card name ignoring the case of ASCII letters; then any-printing wishes before printing wishes; then set code, collector number (by value, then text) and language; then finish ("Any finish" first, then by its key); then oldest first, then id. Newest sorts by when the wish was made, latest first, then by id, latest first. The name filter, trimmed and cut as the collection's is, matches the card's name, or the wished printing's name or localized name. A page holds 120 wishes, as the collection's pages do. "N cards" counts all the account's wishes, not the filtered ones.
12. **Export (ruled by the maintainer, 2026-12-24).** As spec 094 splits it: this spec lists `wishes` in the export format document's Coverage table as "Left out", saying #490 adds it as format version 5; `releasing.md` gains a line that no release is cut until #490 has merged; #490 removes both. `edge` images built between the two hold wishes that can't be exported; a backup holds them.
13. **The roadmap (ruled by the maintainer, 2026-12-24).** Wishlists are in 1.0 (wishlists only; lending stays after), and this pull request records the ruling in the roadmap's decision log and changes the roadmap's two rows and the north star's line that say otherwise.

## User Stories

### Story 1: Keep a wish list (spec 094 Story 1)

**As a** collector
**I want** to list the cards I want
**So that** I stop keeping that list somewhere else

**Acceptance criteria:**

- [ ] **AC-1.1** Given a collector on a card's page who owns 1 copy of the card and has no wish for it When they choose "Add to wishlist", keep "Any printing" and "Any finish", enter quantity 2 and submit Then they are back on the card page with "Added <card name> to your wishlist.", and the Wishlist lists the card with "Any printing · Any finish", "Want 2 · You own 1".
- [ ] **AC-1.2** Given a wish for a printing and finish with quantity 2 When the collector adds the same printing and finish again with quantity 1 Then one wish remains with quantity 3 and the notice reads "You now want 3."
- [ ] **AC-1.3** Given a printing that doesn't come in Foil When the collector picks "This printing" and Foil and submits Then the answer is 422, the form keeps what was typed, the Finish field says "That printing doesn't come in Foil." and no wish is written.
- [ ] **AC-1.4** Given another account's wish When a collector requests its edit page, its removal page, or sends it an update or a delete Then the answer is 404 and the wish is unchanged.
- [ ] **AC-1.5** Given the core's wish files When the guard spec reads them Then they name no collectible, source, format or zone key.
- [ ] **AC-1.6** Given a 360px-wide phone When the Wishlist is opened from More Then every row's name, "Want", "You own" and price read with no sideways scroll, including a row with a long name and "Want 9,999".

### Story 2: Add a wish

**As a** collector
**I want** to say exactly what I am after
**So that** the list says which copy to buy

**Acceptance criteria:**

- [ ] **AC-2.1** Given a card page whose printing can be wished When the add form opens Then it shows Printing ("Any printing" chosen, "This printing, SET · number"), Finish ("Any finish" chosen, then the card's finishes), Quantity 1, "Price you'd pay (<account's currency code>)" with the currency's symbol, and Note, in that order.
- [ ] **AC-2.2** Given the form When the collector picks "This printing", a finish it has, a price of 4.00 and a note Then the wish holds that printing and finish, and its row reads "SET · number · Finish", "You'd pay" with the price in the account's currency, and "Note: …".
- [ ] **AC-2.3** Given the form When the quantity is not a whole number from 1 to 9,999, the price is not a non-negative amount with at most two decimals, the price is over 99,999,999.99, or the note is over 200 characters Then the answer is 422 with that field's sentence (Error Scenarios) and nothing is written.
- [ ] **AC-2.4** Given a wish of 9,000 When the collector adds the same again with quantity 1,000 Then the answer is 422 with "A wish can hold at most 9,999. You already want 9,000." under Quantity and the wish is unchanged.
- [ ] **AC-2.5** Given a wish with a price and a note When a matching wish is added with both left blank Then the price and note stay; when added with new ones Then they are replaced.
- [ ] **AC-2.6** Given a card's printings page, at 1280px and at 360px, When the collector chooses "Add to wishlist" from its menu and submits Then an any-printing wish is written and they are back on the same printings page (its set filter and page kept) with the notice; the form has no printing radios.
- [ ] **AC-2.7** Given a signed-out visitor on an open catalog When they open a card page or a printings page Then there is no "Add to wishlist" and no wishlist line, and the add form's address sends them to sign in.
- [ ] **AC-2.8** Given a retired printing or a printing that is not a card When its page is opened Then there is no "Add to wishlist", and its add form's address answers 404.
- [ ] **AC-2.9** Given a form with "Any printing" When the finish submitted is one none of the card's printings comes in Then the answer is 422 and the Finish field says "No printing of this card comes in Foil."
- [ ] **AC-2.10** Given two requests adding the same wish at once When the second finds the first's row already written Then it merges into it: one wish, both quantities, no error page.
- [ ] **AC-2.11** Given a wish for printing E in Foil (quantity 1) under card A, and an any-printing Foil wish (quantity 1) for card B When a source moves E to card B and the collector then adds E in Foil with quantity 2 Then there is no error page, the wish for E holds 3 and names card B, and the any-printing wish is unchanged.

### Story 3: Read the list

**As a** collector
**I want** one list with what I want and what I have
**So that** I know what is still missing

**Acceptance criteria:**

- [ ] **AC-3.1** Given wishes When `/wishlist` opens Then it shows "Wishlist", "N cards" (the number of wishes; "1 card" for one), the filter and sort, and one `WishRow` per wish with the thumbnail and name linking to the shown printing's card page, the printing and finish line, the counts, and the "…" menu with Edit and Remove.
- [ ] **AC-3.2** Given copies of a card as: 1 foil of printing A, 2 nonfoil of printing B in a deck, 1 of printing A with no finish, and a proxy When the wishes are "any printing, any finish", "any printing, foil", "printing A, any finish" and "printing B, nonfoil" Then they read "You own" 4, 1, 2 and 2.
- [ ] **AC-3.3** Given no wishes When the page opens Then it shows the head, the empty-list sentence with a "Search cards" link and no filter bar; given a name filter that matches nothing Then it shows the bar, what was typed and `EmptyState`'s "No cards match …" sentence.
- [ ] **AC-3.4** Given wishes When the collector filters by part of a card's name or a wished printing's localized name Then only those rows show; when they choose Newest Then the latest wish is first; both are in the address, so reloading keeps them.
- [ ] **AC-3.5** Given 121 wishes When the page opens Then 120 rows show with "Page 1 of 2", and the filter and sort carry to page 2.
- [ ] **AC-3.6** Given one wish of each kind (any printing and a printing, with and without a finish) and then ten of each on different cards When the page renders Then it runs the same number of queries.
- [ ] **AC-3.7** Given an any-printing wish whose card has no English printing, only retired printings, or no printing at all When the page renders Then the row shows decision 5's shown printing, or its empty slot and unlinked name, and the page answers 200.

### Story 4: Edit and remove

**As a** collector
**I want** to change or drop a wish
**So that** the list stays true

**Acceptance criteria:**

- [ ] **AC-4.1** Given a wish When the collector opens Edit Then the form is headed "Edit your wish for <card name>" with the wish's values chosen, "This printing" naming the wish's printing, or for an any-printing wish the shown printing when it can be wished (else no printing choice); "Save" writes the changes and returns to the Wishlist, keeping its filter, sort and page, with "Saved your wish for <card name>."
- [ ] **AC-4.2** Given wishes for "any printing" (quantity 1) and "printing A" (quantity 2) When the second is edited to "any printing" Then one wish remains with quantity 3 and the notice reads "You now want 3."
- [ ] **AC-4.3** Given a wish When the collector chooses Remove Then a confirmation names the card, the printing, the finish and the quantity and says the collection is untouched; "Remove" deletes the wish and returns to the Wishlist with "Removed <card name> from your wishlist."; "Cancel" changes nothing.
- [ ] **AC-4.4** Given an edit that a rule refuses (AC-1.3, AC-2.3, or a merge over 9,999) When "Save" is sent Then the answer is 422 with the sentence and nothing is written.
- [ ] **AC-4.5** Given a wish with a price and a note When it is edited with both blanked and merges with nothing Then both are cleared.
- [ ] **AC-4.6** Given a wish for a printing that a source then moved to another card, and an any-printing wish of that card in the same finish When the second is edited to "This printing" with that printing Then the two merge into one; and a moved printing wish edited to "Any printing" names the new card.

### Story 5: The card page and navigation

**As a** collector
**I want** to see from a card that I already want it, and reach the list from anywhere
**So that** I don't add it twice by mistake or lose the list

**Acceptance criteria:**

- [ ] **AC-5.1** Given wishes for a card of quantity 1 and 2, on different printings When a printing of the card is opened Then the page reads "On your wishlist: want 3" after its head and type line and before the rules text, with "your wishlist" linking to `/wishlist`; with no wish there is no line.
- [ ] **AC-5.2** Given a signed-in collector at 640px or wider When any page with the header renders Then Wishlist follows Locations, is marked current on the Wishlist page only, and the six links fit on one line (spec 105 decision 10).
- [ ] **AC-5.3** Given More When it renders Then "Wishlist" is the row after "Locations"; the tab bar keeps its five tabs and none is current on the Wishlist.

### Story 6: The list is the account's and survives

**As a** collector
**I want** my list to be mine and to stay
**So that** nothing else changes it

**Acceptance criteria:**

- [ ] **AC-6.1** Given an account with wishes When it is deleted Then its wishes are deleted and no other account's.
- [ ] **AC-6.2** Given a wish When copies are added by the card page, quick add, number entry, the scanner, a move, or an import that is applied Then the wish is unchanged.
- [ ] **AC-6.3** Given a wish on a printing When a catalog refresh retires the printing Then the wish stays, its row reads "Retired", and it can still be edited (quantity, price, note, with its printing and finish kept) and removed.
- [ ] **AC-6.4** Given the export format document When the suite runs Then every table an account owns, `wishes` among them, is in its Coverage table.
- [ ] **AC-6.5** Given an instance on the previous release When it boots this build Then the migration creates `wishes` and changes no other data (the upgrade seed fills the new table).

## Functional Requirements

### FR-1: The table and model

**Must:** store wishes as the Data Model says, in the primary database, with a migration of its own that only adds the table; enforce the constraints of decision 9; delete an account's wishes with the account; add wishes to `script/upgrade/seeds/next.rb`.
**Must not:** count a wish as an owned copy or a lot; count a proxy as owned; name a collectible, source, format or zone key in a core file.

### FR-2: Adding, merging, editing, removing

**Must:** follow decisions 1 to 4, 7 and 8; take the card and, on an add, the printing from the address, never from the form's fields; on an edit, carry the printing "This printing" names in the form's address as `printing=<external_key>` and answer 404 for a key that is neither the wish's own printing nor a printing of its card that can be wished; on an add, read a printing of `this` as the address's printing and anything else as any (the printings page's route ignores the field); on an edit, keep the stored printing or finish when the form sends no such field; take only printing, finish, quantity, price and note from the form; scope every read and write to the signed-in account.
**Must not:** write anything on a refused form; let any route other than these lower or raise a wish.

### FR-3: The Wishlist page, the card page and navigation

**Must:** follow `WishlistPage`, `WishRow`, `AddToWishlist`, `ItemPage`, `AppHeader` and `MorePage`, decisions 5, 6, 10 and 11, and work without JavaScript. A card page reached from the collection keeps that context through the add form and back.
**Must not:** show a market price, a price tag, Got it or a Market price sort; crop, fade or overlay a card image.

### FR-4: Guards, specs and documents

**Must:**
- a wish core guard spec over the wish model, controllers, views and helper, with the card page's menu item and line in partials of their own that it covers (the card page's own view names a source, so it can't be listed);
- a rule in the wish block of `additions.css` that keeps the printings page's head actions below 640px (that page's `main` takes `c-wishes`), with its guard in `design_system_files_spec.rb` and its words in `AddToWishlist.md`;
- move the header examples that count five live links to six (`spec/system/design_system_wish_list_spec.rb`, `spec/system/design_system_deck_rules_spec.rb`, `spec/requests/decks_spec.rb`, `spec/requests/locations_spec.rb`, `spec/system/locations_spec.rb`), making any five-link case by removing a link;
- add the Wishlist, the add and edit forms and the printings page's menu to the touch-floor audits (`small_controls_touch_floor_spec.rb`, `select_touch_floor_spec.rb`), as spec 105 asked;
- update: the `collection-and-lots` area doc (a wish list section), `data-portability` and the format document (the Coverage row), `tenancy-and-accounts` (`wishes` among the tenant-owned tables), `catalog-core` (the card page no longer leaves out wishlist actions; the printings page's menu), `AddToWishlist.md` (the four new refusals of Error Scenarios, the printings-page form, Edit with no printing choice, the edit merge's notice), `WishRow.md` (decision 6, the unlinked name with the empty slot), `WishlistPage.md`, `AppHeader.md`, `MorePage.md`, `ItemPage.md`, the README of the design system, the previews that draw a five-link header, the specs index (this row and the supersessions, both directions), and `CLAUDE.md`'s status paragraph.

## Design and Contracts

### Data Model

Table `wishes` (spec 094 decision 7), model `Wish`, `Account has_many :wishes`.

| Column | Type | Rule |
|---|---|---|
| `account_id` | integer, not null | Foreign key to `accounts`, delete cascades |
| `catalog_identity_id` | integer, not null | The card. Foreign key |
| `catalog_entry_id` | integer, null | One printing, or null for any. Foreign key. A printing of the card (model) |
| `finish` | string, null | One finish, or null for any. Decision 7 (model) |
| `quantity` | integer, not null | 1 to 9,999 (database and model) |
| `max_price_cents` | integer, null | The price the collector would pay, in the account's currency; 0 to 9,999,999,999 (database and model). Nothing is converted when the currency changes, as for price paid |
| `note` | string, null | At most 200 characters (database and model); blank is stored as null |
| `created_at`, `updated_at` | datetime, not null | |

- Two partial unique indexes (decision 9): `account_id`, `catalog_entry_id`, `COALESCE(finish, '')` where a printing is named; `account_id`, `catalog_identity_id`, `COALESCE(finish, '')` where none is. Indexes on the two catalog foreign keys.
- For the later issues: #490 writes the card's external key (for a printing wish, the printing's present card's), the printing's or null, finish, quantity, price and note; #491 and #493 read the printing, finish and price; #492 lowers `quantity` and removes at zero; #494 adds through the same merge as the form.

### Interface Contracts

| Request | Does | Refusals |
|---|---|---|
| `GET /wishlist?q=&sort=&page=` | The list. `sort` is `name` or `newest`, anything else is `name`; `page` is read as `Catalog::Pagination` reads it | signed out: to sign in |
| `GET /catalog/entries/:external_key/wishes/new` | The add form from a card page | 404 (AC-2.8) |
| `POST /catalog/entries/:external_key/wishes` | Adds; 303 to the card page | 404, 422 |
| `GET /catalog/identities/:external_key/wishes/new` | The add form from a printings page | 404 (unknown card, or none of its printings can be wished) |
| `POST /catalog/identities/:external_key/wishes` | Adds; 303 to the printings page it came from, when that is on this instance, else the card's | 404, 422 |
| `GET /wishlist/:id/edit?printing=` | The edit form | 404 |
| `PATCH /wishlist/:id?printing=` | Saves; 303 to the Wishlist it came from | 404, 422 |
| `GET /wishlist/:id/removal/new` | The confirmation | 404 |
| `DELETE /wishlist/:id` | Removes; 303 to the Wishlist it came from | 404 |

Form fields: `wish[printing]`, `wish[finish]`, `wish[quantity]`, `wish[price]`, `wish[note]`. Anything else is ignored. A return address is followed only when it is on this instance.

The collectible's vocabulary gains one question: the finishes a card's searchable printings come in, in the collectible's order, empty when there are none. Its contract comment is its one home.

## Non-Functional Requirements

### Performance

- The Wishlist page runs a fixed number of queries whatever the number of rows (AC-3.6).
- The add form for a card with many printings (basic lands have hundreds) reads them in a fixed number of queries and loads no column it doesn't use for the finishes.

### Security

- Every query goes through `Current.account`; another account's wish answers 404 (ADR 0017). Names and notes are escaped, in pages and in status messages.

### Accessibility

- The row menus are named for their rows (`WishRow`), each field's error is tied to its field, and every control takes the 44px floor on a coarse pointer (FR-4's audits).

### Reliability

- A merge is one transaction and retries once when another request wrote the same wish first (AC-2.10).

### Hosted-door rules

Source terms: no new source. Operator: no admin page shows wishes. Collector choices: no setting added. Cost per account: one row of under 1 KB per wish, at most one per card, printing and finish, with no limit set here (#394 is where a plan limit would go); no background work, no files.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| Finish the named printing doesn't have | 422, "That printing doesn't come in <Finish>." |
| Finish no printing of the card has (any printing) | 422, "No printing of this card comes in <Finish>." |
| A finish key the collectible doesn't know | 422, "Choose one of the listed finishes." |
| Quantity outside 1 to 9,999, or not a whole number | 422, "Enter a number from 1 to 9,999." |
| Price not a non-negative amount with at most two decimals | 422, "Price must be a non-negative amount with at most two decimal places." |
| Price over 99,999,999.99 | 422, "Price can be at most 99,999,999.99." |
| Note over 200 characters | 422, "Note must be at most 200 characters." |
| A merge over 9,999 | 422, "A wish can hold at most 9,999. You already want N." |
| Another account's or a missing wish | 404 |
| The printing retires | The wish stays, tagged "Retired" |
| A source moves a wished printing to another card | A printing wish keeps counting, showing and naming that printing; the next add or edit of it gives it the new card (decisions 1 and 2). Until then the card page's "want N" of the new card doesn't count it |

## Open Questions

None open. The maintainer ruled all four on 2026-12-24, each as recommended: 1 (a), 2 yes, 3 (a), 4 (a). They are kept as asked.

1. **Export in this pull request?** "Export covers it" says a spec that adds collector-owned data extends the export in the same PR; spec 094 splits it into #490, and that decision of spec 094 isn't among its ruled ones. Choices: (a) keep the split as a dated exception recorded in the decision log, with decision 12's release hold; (b) build format version 5, its ADR, the preview and the apply in this pull request; (c) build as (a) but hold this merge until #490 is ready and merge them back to back. Recommended: (a).
2. **Are wishlists in 1.0?** The decision log's ruling 14 puts them after 1.0 and the north star lists them under "Not before 1.0", while the 1.0 milestone holds #357 and #489 and spec 094 cites #357 as the 1.0 milestone. Recommended: rule that wishlists move into 1.0, superseding ruling 14 for wishlists only (lending outside the household stays after 1.0), and record it as ruling 48 in this pull request.
3. **The printings page.** Recommended: decision 3, as #489 names that page. Other choices: a control on every tile (the design system draws none), or no control there in this slice (each tile already opens a card page that defaults to "Any printing").
4. **A copy with no recorded finish** doesn't count towards a wish for a finish (decision 6), so a collector with such copies of a foil they hold reads "You own 0". Recommended: keep the exact match.

## Out of Scope (Future Considerations)

- #490 to #494, and spec 094's Out of Scope.
- A wishlist link or count on search results and tiles.

## Supersedes

- [Spec 017](../017-export-format/spec.md) AC-3.5: the list of tables the export leaves out gains `wishes`, until #490.
- [Spec 094](../094-wish-list/spec.md) FR-1: the printing and finish rules are the model's, not the database's (decision 9). Decision 7's "Unique" line: two partial indexes, a printing wish's leaving the card out (decision 9).
- [Spec 062](../062-create-rename-remove-a-deck/spec.md) AC-4.1 and AC-4.2 and [spec 092](../092-rename-to-wyrms-hoard/spec.md) AC-6.3, as far as they give the live header five links: it now has six, under spec 105 decision 10's rule, so the text wordmark returns at 795px, not 762px. Both rules stay in the CSS.
- [Spec 057](../057-deck-design-rules/spec.md) AC-8.1 and AC-8.2 ("the five-link header" in previews): the app previews draw six links.
- [Spec 105](../105-wish-list-design-system/spec.md) AC-4.2 and AC-4.3, as far as they measure the live header with a link cloned in or call it five: the live header is the six-link one.
- [Spec 071](../071-add-to-deck-from-card-page/spec.md) AC-1.5, as far as it measures the card page's head without the "…" menu: a card that offers "Add to deck" now always has the menu, since both follow one rule (decision 4).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | First draft from #489, spec 094 and spec 105; review round 1 (2 blocking, 7 major, 12 minor, 3 nits) and round 2 (0 blocking, 1 major, 10 minor) folded in before approval |
| 1.0.1 | 2026-12-24 | From the plan's review: supersedes spec 071 AC-1.5's menu-absent case; FR-4 names `tenancy-and-accounts` |
| 1.0.2 | 2026-12-24 | The maintainer's rulings on Open Questions 1 to 4, all as recommended; decision 3 records that it narrows the text of #489 |
