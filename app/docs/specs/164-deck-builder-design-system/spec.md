# Feature 164: Design System: the Deck Builder

**Type:** architectural
**Status:** Approved
**Version:** 1.0.1
**Created:** 2026-12-26
**Last Updated:** 2026-12-26
**Depends on:** spec 060 (the deck components), spec 080 (the reduced-motion block), spec 113 (households and their words), spec 142 (borrowed copies)
**Branch:** `164-deck-builder-design-system`
**Issue:** [#347](https://github.com/plainprogrammer/Collector/issues/347)
**Plan:** retired in `81aa0a285742e2e2606ea2e5664aa4bab669c0e9`; read it with `git show 81aa0a285742e2e2606ea2e5664aa4bab669c0e9^:./docs/specs/164-deck-builder-design-system/plan.md`
**Frozen:** the current rules are in the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

The deck builder ([design](../../superpowers/specs/2026-11-12-deck-builder-design.md), reviewed mock-ups beside it) changes what the deck screens look like and how they behave, and the design system describes none of it. A feature issue that started now would invent its own tags, rows, bars and words, and the builder would be settled one screen at a time. This feature settles the patterns first, so that planned cards (#348), build mode (#260) and the issues after them build from them.

## Goals

- The design system states the deck builder's rules and vocabulary.
- Every component the issue lists has a document, CSS and a preview at phone and wide widths in both themes.
- The three kinds of slot not held (proxy, to pull, to get) read apart without colour, in both themes.
- No page the app serves today looks different.

## Non-Goals

- Any route, controller, model, view, helper or script of the app.
- Planned cards (#348), build mode (#260), the grid on the reading page, the pull list's actions, and every other behaviour. A component here is drawn, not built.
- A change to the reading deck page or to any existing component's look.
- The questions the design leaves to later issues (the design's "Left to other specs" list), except where drawing a component needs an answer; each answer taken here is in Decisions.

## Users and Context

**Primary users:** the authors of the deck builder's feature issues (people and agents), who build from the documents, CSS and previews.
**Secondary users:** the maintainer, who reviews the previews by eye. In the end, a collector building a deck on a phone or a computer.
**Usage context:** read before a deck builder view is written; the previews are opened in a browser at two widths.
**User mental model:** "Build" to change a deck and "Done" to leave. A card is cut, moved, pulled from a place or still to get.

## Decisions

The issue's list is the scope. The maintainer's rulings (build mode is a mode of the deck page with "Build" and "Done" and the reading page unchanged; buttons take every action and a swipe only browses, with Previous and Next beside it; 44px buttons on a phone; the dashed tag for proxies alone, "To pull" solid and "To get" dotted, each with its word and a count) are not restated as decisions. The mock-ups are the reference for layout; where this spec departs from them it says so here. "Under 640px" and "from 640px" mean the viewport; "under 992px" and "from 992px" mean the page container.

**Tags**

1. **The word carries a tag's meaning.** "To pull" has a 1px solid outline, the same outline as the existing "Borrowed" tag (spec 142); the two are told apart by their words, as design decision 18 rules. "To get" has a 2px dotted outline, because 1px dots read as a thin solid line. Both are drawn as tall as the Proxy tag, with its type, never filled and never coloured.
2. **The dashed outline is unchanged elsewhere.** The market price's "English printing" tag (spec 101) already has a dashed outline and keeps it: it is not a plan tag, and no existing page changes.

**Layout**

3. **Two layouts, one switch.** Under 992px one zone is on screen, chosen by the zone tabs. From 992px (the width `DeckPage` uses for its shape panel) the zones are columns with the shape panel beside them. A column is at least 300px; a zone that doesn't fit goes on the next row. So the third zone of a format wraps below, as the two-column mock-ups leave room for. The shape panel and its phone fold are not drawn under 992px: the summary stands in for them. The count block is the builder's own and is one element in both layouts: a strip at the top under 992px, and from 992px the head of the second column, with the collectible's panel under it. A collectible with no panel still has it.
4. **The chrome switches at 640px,** as the app shell does: under it "Done" is in the app bar and the cuts line is in the bar at the foot; from it both are in the page head. The deck's name in the phone app bar is one line, cut with an ellipsis; the page's heading stays for assistive technology.
5. **What stays in view** is the app bar, the count block and the bar at the foot, and while Add cards is open from 992px the one-line count above the columns. The zone tabs and the find and switch row scroll with the page. On a viewport under 560px high the count block scrolls too; the foot bar always stays, so the last action and its "Undo" are never out of reach. Where the bar would leave a focused control no room there, a line other than the last action gives way.
6. **The bar at the foot is a part of the shell,** between the page's main content and its footer, not inside the page container. At the end of a page it therefore sits above the footer's lines and covers nothing; while scrolling it floats above the tab bar. It holds, in this order: the last action, One card's buttons, the cuts line with "Add cards" (under 640px). Each of the three is one line: text that doesn't fit is cut with an ellipsis and stays whole to assistive technology. So the bar's height is known, and the scroll clearances of decision 7 are set from it.
7. **Focus is never hidden** under the summary or the foot bar, and a "…" menu opened near the foot scrolls clear of the bar, as it does of the tab bar (spec 074).

**Summary and curve**

8. **The summary has two forms.** In the List view: the count, the owned, proxy and planned split, the average and what is left, and a small curve. In the Cards and One card views: one line, the count, the average and what is left, as the mock-ups draw it.
9. **The count's words.** The count is the deck's main count against the format's target, whichever zone is on screen: "Main 62 of 99". Under an exact or a minimum target it adds "37 to go"; at the target nothing; above an exact or a maximum target "4 over"; above a minimum nothing. With no target it is "Main 62" alone. Other zones' targets ("Sideboard 11 of 15") are in the shape panel and in the one-line count above the columns, not in the phone strip.
10. **The small curve follows the Charts rule,** so unlike the mock-up it has a count above each column and a caption naming the two fills.
11. **The curve's hatched fill means a slot not held:** proxies and planned cards together, in one part, with the split given in text. It means the same wherever the shape panel is drawn (#348 counts planned cards with proxies). Where a deck holds planned cards the legend's hatched entry reads "Not held 6" in place of "Proxy 6", with the split in the text beside the count; build mode's panel draws that form, and #348 owes it on the reading page. A borrowed copy is a card on the table and keeps the outline-only part it has had since spec 142; when a deck holds any, the split names it ("2 borrowed") after "owned".

**Controls**

12. **The view switch is the existing `ViewSwitch`** with "List", "Cards" and "One card" in words. It offers the views that are built, and is not drawn while there is one. The mock-ups tint the pressed choice; the design system's pressed choice is filled `brand`, and it stays.
13. **The zone tabs are links,** not a switch. The current one carries `aria-current="true"` and is marked by a tint, a heavier weight and an underline bar, so not by colour alone. Three tabs that don't fit one line wrap to a second; a tab keeps its name and count together.
14. **44px under 640px at any pointer, and on a coarse pointer at any width:** every build mode button, the find and search fields, the switch and tab choices, menu items, the stepper's buttons and the back arrow. "Change", "Undo" and "Close" are small ghost buttons, not bare text links as some mock-ups draw them. A card's name stays a text link, as in the zone tables.
15. **A row's short and long move labels.** "Move to Main" in a row under 992px, "To Main" in columns, tiles and One card, as the mock-ups draw them. Where a row's buttons don't fit one line they wrap, the stepper on a line of its own. A button's accessible name is its visible words, the card's name, and its set and number ("Cut: Evolution Sage, WAR · 159"), so two printings differ; the stepper's are "One fewer: …" and "One more: …". A button that can't act is disabled.
16. **"…" under 640px, "More" from it** for an Add cards result's other actions, as the design system's Mobile rule already draws a "…" menu.

**One card**

17. **One card shows one zone at every width.** From 992px it keeps the zone tabs and draws the card in a centred column beside the shape panel. No mock-up shows it wide.
18. **A swipe can never leave the buttons behind.** The card row does not scroll until the building feature's script turns scrolling on; until then Previous and Next are links to the neighbouring card, and at an end the link is replaced by a disabled button. Scrolling is turned on by `c-onecard--swipe`. The same script keeps the name, tags, position and the foot bar's buttons on the card in view. A preview shows the unscrolled state.
19. **The card gives way to the screen:** 220px wide at most, smaller on a short viewport, never under 140px.

**Add cards, pull list, words**

20. **One Undo line.** The last action is one line in the foot bar ("Cut Evolution Sage to Bulk box 2." with "Undo"); the next action replaces it. Add cards uses the same line ("Added Karn's Bastion to Considering.").
21. **Add cards is one component in two places:** a page of its own under 992px, and from 992px a panel left of the zones, with the shape panel hidden and the count in one line above the columns. It has no "Done", departing from the mock-up, because "Done" means leaving build mode. Under 640px its way out is the app bar's back arrow; from 640px it is "Close" in its heading, page or panel.
22. **The way in.** Under 640px "Add cards" is in the foot bar. From 640px each zone ends with a search field, "Add a card to Considering". The pull list link ("Pull list: 3 to pull, 1 to get") is the shape panel's "Still needed" part from 992px and a line after the zones under it. "Check deck" is in the head from 640px; on a phone it is not in build mode.
23. **The pull list is one column,** at most 720px wide at any width, with the mock-up's foot line and "Scan into deck" button; where that button goes is #354's.
24. **No new token and no new motion.** The card row snaps with no smooth scrolling.
25. **In the household collection** the builder's words follow spec 123 and spec 127: "Add my copy" reads "Add a household copy", "My free copies" reads "Free household copies", "Free in your collection" reads "Free in the household collection", "Your 1 copy is in …" reads "The household owns 1; it is in …", "You own none." reads "The household owns none.", "where your free copies are" reads "where the household's free copies are", and every last-action line names the collection ("Cut Evolution Sage to Bulk box 2 in the household collection.").

## User Stories

### Story 1: Rules and words

**As a** feature author
**I want** the builder's rules and words in the design system
**So that** every builder screen behaves and speaks the same way

**Acceptance criteria:**

- [ ] **AC-1.1** Given the design system's README When its Decks section is read Then it says that build mode is a mode of the deck page entered with "Build" and left with "Done", that the reading page is unchanged, that buttons take every action, and that a swipe only browses and always has Previous and Next buttons.
- [ ] **AC-1.2** Given the same section When its vocabulary is read Then it defines build mode, cut, the cuts place ("Cuts go to …"), planned, "To pull", "To get" and pull list, and says that planned cards are never counted as owned.
- [ ] **AC-1.3** Given the README's Charts rule When read Then it says that in a deck's curve the hatched part is every slot not held, proxies and planned cards together, and that the split is given in text.
- [ ] **AC-1.4** Given the README's Households words When read Then they give the household forms of the builder's sentences (decision 25).

### Story 2: The plan tags

**As a** collector
**I want** "To pull" and "To get" to read apart from "Proxy" and from each other without colour
**So that** I know what I still have to fetch and what I still have to buy

**Acceptance criteria:**

- [ ] **AC-2.1** Given the three tags side by side in each theme When their styles are computed Then "Proxy" has a dashed outline, "To pull" a solid one and "To get" a dotted one, the three boxes are the same height, and none has a fill.
- [ ] **AC-2.2** Given each tag on each surface it is drawn on (page, raised and sunken) in the dark theme and in the light theme When the contrast of its outline and of its text against that surface is computed Then the outline is at least 3:1 and the text at least 4.5:1.
- [ ] **AC-2.3** Given a "To get" tag When its markup is read Then it holds the words "To get" and a count, and the same holds for "To pull" with "To pull".

### Story 3: The build mode shell

**As a** collector on a phone or a computer
**I want** the count to stay in view, one zone at a time on a phone and the cuts place named
**So that** I can change a deck without losing my place

**Acceptance criteria:**

- [ ] **AC-3.1** Given the shell at a 360px viewport in each theme, with tabs "Considering 1,234", "Main 62" and "Commander 1", When it is laid out Then nothing makes the page scroll sideways, one zone is shown, every tab is in view with its name and count, and only the current tab carries `aria-current="true"`, a heavier weight and an underline bar.
- [ ] **AC-3.2** Given the List view at a 360 × 640 viewport, scrolled to the middle of a long zone, When the boxes are measured Then the summary is wholly in the viewport below the app bar, the foot bar is wholly in the viewport above the tab bar, and, with a last action and 60-character names, at least 240px are free between them.
- [ ] **AC-3.3** Given the same page scrolled to its end When the boxes are measured Then the last row and the footer's lines are not covered by the foot bar or the tab bar.
- [ ] **AC-3.4** Given the List or Cards view in a page container of 992px or more When laid out Then every zone is shown in a column at least 300px wide, the zone tabs and the summary strip are not shown, and the shape panel is beside the columns.
- [ ] **AC-3.5** Given the shell under 640px When laid out Then "Done" is in the app bar, the cuts line with "Change" is in the foot bar, and each appears once to assistive technology; from 640px both are in the page head.
- [ ] **AC-3.6** Given the summary's small curve When read Then it has a count above each column, a caption naming the fills, and a text alternative giving the count at each mana value and what hatched means.
- [ ] **AC-3.7** Given a last action When the foot bar is drawn Then it says what was done in a status region and offers "Undo".
- [ ] **AC-3.8** Given a 60-character deck name, place name and card name and the counts "Main 1,234 of 99" at a 360px viewport, at 640px and in a 992px container When the shell is laid out Then nothing makes the page scroll sideways.
- [ ] **AC-3.9** Given the List view at a 360 × 640 viewport When focus moves by keyboard through every row Then no focused control is under the summary or the foot bar.
- [ ] **AC-3.10** Given a viewport under 560px high When the page scrolls Then the summary scrolls with it and the foot bar stays in view; and at 640 × 360, and at 639 × 360 where the foot bar can hold all its lines, with the foot bar as full as the view draws it, a focused control of a row or of One card is wholly visible between the app bar and the foot bar.
- [ ] **AC-3.11** Given a page container of 992px or more When laid out Then the count against the target heads the second column, with and without the collectible's panel under it; with Add cards open the one-line count stays in view as the page scrolls. With Add cards closed the count also stays in view while a long column scrolls, both with a shape panel taller than the viewport and with no panel.

### Story 4: The build row

**As a** collector
**I want** a visible Cut and move button on every card, and a count stepper where the format allows several copies
**So that** I never need a gesture or a menu to change a deck

**Acceptance criteria:**

- [ ] **AC-4.1** Given a row for a one-copy format When drawn Then it has "Cut" and a move button and no stepper.
- [ ] **AC-4.2** Given a row for a several-copies format When drawn Then it also has a stepper with a button for one fewer, the count, and a button for one more, each with an accessible name giving the card, set and number.
- [ ] **AC-4.3** Given a row with a 60-character name, a stepper at 9,999, the "Proxy", "To pull", "To get" and "Borrowed" tags, a legality marker and a free copy's place, at a 360px viewport, in a 300px column and in one of three zones at 992px, When laid out Then every part is shown and nothing overflows.
- [ ] **AC-4.4** Given every control decision 14 lists, in every build mode component, at a 360px viewport with a fine pointer, and again on a coarse pointer at a wide width, When measured Then each is at least 44px high, and each button at least 44px wide.

### Story 5: The Cards and One card views, and finding a card

**As a** collector
**I want** to see the cards as cards, one at a time when I want to look hard, and to find one by name
**So that** I can decide what to cut

**Acceptance criteria:**

- [ ] **AC-5.1** Given the Cards view at a 360px viewport When laid out Then tiles stand two across, each with its image (or its name where there is no image), name, set and number, tags and buttons, and nothing overflows.
- [ ] **AC-5.2** Given the One card view at a 390 × 844 viewport with no last action When it loads Then the card, part of its neighbours, Previous, Next, the name, the set and number with its tags, the position ("card 12 of 48"), "Cut" and the move button are all in view.
- [ ] **AC-5.3** Given the One card view at a 360 × 640 viewport, and at 390 × 844 with a last action, When the page is scrolled until the card is just under the summary, or as far as it goes, Then the same parts are in view together, and the card is at least 140px wide.
- [ ] **AC-5.4** Given the One card row as served Then it does not scroll; with `c-onecard--swipe`, it snaps one card at a time (`scroll-snap-type: x mandatory`, `scroll-snap-stop: always`), keeps a sideways swipe to itself and uses no smooth scrolling.
- [ ] **AC-5.5** Given the view switch and the find box at a 360px viewport When laid out Then the switch offers "List", "Cards" and "One card" with one pressed, the find box is labelled "Find in Considering" (the zone on screen), and nothing overflows; from 992px its label is "Find in this deck".

### Story 6: Add cards

**As a** collector
**I want** to add from my free copies or from the whole catalog without leaving build mode
**So that** I can fill a deck with what I own first

**Acceptance criteria:**

- [ ] **AC-6.1** Given Add cards When drawn Then it names where cards go ("Adding to Considering" with "Change"), has a search field and a switch between "My free copies" and "All cards", and results in two groups, "Free in your collection" and "Not free or not owned", each with its count.
- [ ] **AC-6.2** Given a result with a free copy When drawn Then it says where the copy is, its first action is "Add my copy" and its other actions are behind "…" or "More"; given one with no free copy, it says "You own none." or where the copies are, and its first action is "Plan it".
- [ ] **AC-6.3** Given Add cards at a 360px viewport and in a page container of 992px or more When laid out Then it is a page of its own in the first and, in the second, a panel left of the zones with the shape panel hidden and the one-line count above the columns, and nothing overflows.
- [ ] **AC-6.4** Given a result's "…" menu opened on the last result at a 360px viewport When it is scrolled into view Then its list is wholly above the foot bar.
- [ ] **AC-6.5** Given Add cards at a 640px viewport, where it is a page of its own, When laid out Then its heading has "Close".

### Story 7: The pull list

**As a** collector
**I want** the cards to fetch grouped by where they are, then the cards to get
**So that** I can walk my shelves once

**Acceptance criteria:**

- [ ] **AC-7.1** Given the pull list When drawn Then its head gives both counts ("5 to pull · 2 to get"), "To pull" lines are grouped under their place with the group's count, each with name, set, number, finish, count and "In the deck", and a "To get" group follows with no action on its lines.
- [ ] **AC-7.2** Given a "To get" line When a copy is held by another deck Then the line says so as "Deck › Zone", naming each place when there are several ("Your 2 copies are in Izzet Tempo › Main and Atraxa counters › Considering."); otherwise it says "You own none."
- [ ] **AC-7.3** Given the pull list at a 360px viewport and wide When laid out Then nothing overflows and every "In the deck" button is at least 44px high at 360px and on a coarse pointer.

### Story 8: Evidence, and nothing else changes

**As a** maintainer
**I want** to see every component at two widths in both themes, and no existing page changed
**So that** I can approve the patterns by eye

**Acceptance criteria:**

- [ ] **AC-8.1** Given the previews When opened at 390px and at 1280px, in the light theme and with `?theme=dark`, Then each component in this spec is shown, and screenshots of all four are in this spec's folder and listed in the pull request.
- [ ] **AC-8.2** Given each preview at a 360px viewport When measured Then the page does not scroll sideways; the measurements are recorded in `verification.md`.
- [ ] **AC-8.3** Given the CSS this feature adds When read Then every selector names a class this feature introduces; no block holds a colour literal or `!important`; every rule that sets a size is `border-box`; every block stands before the reduced-motion block; and the existing guards of the stylesheet still pass.
- [ ] **AC-8.4** Given the app's views, helpers and scripts When searched for the classes this feature introduces Then none of them is used.

## Functional Requirements

### FR-1: Rules and vocabulary

The design system's README states the builder's rules (AC-1.1), words (AC-1.2), the curve's reading (AC-1.3), the household forms (AC-1.4) and the 44px rule for build mode, and lists the new components.

**Must:**
- Keep "dashed means proxy" true of the plan tags.
- Define each word once, in the Decks section.

**Must not:**
- Name a format or a collectible in a rule or a definition. Samples may.
- Change what the README says of the reading page.

### FR-2: Plan tags

"To pull" and "To get" stand beside the proxy tag (Story 2).

**Must:**
- Carry the word and the count.
- Be told apart from each other and from "Proxy" without colour.

**Must not:**
- Be a fill, take a colour, or use a dashed outline.
- Be shown with a count of zero.

### FR-3: The build mode shell

The summary, the zones, the cuts line, the last-action line and the head or app bar (Story 3).

**Must:**
- Keep the summary and the bar at the foot in view while the page scrolls.
- Work at 360px with nothing overflowing.
- Draw the empty zone in all three views, the unset cuts place, and the over-target and no-target counts.

**Must not:**
- Depend on hover or a gesture.
- Show the split by colour or hatch alone.
- Draw a part only the collectible provides (curve, average, cost, type groups, legality marker) as if every collectible had it: each document marks them, and the layout holds without them.

### FR-4: The build row, tile and One card

A card in the List, Cards and One card views (Stories 4 and 5).

**Must:**
- Give every card a visible "Cut" and move button.
- Give a stepper only in the several-copies form.
- Name the card in every button's accessible name.

**Must not:**
- Let a swipe cut, move or add, or leave a button pointing at a card that is off screen.
- Hide an action behind a long press or a hover.

### FR-5: The view switch and the find box

**Must:**
- Offer "List", "Cards" and "One card" in words (those that are built), one pressed.
- Label the find box with what it searches.

**Must not:**
- Restyle the existing view switch.

### FR-6: Add cards

(Story 6.)

**Must:**
- Say where a card will go before it is added.
- Say what the collector has of each result, in text.
- Give one first action per result and put the others behind one menu.

**Must not:**
- Offer "Add my copy" where no copy is free.
- Use a proxy as a first action.

### FR-7: The pull list

(Story 7.)

**Must:**
- List "To pull" grouped by place, then "To get".

**Must not:**
- Give a "To get" line an action that says the card is in the deck.

### FR-8: Previews

**Must:**
- Show each component with the app's own stylesheets, at phone and wide widths, in both themes.
- Use placeholder card images that carry the card's name, and no card art. A result's small thumbnail is blank, with the name beside it.

**Must not:**
- Link to anything outside the repository.

## Design and Contracts

### Data Model

None. No table, column or setting changes, and the export format is unchanged.

### Interface Contracts

The contract is the class names and the markup in each component's document. All CSS is in `app/assets/stylesheets/wyrms_hoard/additions.css`, in blocks headed "(spec 164)", before the reduced-motion block, built on existing tokens. A comment in those blocks names no spec number the file's guards count (019, 021, 023, 087, 101).

| Document (under `docs/design-system/components/`) | Classes | Previews (wide, and `…Phone`) |
|---|---|---|
| `PlanTags` | `c-topull`, `c-toget` | `PlanTags.html` alone, and in every build mode preview |
| `BuildMode` | `c-shell--build`, `c-build` (with `--one`, `--adding`), `c-buildsum` (with `--compact`), `c-zonetabs`, `c-buildzone`, `c-buildbar`, `c-cuts`, `c-lastaction`, `c-appbar--build` with `c-appbar__title`, `c-curve--mini` | `BuildMode` |
| `BuildRow` | `c-buildgroup`, `c-buildrows`, `c-buildrow`, `c-stepper` | in `BuildMode` |
| `DeckCardTile` | `c-buildgrid`, `c-buildtile` | `BuildCards` |
| `OneCard` | `c-onecard` (with `--swipe`) | `OneCard` |
| `BuildTools` | `c-buildfind` (holding the existing `c-seg`) | in every build mode preview |
| `AddCards` | `c-addcards`, `c-result` | `AddCards` |
| `PullList` | `c-pull` | `PullList` |

The building feature puts `c-shell--build` on `<body>`, as `c-shell--focused` is put there. The foot bar is a child of the body between `<main>` and the footer.

Existing components used as they are: `AppHeader`, `TabBar`, `Button`, `Menu`, `Input`, `ViewSwitch`, `ManaCost`, `ProxyTag`, `DeckShape` (its hatched part carries proxies and planned cards, decision 11), `ItemTile`'s placeholder image. `ProxyTag`, `DeckShape` and `ViewSwitch` documents each gain a line pointing to the builder's.

Each document gives: what it is, its markup, its states, its phone and wide layouts, its accessible names and roles, which parts come from the collectible, what script (if any) the building feature owes, and what it leaves to that feature.

The previews' sample decks, names, places and counts are samples, not contracts, and their links go nowhere. No route or parameter is a contract: how build mode and the chosen view appear in the URL is for #260.

## Non-Functional Requirements

### Performance

No new asset, font or script. The CSS added is static rules.

### Security

None: nothing is served that was not.

### Accessibility

Tags, tabs and charts read without colour (AC-2.1, AC-3.1, AC-3.6). Controls are 44px on a phone and on any coarse pointer (AC-4.4). A focused control is never hidden (AC-3.9). Every swipe has buttons. Text is at least 4.5:1 and outlines and fills at least 3:1 against their surface in both themes. The reading order follows the visual order, with two exceptions from 992px: the count and its panel, drawn beside the zones, are read before them, as on the deck page; and "Check deck", "Done", the count and its panel are read before the find and switch row drawn beside the title.

### Hosted door

No data is read, stored or fetched; nothing changes for the four rules.

## Error Scenarios

| Scenario | Expected behavior |
|----------|-------------------|
| A zone holds no card | The zone shows a sentence in place of rows or tiles ("No cards in Considering yet."); its tab shows 0; One card draws no Previous, Next or card buttons. |
| No cuts place is set | The cuts line reads "Cuts go to no location" with "Change" (#260: a cut copy then has no location). |
| The find box matches nothing | The zone says "No cards match “…”." |
| A search in Add cards finds nothing | The panel says "No cards match “…”." and keeps the field and switch. |
| Nothing is planned | The pull list says "Nothing to pull or get." with no groups. |
| One card holds a single card, or is at an end | A button that can't act is drawn disabled. What follows the last card is for #352. |
| An image is missing | The placeholder shows the card's name. |

## Supersedes

Nothing. Spec 060 FR-1 ("`c-proxy` is used for proxies and nothing else") stays true.

## Verification

- `spec/design_system_files_spec.rb` gains checks of the spec 164 blocks (AC-8.3).
- A system spec, `spec/system/design_system_deck_builder_spec.rb`, puts each component's markup, kept in one support module (`spec/support/deck_builder_markup.rb`), into a real page, shell parts outside `main`, and measures it at the viewports the criteria name, in both themes, with and without the coarse-pointer rules (AC-2 to AC-7). Each kind of measure has a case that shows it can fail. That the documents' markup matches the module is checked by reading.
- A throwaway browser run, not committed, opens every preview at 360, 390 and 1280px in both themes, records its overflow and button measurements and takes the screenshots (AC-8.1, AC-8.2). The screenshots and the figures are committed here.
- Documents are verified by reading, with the lines quoted in `verification.md` (AC-1, AC-8.4's search); no test reads a document or a preview.

## Open Questions

None.

## Out of Scope (Future Considerations)

- How build mode, the zone, the view and the cuts place are kept (URL, preference, session): #260 and the issues after it.
- Finding (#350), the Cards view (#351), One card (#352), Add cards (#353) and the pull list (#354) as behaviour.
- Offering a household copy in Add cards to a member working in their own collection (spec 142's borrowing), and the words for a copy that is lent out: #353.
- Where "Change" opens the place picker, and the move button when a format has more than one other zone beside Considering: #260.
- What Cut and the move button do, and whether they are offered, on a row holding only borrowed copies: #260 (a borrowed copy changes only by a return, spec 142).
- Tile sizes, type groups in the grid, the handling of a card with no image beyond the placeholder: #351.
- The deck from a pasted list, the commander start and the suggestions place (design decisions 21, 22, 25).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-26 | Initial approved spec (Gate A, the coordinator under the maintainer's delegation), after two review rounds; AC-3.10 and AC-3.11 extended at approval |
| 1.0.1 | 2026-12-26 | Accessibility: the reading-order sentence names its two exceptions from 992px (found by the plan review) |
