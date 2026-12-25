# Feature 124: Prices on the Wish List

**Type:** architectural
**Status:** Approved
**Approval:** Gate A approved by the coordinator under the maintainer's delegation, 2026-12-24. The coordinator ruled Open Questions 1 to 3, each as recommended; the maintainer may veto them before the merge.
**Version:** 1.0.0
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `124-prices-on-the-wish-list`
**Issue:** [#491](https://github.com/plainprogrammer/wyrmshoard/issues/491), build issue 4 of [spec 094](../094-wish-list/spec.md), for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Builds on:** spec 094 (decisions 3, 9 and 10; Story 2), [spec 110](../110-keep-a-wish-list/spec.md) (the Wishlist page as built), [spec 101](../101-market-price-display/spec.md) (`Prices::Reader`, the twin rule, the currency rules, what is no price), [spec 105](../105-wish-list-design-system/spec.md), whose design is in the [design system](../../design-system/README.md): `WishRow`, `WishlistPage`, `MarketPrice`
**Areas it will change:** [collection and lots](../../architecture/collection-and-lots.md) (the wish list), [prices](../../architecture/prices.md) (a second caller of the reader), [catalog core](../../architecture/catalog-core.md) (the vocabulary's new question), the design system (`WishRow`, `WishlistPage`, `MarketPrice`)
**ADR:** none. No choice here has a cost beyond this feature.
**Plan:** retired in `eb42751087b7f07d7a019f2978ad8c9a767e505c`; read it with `git show eb42751087b7f07d7a019f2978ad8c9a767e505c^:./docs/specs/124-prices-on-the-wish-list/plan.md`
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`prices.md`](../../architecture/prices.md) and [`catalog-core.md`](../../architecture/catalog-core.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector's wish list shows what they would pay for a card and not what it costs today, so they still look the price up elsewhere before buying. The instance has recorded market prices since #369. This spec puts today's price on each wish, says when it is at or under the price the collector would pay, and orders the list by price.

> **Terms.** *Wish*, *any printing* and *price you'd pay* are spec 094's. A *wish's market price* is the one price a wish's row shows (decisions 1 to 3). *Searchable* is the catalog's: a printing that is a card (not a token or another kind) and isn't retired.

## Goals

- Each wish shows today's market price beside the price the collector would pay.
- A wish whose market price is at or under the price the collector would pay is tagged.
- The list can be sorted by market price.
- The page's database work stays fixed however many wishes it holds, and a price sort has a limit.

## Non-Goals

- Price alerts, totals, estimated value, charts and history on a wish (spec 094 Non-Goals, decision 3).
- History for wished printings under the "tracked" level (#493).
- A price anywhere else: the card page already has its block, and Got it, the printings page, tiles and search results gain none.
- Any change to the export, the import, the table or the add and edit forms: the price you'd pay is already a field of both forms and of format version 5 (specs 110 and 116).
- Currency conversion (spec 101 decision 4).
- Anything for household collections (#384): the list is the signed-in account's, read through `Current.account`.

## Users and Context

**Primary users:** a collector deciding whether to buy a wished card today.
**Secondary users:** the household's members, each with their own list.
**Usage context:** reading the Wishlist page, on a phone or a wide screen.
**User mental model:** "what does it cost now, and is that at or under what I'd pay?"

## Decisions

Spec 094 decision 9 rules which price a wish reads. These are the calls it leaves.

1. **Which price a wish reads.**

   | Wish | Market price |
   |---|---|
   | A printing and a finish | That printing's price in that finish |
   | A printing, any finish | The lowest over the finishes the printing lists |
   | Any printing, a finish | The lowest over the card's searchable printings that list that finish |
   | Any printing, any finish | The lowest over the card's searchable printings and the finishes each lists |

   A printing wish reads its printing retired or not, and its named finish whether the printing still lists it or not, as the collection table asks for a lot's (spec 101 decision 2). An any-printing wish asks only finishes a printing lists, as Got it's chooser does (spec 117 decision 2). Every price is the reader's, so the twin rule, the currency rules, "as of" and what is no price are spec 101's: a non-English printing is priced through its English twin, **retired or not**, so an any-printing wish can show a retired English printing's price through a searchable printing of another language, tagged "English printing". The card page of that printing shows the same price.
2. **A printing of another language that adds nothing is not read.** Where the type's first source declares a reference language (`Prices::Twins.reference_language`), an any-printing wish leaves out a printing of another language whose card has a searchable printing of the reference language with the same set, number and kind, and asks that printing for the finishes either of the two lists: the left-out printing's price would be that printing's. Otherwise nothing is left out. This keeps the read small on an instance with several catalog languages.
3. **The lowest price and "from".** Prices are ordered by: one in the currency asked for before one in another; then currency code; then amount; then a printing's own price before a twin's, so the twin's tag shows only when the price really is another printing's. So amounts in different currencies are never compared (the one registered source answers one currency per account; this order is what a second source gets). The row reads "Market from $X" whenever the wish leaves the printing or the finish open, even when one price was found. A wish that names both reads "Market $X".
4. **The tag.** "At or under your price" shows when the wish has a price the collector would pay, has a market price, the market price is in the account's currency, and it is at or under the price the collector would pay. A price shown in another currency than the account's ("$1.42 USD" for a GBP account) never tags, since nothing is converted (spec 101 decision 4).
5. **The row.** As `WishRow` draws it: in the prices block, the market line, then "You'd pay $X" when there is one, then the tag. No price reads "No market price", muted, on every such wish, with or without a price the collector would pay, so every row whose collectible type has a price source has a prices block. A twin's price carries the tag "English printing" (the language's name from the source) after the amount. A price in another currency is written with its code. A row whose collectible type has no registered price source shows no market line and no tag, as today.
6. **Source and date, once under the list.** Spec 094 decision 9 says "once per page in the footer line". This reads that as spec 101 built it: a note under the list (the collection table's note), not a line in the app's footer. It is built from the prices **the page's rows show**, not from every price read. In this order: when a row shows a price, the source line of the prices shown, then the currency sentence when there is one; else, when a type with printings to ask about has a source with no finished refresh, "Market prices haven't been loaded yet."; else "No market price for the rows on this page." (also when no row had any printing to ask about). A page with no rows, or none whose type has a source, has no note. It shows at every width.
7. **Sort by market price (ruled, Open Questions 1 and 2).** The Sort select offers Name, Market price, Newest (spec 094 decision 10; spec 105 decision 17, which leaves Market price to #491). It orders every wish the filter keeps, not only one page, by the wish's market price as decision 3 orders prices: cheapest first, a wish with no price (or of a type with no source) last, equal and unpriced wishes in the Name order. **The limit:** the price sort works while the filter keeps at most 1,200 wishes (ten pages; `Wish::List::PRICE_SORT_LIMIT`). Above that the list is in the Name order, the select still says "Market price", and a line above the list reads "Sorting by market price works for up to 1,200 wishes. Filter by name to sort these." (a `c-price__note` paragraph, not a live region, documented in `WishlistPage`). The limit is needed because the price lives in another database file, so sorting means reading the prices of every kept wish on each request (`prices.md` records that this is why the collection has no price sort).
8. **One read for the page, before it renders.** One object reads the prices for the rows: the searchable printings of the any-printing wishes, then the finishes of the printings decision 1 needs them for (one statement for each collectible type), then one `Prices::Reader.read`. The statement count doesn't change with the number of wishes, printings or finishes. The controller has the rows and their prices read before the page renders, so no statement on the prices file runs while it renders and the price partials run none, and it gives the currency (`PriceViewing#price_currency`). Each row is handed its price (or none), whether it reads "from", whether it is tagged, and whether its type has a price source, so the partial only writes them.

## User Stories

All criteria with dates fix the clock (UTC) and use a finished refresh run unless they say otherwise.

### Story 1: See what a wish costs (spec 094 Story 2)

**As a** collector
**I want** today's price beside the price I'd pay
**So that** I know when to buy

**Acceptance criteria:**

- [ ] **AC-1.1** Given an account in USD with a wish for a printing in Foil, a foil market price of $3.10 and a price they'd pay of $4.00 When the Wishlist renders Then the row reads "Market $3.10", "You'd pay $4.00" and "At or under your price".
- [ ] **AC-1.2** Given the same wish with a price they'd pay of $2.00 When the Wishlist renders Then the row shows both prices and no tag; given $3.10, Then it shows the tag.
- [ ] **AC-1.3** Given an any-printing, any-finish wish whose card has printings priced at $2.00, $1.42 (nonfoil of one) and $5.00 (foil of the same), a retired printing priced at $0.10 and a token priced at $0.05 When the Wishlist renders Then the row reads "Market from $1.42".
- [ ] **AC-1.4** Given an any-printing Foil wish whose card has a nonfoil price of $1.00, foil prices of $3.00 and $4.00 on printings that list foil, and a foil price of $0.50 on a printing that doesn't list foil When the Wishlist renders Then the row reads "Market from $3.00".
- [ ] **AC-1.5** Given a wish for a printing with any finish, priced $0.50 nonfoil and $2.00 foil When the Wishlist renders Then the row reads "Market from $0.50"; given only its foil price, Then "Market from $2.00".
- [ ] **AC-1.6** Given a wish with no price in any printing or finish it asks for, a price of 0 cents, or a card with no searchable printing When the Wishlist renders Then the row reads "No market price" and has no tag, with or without a price they'd pay.
- [ ] **AC-1.7** Given a wish for a Japanese printing priced through its English twin When the Wishlist renders Then the row shows the twin's price followed by "English printing"; given an any-printing wish whose English and Japanese printings give the same lowest price, Then no "English printing" shows; given an any-printing wish whose searchable Japanese printing's English twin is retired and cheapest, Then the row shows the twin's price with "English printing".
- [ ] **AC-1.8** Given an account in GBP, a USD price of $1.42 and a price they'd pay of £3.00 When the Wishlist renders Then the row reads "$1.42 USD" and "You'd pay £3.00" with no tag, and the note adds "Shown in US dollars; not converted to GBP."; given an account in EUR with a EUR price of €1.30 and €2.00 to pay, Then "€1.30" and the tag.
- [ ] **AC-1.9** Given priced rows and a finished run of Nov 12 When the Wishlist renders Then one note under the list reads the source line "TCGplayer market price via Scryfall · as of Nov 12", once, whatever the number of rows.
- [ ] **AC-1.10** Given a source with no finished run When the Wishlist renders Then each row reads "No market price" and the note reads "Market prices haven't been loaded yet."; given a finished run and no priced row on the page (also page 2 of a list whose priced wishes are all on page 1), Then the note reads "No market price for the rows on this page."
- [ ] **AC-1.11** Given a wish of a collectible type with no registered price source When the Wishlist renders Then its row has no market line and no tag, and a page of only such wishes has no note.
- [ ] **AC-1.12** Given an empty wishlist, or a name filter that matches nothing When the page renders Then it shows no note and reads no price.
- [ ] **AC-1.13** Given two accounts with wishes for one card at different prices they'd pay When each opens the Wishlist Then each sees only its own wishes and tags.
- [ ] **AC-1.14** Given accounts of each role, a hosted instance or a self-hosted one When the Wishlist renders Then the prices and tags are the same; the price guard spec fails on a role, plan or hosted setting in the wish list's price code.
- [ ] **AC-1.15** Given a wish for a retired printing that still has a stored price When the Wishlist renders Then the row shows it beside "Retired"; with none, "No market price".
- [ ] **AC-1.16** Given a wish for a printing in a finish the printing no longer lists, with a stored price in that finish When the Wishlist renders Then the row shows that price.
- [ ] **AC-1.17** Given prices found in two currencies for one wish When the lowest is chosen Then a price in the currency asked for wins over a smaller amount in another, and between two other currencies the one whose code sorts first wins.

### Story 2: Order the list by price

**As a** collector
**I want** to sort my list by what the cards cost
**So that** I see what I can buy now without reading every row

**Acceptance criteria:**

- [ ] **AC-2.1** Given wishes priced $5.00, $1.00 and unpriced, named so the Name order differs When the collector chooses Sort "Market price" Then the rows read $1.00, $5.00, unpriced, and the address holds `sort=market`, so reloading keeps it.
- [ ] **AC-2.2** Given two wishes at one price and two unpriced wishes When sorted by market price Then each pair is in the Name order; given no finished run, Then the whole list is in the Name order.
- [ ] **AC-2.3** Given 121 wishes with the cheapest named last When sorted by market price Then page 1 starts with it, page 2 holds the rest, the pager keeps `sort=market`, and the name filter applies before the sort.
- [ ] **AC-2.4** Given any other value of `sort` When the page renders Then the list is in the Name order.
- [ ] **AC-2.5** Given the list sorted by market price When the collector edits or removes a wish Then they return to the list in that order.
- [ ] **AC-2.6** Given more wishes than `PRICE_SORT_LIMIT` kept by the filter When sorted by market price Then the rows are in the Name order, the line says why, and each row still shows its price; given a filter that keeps the limit or fewer, Then the rows are sorted by price and there is no line.

### Story 3: The page stays bounded and fits

**As a** maintainer
**I want** the price read to cost the same whatever the list holds
**So that** the page grows no N+1

**Acceptance criteria:**

- [ ] **AC-3.1** Given one wish of each kind of decision 1, one of them a Japanese printing priced through its twin, and then ten of each on different cards with several printings When the page renders Then, for each sort, it runs the same number of statements for both list sizes.
- [ ] **AC-3.2** Given any render of the page When its statements are recorded Then no statement names a table of the other database file, none runs on the prices file once rendering begins, and no network call is made.
- [ ] **AC-3.3** Given the core's wish files When the guard specs read them Then they name no collectible, source or marketplace.
- [ ] **AC-3.4** Given row containers of 313px (a 360px phone), 639px, 640px, 899px and 900px When the widest rows render ("Market from $62,000.00 USD" with "English printing" and "You'd pay £99,999,999.99"; the same in one currency with both tags; a two-currency row; an unpriced row) Then every figure and tag reads whole with no sideways scroll, the note under the list and the over-limit line are visible, and the collection table's Market column and note still hide from 640px to 899px.
- [ ] **AC-3.5** Given the Wishlist in light and dark at 1280px and 390px When it renders Then prices, tags, note and the over-limit line are readable, with screenshots in `verification.md`.
- [ ] **AC-3.6** Given an any-printing wish whose card has an English and a Japanese printing of one set, number and kind, and no other wish, When the page renders Then no twin statement runs, and a finish only the Japanese printing lists is still asked for, of the English one.

## Functional Requirements

### FR-1: The wish's market price

**Must:** follow decisions 1 to 4, through `Prices::Reader` alone, in the currency spec 101 decision 4 names for the signed-in account.
**Must not:** store a price on a wish; convert a price; read a price by any other route than the reader. The object that reads takes the currency as an argument and never reads `Current.account`.

### FR-2: The page

**Must:** follow decisions 5 to 7 and `WishRow`, `WishlistPage` and `MarketPrice`; work without JavaScript; keep the sort in the address through the filter, the pager, Edit, Remove and Got it. The stylesheet rule that hides the collection table's note from 640px to 899px is narrowed to the table's, since it hides every price note in a list of that width, the wish list's among them.
**Must not:** add an alert, a total or a price filter; put a price behind payment; read a price while a view renders; fade, crop or overlay a card image.

### FR-3: Bounded work

**Must:** follow decisions 2, 7 and 8.
**Must not:** run a statement per wish or per printing; join, attach or subquery across the two database files; load a printing's whole extension record to learn its finishes.

### FR-4: Guards, specs and documents

**Must:** bring up to date the guards that list the wish and price files (the wish core guard and its file count; the price core guard and the price display guard, the latter for the wish list's price object and partial, not the helper that writes the collector's own price); the test vocabulary that stands for a second collectible; the reader's and the vocabulary contract's comments; the area docs named above and `CLAUDE.md`'s status paragraph; `WishRow`, `WishlistPage` and `MarketPrice` with their previews (the "as built today" parts, the "footer" sentence, the two-currency sample written with its code, "Nothing else shows a market price"); the specs index.

## Design and Contracts

### Data Model

No table, column, index or migration. Read only: `wishes`, `catalog_entries`, the printings' finishes and the prices database.

### Interface Contracts

- `GET /wishlist?q=&sort=&page=`: `sort` is `name`, `market` or `newest`; anything else is `name`. No other route or parameter changes.
- The collectible vocabulary (`Catalog.collecting`, whose comment is the contract's one home) gains a required member: the finishes of many printings, given their entry ids, as a mapping from entry id to finishes in the vocabulary's order, in one statement that reads only the finishes; a printing with no record is absent. A page asks it once per collectible type on it.
- `Prices::Reader` is unchanged in what it answers: `read(wants, currency:)`, `reading(entry, finish)`, `loaded?`, `notes`.

## Non-Functional Requirements

### Performance

- A fixed number of statements (FR-3). The read grows with the printings of the any-printing wishes on the page, or, sorted by market price, of every kept wish up to the limit. `verification.md` records the time of a seeded list, in Name and Market price order: 120 any-printing wishes of 50 printings each, with a second catalog language on some; and, at the limit, 1,200 any-printing wishes of 50 printings each (60,000 printings), with a second language on some. No threshold.

### Security

- Every wish is read through `Current.account` (ADR 0017). Prices are global data. The source's words are escaped and its address is a link only when it is `https` (spec 101).

### Accessibility

- The tag's meaning is in its words and icon, not colour alone; text takes token colours.

### Reliability

- The page renders when the prices database holds no row, no run or an unregistered source.

### Hosted-door rules

Source terms: no new source or use. Operator: no admin page shows wishes. Collector choices: none added (the sort is in the address). Cost per account: reads only; a page reads at most 120 wishes' printings, and a price sort at most 1,200 wishes'.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| No finished refresh yet | "No market price" on each row; the note says prices haven't been loaded |
| No price for the wish | "No market price", no tag |
| A collectible type with no price source | No market line, tag or note |
| The price is in another currency than the account's | Written with its code; no tag; the currency sentence in the note |
| A price row of a printing the catalog lacks | Never read |
| `sort` with another value | Name order |
| Price sort over the limit | Name order and the line that says why |

## Supersedes

- [Spec 101](../101-market-price-display/spec.md) decision 8's "Nowhere else", as far as the wish list, which also shows a market price.
- [Spec 110](../110-keep-a-wish-list/spec.md) decision 10 and FR-3's "Must not: show a market price, a price tag … or a Market price sort": the interim screens end.
- [Spec 105](../105-wish-list-design-system/spec.md) decision 17's interim forms (the row and the page are the finished ones); decision 4's "the source and date of the prices are the footer's" (they are a note under the list, decision 6) and its two-currency sample's "$2.10", which is written with its code.
- `prices.md`'s "no sort or filter by price" (it records spec 101's and 119's non-goals for the collection), as far as the wish list's sort within its limit.

## Open Questions

None open. The coordinator ruled all three on 2026-12-24, each as recommended: 1 (a), 2 (a), 3 (a). They are kept as asked; the maintainer may veto them before the merge.

1. **Sort by market price (decision 7).** The issue's text doesn't name it; spec 094 decision 10 and spec 105 decision 17 give it to this issue. (a) Build it, with the limit of 1,200 wishes (recommended). (b) Build it with no limit and accept that one request can read prices for every wished printing. (c) Leave it out and open a follow-up issue.
2. **The sort's direction (decision 7).** (a) Cheapest first, unpriced last (recommended: the list is read "what can I buy now"). (b) Dearest first.
3. **Where source and date go (decision 6).** (a) A note under the list, as the collection table (recommended). (b) A line in the app's footer.

## Out of Scope (Future Considerations)

- #493 (history for wished printings), and spec 094's Out of Scope.
- A filter for wishes at or under their price.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | Approved (Gate A, 2026-12-24). First draft from #491, spec 094, spec 101, spec 105 and spec 110; review round 2 (APPROVE WITH CHANGES: 5 minor, 4 nits) folded in; review round 1 (REVISE: 1 blocking, 4 major, 13 minor, 2 nits) folded in: a limit on the price sort, other-language printings that add nothing are not read, a retired twin is shown as the reader rules it, the note is built from the rows shown, named finishes of any-printing wishes are listed ones, the currency order, the read before rendering, and the guards and documents |
