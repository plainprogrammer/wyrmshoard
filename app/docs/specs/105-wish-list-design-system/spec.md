# Feature 105: Design System: the Wish List

**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-23 (no third review round)
**Version:** 0.3.2
**Created:** 2026-12-23
**Last Updated:** 2026-12-23
**Depends on:** [spec 094](../094-wish-list/spec.md) (decisions 1, 3, 7 and 9 to 10; spec 094 records only its decisions 1 to 6 as ruled; decisions 7 to 10, which #488 itself cites for the navigation, are followed here as drafted, unreviewed and not ruled: see Open Questions), [spec 060](../060-deck-components/spec.md) (the pattern this spec follows: components, previews and a browser proof, before any view), [spec 021](../021-unowned-tile-marker/spec.md) (`UnownedTile`), [spec 057](../057-deck-design-rules/spec.md) (navigation: a new section starts in More)
**Branch:** `105-wish-list-design-system`
**Plan:** retired in `d51b5e1e9d30b94d599be28ec46799c1d603bb4a`; read it with `git show d51b5e1e9d30b94d599be28ec46799c1d603bb4a^:docs/specs/105-wish-list-design-system/plan.md`
**Issue:** [#488](https://github.com/plainprogrammer/wyrmshoard/issues/488), build issue 1 of spec 094, for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Frozen:** the current rules are in the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.3.2 | 2026-12-23 | Found in the screenshots: the card page's line added its margins to the card body's `space-6` flex gap and floated 32px under the head and 40px above the stats; decision 12 now says the gap supplies the room and the line pulls up by `space-4`. No criterion changes |
| 0.3.1 | 2026-12-23 | Found by the plan review: the flash's status line (`div#status`) is a sibling before `main` in the layout, so a rule scoped to `.c-wishes` cannot reach it. The status rule is `body:has(.c-wishes) .c-status__message`, as the Locations page's back button is (`additions.css`, spec 029); FR-1 says so. No criterion changes |
| 0.3.0 | 2026-12-23 | Spec review round 2 (0 blocking, 5 major, 12 minor, 3 nits) fixed: the four form pages and the Wishlist carry a page class `c-wishes` with its rules listed (FR-1); the header's padding step is unconditional and *F*, *W* are defined (decision 10); Got it's chooser lists only printings that come in the wish's finish (decision 15); the interim form is a document matter only (decision 17); the sample rows' two slips are corrected; one-sentence result lines; the missing-image slot, the menu names, Edit, the count with a pager, the guard details and the stale documents are stated |
| 0.2.0 | 2026-12-23 | Spec review round 1 (3 blocking, 14 major, 9 minor, 3 nits) fixed: the six-link header is settled here (a scoped rule and a measured band, decision 10; the old sixth-link example becomes a seventh-link one); the add form follows spec 094's two printing choices with "Any printing" the default (decision 8); Got it, Edit and Remove get their own decisions (decisions 15 and 16); every row state is a table (decision 4); the card page's line is a class of this spec's block (decision 12); the CSS block's heading, position and guards are stated (FR-1); worst-case widths and names corrected (313px; 141 and 200 characters); a Supersedes section, a Verification mapping, the per-file screenshot list, interim row forms and the hosted-door paragraph added |
| 0.1.0 | 2026-12-23 | First draft from #488, spec 094 and the design system as it stands |

## Problem Statement

The wish list ([spec 094](../094-wish-list/spec.md)) is built by six issues after this one, and each builds a view: the Wishlist page, the add form, Got it, prices on a row. The design system has none of it: no wish row, no way to say "the market is at or under your price", no add form, no Got it page, and no Wishlist in the navigation. An agent building #489 would invent them, and the first invention would become the pattern. Spec 060 drew the deck components before the deck views for the same reason.

This spec draws the wish list with the real CSS before any view exists: component documents, the CSS they need in `additions.css`, and a preview of each screen at 1280px and 390px in both themes, proved in a browser. It changes documents, one stylesheet, previews and specs. It changes no view, helper, route, model, query, export or migration, and the live navigation is untouched (decision 9).

> **Terms.** *Wish*, *any printing*, *price you'd pay* and *Got it* are spec 094's. A *wish row* is one wish on the Wishlist page. The *market price* is what the price reader of [#369](https://github.com/plainprogrammer/wyrmshoard/issues/369) will return; here it is sample text.

## Goals

- The wish list's parts are documented in `docs/design-system/components/` with the markup an agent copies and the rules it keeps: `WishlistPage`, `WishRow`, `AddToWishlist` (which also draws Edit and Remove) and `GotIt`.
- Wishlist is drawn in the navigation where spec 094 decision 10 puts it: after Locations in the wide header, and in More on phones; the header's room for six links is solved and measured.
- The wish row is drawn in every state spec 094 names (decision 4's table).
- The CSS the parts need is in `wyrms_hoard/additions.css`, in tokens and `c-*` classes only, under headings of its own, and proved in a browser.
- Each screen is previewed at 1280px and 390px in light and dark, and the screenshots are in the verification document.

## Non-Goals

- Any view, helper, route, model, table, query, export or migration: [#489](https://github.com/plainprogrammer/wyrmshoard/issues/489) builds the first. The previews are static HTML with sample text.
- The live navigation. The app's `_appbar`, `_tabbar` and More page do not change here; the live header and More get their Wishlist link with the page, in #489 (decision 9). The header's CSS for six links does land here, inert until a header has six links (decision 10).
- Prices as data: the reader is #369's, the wish row's use of it #491's. The previews show sample figures.
- Charts, price history, alerts, a total cost to complete, a set checklist, and a grid of wishes (not in spec 094's scope; decision 2).
- The printings page's "Add to wishlist" item: it is the menu item `ItemPage` already draws, on another page, and #489 places it.
- A token change, a new ADR (decision 13) and a new icon file.

## Decisions

Spec 094 ruled the scope. These are the design calls it leaves, for the reviews and Gate A to confirm.

1. **Four new documents and a set of changed ones.** New: `WishlistPage` (the screen), `WishRow` (one wish, its states and the "At or under your price" tag), `AddToWishlist` (the add form, with Edit and the Remove confirmation) and `GotIt` (the Got it pages and their result line). Changed, one or a few lines each: `AppHeader`, `MorePage`, `TabBar`, `ItemPage`, `ItemPagePhone`, `Badge`, `UnownedTile`, `ImageFit`, `TableActions`, `FilterSelect`, and the README (Navigation, Components, App additions, Iconography). The tag has no document of its own (decision 5).
2. **A wish row is a row, not a tile.** The Wishlist is a list: each wish carries two counts, two prices, a tag and a note, which a grid tile cannot hold in a readable line (spec 094's own sketch is rows, "one row per wish"). The row's image is a 56px-wide thumbnail shown whole (`ImageFit`: `object-fit: contain`, never cropped, faded, tinted or overlaid), and "You own 0" is said in words, as the tile says "Not owned". `UnownedTile` stays the tile for a card the collector doesn't own wherever a tile is shown (search results, printings), so its closing line, "A wishlist or set checklist built later uses this pattern, not the fade", is rewritten to say: a grid of wishes would use this pattern, and the Wishlist page of spec 105 is a list. #488's "tiles for a card not owned use `UnownedTile`" is read this way (Open Questions, 3).
3. **The row's anatomy.** A `ul.c-wishlist` of `li.c-wish`, inside `.c-collection` (the `collection` container the tables use). From 640px of that container: thumbnail, body, prices, menu, left to right. The body is the card's name (the link to its card page), a muted line with the printing and finish, the counts ("Want 4 · You own 1"), and the note as a muted line "Note: for the cube". The prices block holds "Market $3.10" (or "Market from $1.42", or "No market price" muted), "You'd pay $4.00" when there is one, and the tag. Below 640px of the container the thumbnail and body share the first line, the menu sits at the top end, and the prices block drops under the body. Every figure is `is-data` (mono), which needs its own rule outside a table or list (FR-1). The widest case a row has to hold is a 313px container (a 360px phone, less the classic scrollbar and the page's 32px of gutters, as spec 060 measured), and a row never scrolls sideways there.
4. **The row's wording and states.** The words are spec 094 decision 9's and its Error Scenarios': "Any printing", "Any finish", "Want N", "You own N", "Market $X", "Market from $X", "No market price", "You'd pay $X", "At or under your price", "Retired". The preview's rows, and `WishRow.md`'s table, are these (names are Magic samples):

   | Row | Printing line | Counts | Market | You'd pay | Tag | Note |
   |---|---|---|---|---|---|---|
   | Lightning Bolt | Any printing · Any finish | Want 4 · You own 1 | Market from $1.42 | none | none | none |
   | Sol Ring | C21 · 263 · Foil | Want 1 · You own 0 | Market $3.10 | You'd pay $4.00 | At or under your price | Note: for the cube |
   | Counterspell | MH2 · 267 · Any finish | Want 2 · You own 2 | Market from $1.05 | You'd pay $1.00 | none | none |
   | Swords to Plowshares | Any printing · Foil | Want 1 · You own 3 | Market from $2.10 | You'd pay $2.50 | At or under your price | none |
   | Mana Crypt | 2XM · 270 · Retired · Foil | Want 1 · You own 0 | No market price | You'd pay $40.00 | none | none |
   | Force of Will | ALL · 28 · Nonfoil | Want 9,999 · You own 1,204 | Market $62,000.00 | You'd pay $55,000.00 | none | none |
   | A card in two currencies | Any printing · Any finish | Want 1 · You own 0 | Market from $2.10 | You'd pay £3.00 | none (two currencies) | none |
   | A card with no image | Any printing · Any finish | Want 1 · You own 0 | Market from $0.25 | none | none | none |

   The tag shows only when both prices are present and in one currency; "You own" at or above "Want" is shown as is, with nothing marking it. The source and date of the prices are the footer's, once per page, not on a row (spec 094 decision 9). A named printing always shows its finish, "Nonfoil" included. A card with no image shows an empty, `aria-hidden` sunken slot at the thumbnail's 63:88 ratio (the table's precedent), not the tile's name-in-a-box fallback, which would not fit 56px. `.c-wish__image` states the ratio.
5. **The tag is a success badge with a longer label.** `c-badge c-badge--success` with the checkmark icon the Badge preview draws, the words "At or under your price" and no new class. It is a state with a status colour, which is what `Badge` is for; the one thing it stretches is `Badge`'s "one- or two-word label" (`Badge.html` already carries the three-word "Listed for trade"), so `Badge.md` gains the exception: a status that needs a clause may use it, and the label is never cut or wrapped inside. It is about 165px wide, so it fits a 313px row on its own line; the prices block may wrap it onto a line of its own. The words and the icon carry the meaning, never the colour alone. "Retired" is a `c-tag` after the printing, this spec's choice (the printings page writes it as muted text).
6. **The row's menu is `TableActions`' "…" `Menu`**: Got it, Edit, then after a separator Remove (danger, last, to a confirm page). The trigger's name carries the row, "Actions for Sol Ring, C21 · 263 · Foil" or "Actions for Lightning Bolt, any printing, any finish" (the name always carries the printing and the finish), because one card can be wished twice.
7. **The page.** `c-main c-page` with the collection's head pattern: `c-pagehead` with the title "Wishlist" and a muted `c-pagehead__stats` line "128 cards" (the number of wishes across all pages, not the rows shown; a wish for 4 is one card of the list); then a `FilterBar` with the name filter (a GET form with a "Filter" submit, as the collection's) and one sort select, "Sort" (Name, Market price, Newest), a `FilterSelect` use; the rows; then `Pager` ("Page 1 of 3"; it renders nothing for one page, so the sample list of eight draws it in a second part, the full list of 128). A filter that matches nothing says `EmptyState`'s "No cards match "zzz". Check the spelling or try part of the name." and keeps the bar. An empty list shows no bar: `c-empty` with "Your wishlist lists the cards you want. Search for a card and choose Add to wishlist." and a "Search cards" link (`EmptyState`'s rule that an empty page gives a next step; the maintainer's "one sentence on what the list is and where to add from" is the first sentence plus the link). The sort select's label "Sort" is visible text, as `FilterSelect`'s. The page has no actions in its head at any width. The Wishlist, the add, Edit, Remove and Got it pages carry the page class `c-wishes` on `main` (FR-1); the add, Edit, Remove and Got it pages mark no section current in the header, as the card page's own forms do not. Wishlist is the current section in the wide header; on a phone no tab is current while the page is open, as for Locations.
8. **The add form, `AddToWishlist`**, is a `Form` page in `ChoicePage`'s shape, like `AddToDeck`, under `c-appbar--detail`, heading "Add Lightning Bolt to your wishlist", with, in spec 094 decision 10's order: **Printing**, a fieldset of two `c-check` radios, "Any printing" (chosen) and "This printing, M10 · 146" (spec 094 decision 1: any printing and any finish are the defaults); **Finish**, one select, "Any finish" first (chosen) then every finish the card's printings come in, so nothing needs JavaScript and the server refuses a mismatch with the sentence below; **Quantity** (a number, 1); **Price you'd pay**, optional, with `lots/_form`'s currency prefix and "(USD)" label form and the hint "The most you would pay for one copy. Optional."; **Note**, optional, a text input of at most 200 characters, hint "Optional. Up to 200 characters." The actions are "Add to wishlist" (primary) and "Cancel" (secondary, back to the card). The refusals are `c-field__error` paragraphs tied to their field: "That printing doesn't come in Foil." under Finish (spec 094 AC-1.3's case; `AddProxy`'s "That finish isn't available for this printing." is its own), "Enter a number from 1 to 9,999." under Quantity, "Price must be a non-negative amount with at most two decimal places." under Price (`Lot::Form`'s form of sentence, with the field named for this form), and "Note must be at most 200 characters." under Note. After adding, the form returns to the card with `StatusMessage`: "Added Lightning Bolt to your wishlist." for a new wish and "You now want 3." for a merge (spec 094 AC-1.2); the preview draws both lines on the card page part of `ItemPage`'s family, not the Wishlist's.
9. **Navigation is drawn in the previews and documents, not the app.** `AppHeader.html` gets a sixth link, Wishlist, after Locations, and a second header with Wishlist current. `MorePage.html` (new; there was no More preview) draws the list with Locations, then Wishlist, then Currency and the rest, at phone width. `TabBar` is unchanged: five tabs, full, so Wishlist starts in More (spec 057 decision 6; spec 094 decision 10). The README's Navigation text changes from "Wishlist is planned" to the order Collection, Decks, Search, Scan, Locations, Wishlist, says the tab bar and More gain it as stated, and that the live header and More page gain the link with #489. The other full-screen previews keep five links, matching the live app until #489, and `AppHeader.html` says so (spec 057 decision 17's way). The live `_appbar`, `_tabbar` and More views do not change here.
10. **Six links fit through a scoped rule, written here.** Measured by the existing guard: a sixth link does not fit at 640px even with the mark standing in, and with the text wordmark (180.6px) five links first fit at 737px. A sixth link adds about 80px; one step of padding (`space-3` to `space-2`, 8px a link, 48px over six) gives some back. This spec adds, in a block of its own directly after the five-link block, "Header room for six links (spec 105)": for a header whose nav holds a sixth link (`.c-appbar:has(.c-appbar__nav > :nth-child(6))`) the links' padding is `space-2` at every width from 640px, and the logo mark stands in for the wordmark from 640px to *W*−1, where *F* is the first measured width at which six links fit beside the wordmark with that padding and *W* = *F* + 25px (the room spec 092 decision 14 allowed for five); the text wordmark returns from *W*. The padding step is unconditional because the arithmetic says six links at 640px beside the mark leave under the 25px of room; the plan's first task measures *F*, *W* and the spare at 640px, and the block's comment and `AppHeader.md` record them. If the spare at 640px is under 25px, it is accepted and the measured figure recorded (a header that fits has fit; the 25px is the room the wordmark's swap point keeps, not a requirement at 640px); if six links do not fit at all at 640px with the step, the plan stops and asks. The rule is inert in the live app, whose header has five links, so no live header changes, and it overrides nothing of the export's for a five-link or visitor header. This supersedes spec 092 decision 14 for a six-link header only, and the guard example that says a sixth link does not fit (`design_system_deck_rules_spec.rb`, spec 062 AC-4.2) changes in this pull request to say a seventh link does not.
11. **Wishlist's icon is the bookmark the card page's menu already draws** (`M6 3h12v18l-6-4-6 4z`, 24px viewBox, stroke 1.5). The wide header and More are text only, so the icon stays on the "Add to wishlist" menu item. The README's Iconography lists it as the wishlist's.
12. **The card page says it is on the list.** A muted paragraph `c-wish__onlist` in `ItemPage`'s body, between the head and `c-stats`: "On <a>your wishlist</a>: want 2" (the link text is "your wishlist", to the Wishlist; the number is the sum of the card's wishes, whichever printing they name). It is a class of the block in FR-1 (muted `ink-muted`; it sits in the card body's flex column, whose `space-6` gap gives the room, so a top margin of minus `space-4` leaves 8px under the head and the gap below, as the screenshots showed 32px and 40px when margins were added to the gap; links in the app's link colour); `ItemPage.md` and both `ItemPage` previews (which stay identical, as spec 060 AC-7.4 requires) draw it.
13. **No ADR (my call).** The design system is the project's own, in code (spec 057 decision 12); no part of this has an alternative with a cost beyond the page, and the new rules are lines in the documents.
14. **Previews follow spec 060's convention.** A screen has `Name.html` and `NamePhone.html` holding the same markup; a part (`WishRow`) has one file showing the part at both widths. New: `WishlistPage`, `WishlistPagePhone`, `AddToWishlist`, `AddToWishlistPhone`, `GotIt`, `GotItPhone`, `WishRow`, `MorePage` (eight); changed: `AppHeader`, `ItemPage`, `ItemPagePhone` (three). Every preview links `preview-fonts.css`, `tokens.css`, `components.css`, `additions.css` in that order and honours `?theme=dark`. Each screen preview holds its states as parts: `WishlistPage` the list with the page head and the sample rows, the full-list part with the `Pager`, a part with the empty state and one with a filter that matches nothing; `AddToWishlist` the form, the refusals, the Edit form and the Remove confirmation; `GotIt` the chooser, the form, its refusals and the result line.
15. **Got it is two pages and a result line.** From a row's menu, `GotIt` opens with the printing settled. For a wish that names a printing, the page is the form at once, the printing a read-only value (`c-field__value`, which needs a rule outside `.c-decks`: FR-1). For an any-printing wish, a chooser page comes first, `AddProxy`'s printing chooser with the heading "Which printing did you get?": its rows are the card's searchable printings, only those that come in the wish's finish when it names one, retired ones left out, with the Set select and `Pager` kept and the name field dropped (the card is known); choosing one opens the form. The form follows `lots/_form`'s order and words: Quantity (at most the wish's quantity, `max`; the default is the wish's quantity, where Add a new copy's is 1 (spec 070 decision 5), because Got it is not destructive and Undo exists), Finish (read-only when the wish names one; otherwise `AddProxy`'s Finish: "Choose…" first when the printing has several, the only one chosen, no field when it lists none, the refusal "Choose a finish."), Condition ("Not specified" first), Price paid per copy (USD) (optional), then Location (the grouped picker of spec 057); the actions are "Got it" (primary) and "Cancel" (back to the Wishlist). The line naming the wish sits under the heading, muted: "Wanted: C21 · 263 · Foil, want 2." A refusal over the wish's quantity is "Enter a number from 1 to N." (N the wish's quantity, as `AddProxy` words its own). After Got it, the Wishlist shows `StatusMessage` with Undo (`StatusAction`), one sentence as `StatusAction.md` asks: "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1." (the lot controller's sentence, `lots_controller.rb`, with the wish's remainder), "Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done." when the wish reached zero and no location was chosen. The Wishlist's menu loses nothing: Got it stays in the row until the wish is gone.
16. **Edit and Remove are `AddToWishlist` and `ConfirmPage`.** Edit is the add form with the heading "Edit your wish for Sol Ring", the wish's values chosen, printing and finish changeable ("This printing" names the printing the page was opened for: for an any-printing wish, the card's printing the form lists, "Any printing" staying chosen), "Save" for "Add to wishlist", Cancel and the back arrow to the Wishlist, and after Save the Wishlist's `StatusMessage` "Saved your wish for Sol Ring."; Remove is a `ConfirmPage`: "Remove Sol Ring from your wishlist?", "C21 · 263 · Foil, want 1. This removes the wish. It doesn't change your collection.", the danger button "Remove" and "Cancel", and after Remove the Wishlist's "Removed Sol Ring from your wishlist.". Both are drawn as parts of the `AddToWishlist` preview.
17. **The interim forms (build order).** #489 ships the page before prices (#491) and Got it (#492). `WishRow.md` and `WishlistPage.md` say what a row and the page are until then (documents only; no preview part): with no price reader the prices block holds only "You'd pay $X" when there is one (no "Market" line, no "No market price", no tag); the menu holds Edit and Remove only, Got it joining it with #492; and the sort select offers Name and Newest only, Market price joining it with #491. The states of decision 4 are the finished page's.

## User Stories

### Story 1: The wish list is drawn

**As** an agent building #489 to #494 **I want** the wish list's screens and parts drawn with the real CSS **So that** I copy them and invent nothing

- [ ] **AC-1.1** Given the four new documents When read Then each gives its markup, its widths and states, and the words it uses, says its samples are Magic ones, and names no collectible, format or zone key outside a labelled sample.
- [ ] **AC-1.2** Given the README When read Then `WishlistPage`, `WishRow`, `AddToWishlist` and `GotIt` are in Components and in an "App additions (spec 105 …)" line that names the classes `additions.css` adds, and Iconography lists the wishlist's bookmark.
- [ ] **AC-1.3** Given the eleven previews When each is opened at 1280px and in a 390px frame, in both themes Then it renders with no sideways scroll (read and screenshotted); and, on the new parts' markup injected into a real page (FR-3), each text computes to the colour of its token (the contrast follows from the tokens, which spec 057's token spec holds) and each interactive element shows the focus ring.

### Story 2: The wish row

**As** an agent **I want** the wish row in every state **So that** the Wishlist page doesn't improvise one

- [ ] **AC-2.1** Given decision 4's eight sample rows When drawn Then each reads exactly as its table row says, and a row with no price, no tag or no note has no empty line where it would sit.
- [ ] **AC-2.2** Given a row container of 313px, 343px, 639px and 640px When measured Then the name, counts and prices are visible without sideways scroll or clipped text, the tag is whole (never cut or wrapped inside), and from 640px the thumbnail, body, prices and menu sit in one line.
- [ ] **AC-2.3** Given a 141-character card name with no space and a 200-character note with no space When drawn at 313px Then the row stays inside its container, breaking inside the word.
- [ ] **AC-2.4** Given the thumbnail When drawn with an image of proportions other than a card's Then it is shown whole (`object-fit: contain`), at full opacity, with no filter or blend; and no rule of the block sets `opacity`, `filter` or `mix-blend-mode`.
- [ ] **AC-2.5** Given the menu trigger When read Then its name carries the card and the printing or "any printing", and its size and touch floor are `TableActions`' (an existing rule, read and recorded: headless Firefox has a fine pointer, so the 44px floor cannot be measured there, as spec 060 recorded).

### Story 3: The page, the add form and Got it

**As** an agent **I want** the screens **So that** #489, #492 and #494 build the same ones

- [ ] **AC-3.1** Given the Wishlist preview When opened Then it shows the head ("Wishlist", "128 cards"), the filter and sort, the eight sample rows, and as parts the full list with its `Pager`, the empty state (no bar) and the filter that matches nothing (with the bar).
- [ ] **AC-3.2** Given the AddToWishlist preview When opened Then the five fields appear in spec 094 decision 10's order with their hints, "Any printing" and "Any finish" chosen, and parts show the four refusals of decision 8, the Edit form and the Remove confirmation; the Printing radios and the other controls take the 44px floor on a coarse pointer from `c-wishes`' rules and `Form`'s, read and recorded (AC-2.5).
- [ ] **AC-3.3** Given the GotIt preview When opened Then it shows the chooser for an any-printing wish, the form for a wish that names printing and finish (read-only values) and for one that names only a printing (a Finish select), the refusal "Enter a number from 1 to N.", and the result line with Undo, with its two wordings; a 60-character location name with no space stays inside the result line and the Location select at 313px (measured, FR-3); the chooser's rows list only printings in the wish's finish.
- [ ] **AC-3.4** Given `ItemPage` and `ItemPagePhone` When opened Then the line "On your wishlist: want 2" shows between the head and the stats, the link text is "your wishlist", and the two files are identical.

### Story 4: Navigation

**As** a collector (later) **I want** Wishlist where spec 094 puts it **So that** I find it without the tab bar growing

- [ ] **AC-4.1** Given `AppHeader.html` When opened at 1280px Then the links read Collection, Decks, Search, Scan, Locations, Wishlist in that order, and a second header marks Wishlist current (the 2px `brand` underline, `ink` text).
- [ ] **AC-4.2** Given a header with six links (the live header with a sixth link cloned in) When measured in headless Firefox at 640px, 700px, *W*−1, *W*, *W*+1 and 1280px (*F* and *W* = *F* + 25px as decision 10 measures them) Then the six links and the account menu fit on one line with no overflow and no overlap, the mark stands in up to *W*−1 and the text wordmark returns from *W*.
- [ ] **AC-4.3** Given a header with five links and a header with a seventh link When measured as today Then the five still fit as they do now (no change from the new rule) and the seven do not fit at 640px (the measure can fail).
- [ ] **AC-4.4** Given `MorePage.html` When opened at 390px Then Locations is followed by Wishlist, then Currency, and every row reads at 313px of container without sideways scroll.
- [ ] **AC-4.5** Given `TabBar.html` and `TabBar.md` When read Then they hold five tabs, and `TabBar.md` says Wishlist starts in More.
- [ ] **AC-4.6** Given the live app When `git diff <merge base> -- app/views app/helpers app/controllers app/models app/javascript config db lib` is read Then it is empty: nothing in the running app changed.

### Story 5: The proof

**As** the maintainer **I want** the screens seen in both themes at both widths **So that** the design is judged before it is built

- [ ] **AC-5.1** Given the verification document When read Then it holds screenshots, in light and dark, of: `WishlistPage` at 1280px and 390px (the list, the empty part and the no-match part); `AddToWishlist` at both widths (form, refusals, Edit, Remove); `GotIt` at both widths (chooser, form, refusal, result line); `WishRow` at 1280px (the two widths side by side); `MorePage` at 390px and 1280px; `AppHeader` at 1280px and 700px; `ItemPage` at 1280px and `ItemPagePhone` at 390px.
- [ ] **AC-5.2** Given `additions.css` When `spec/design_system_files_spec.rb` reads it Then the two blocks, "Wish row (spec 105)" and "Header room for six links (spec 105)", are each found once by their headings, each with tokens only (no colour literal, no font but a token's, no quote, read after comments are stripped) and `box-sizing: border-box` on every rule that sets a size and no `!important`; the "Reduced motion, app-wide (spec 080)" block is still the file's last; and no rule of the wish block sets `opacity`, `filter` or `mix-blend-mode`.

## Functional Requirements

### FR-1: The CSS

**Must:** in `additions.css`, two blocks, each under a heading of the file's form, `/* ---------- Name (spec 105): … ---------- */`, placed so that the header block is directly after the five-link block ("Header room for five links") and the wish block after the Licences and Untabbed shell blocks, both before the "Reduced motion, app-wide (spec 080)" block, which stays last:
- *Wish row (spec 105)*: `c-wishlist`, `c-wish` and its parts (`__image`, `__body`, `__name`, `__printing`, `__counts`, `__note`, `__prices`, `__market`, `__pay`, `__menu`, `__onlist`), `.c-wish .is-data` (mono, as the table's), `.c-wish__image img { object-fit:contain; height:auto; }` (spec 019's block is pinned at three rules) and the container queries answering the row's container at 640px (`@container collection`), never the viewport. The page class `c-wishes` (on `main`, with `c-main c-page`) carries what `c-decks` carries for the deck pages and the wish pages need: the page title and `c-confirm` heading wrapping inside a word, `p.c-field__label` and `.c-field__value` with no margin and a break inside a word (the read-only values of Got it), and the 44px floor on `.c-pick .c-check` on a coarse pointer; and, because the flash's status line is a sibling before `main`, `body:has(.c-wishes) .c-status__message { overflow-wrap:anywhere; }` beside them. The block's comments must not write "spec 019", "spec 021", "spec 023" or "spec 087" (each of those guards counts its number in the file), and its heading is the only place "spec 105" is written twice in it.
- *Header room for six links (spec 105)*: decision 10's scoped rule.

**Must not:** hard-code a colour, spacing outside the scale or a font; add a class for the tag (decision 5); override the export's rules for any header or row but a six-link one's; use `!important`.

### FR-2: The documents and previews

**Must:** decisions 1, 14 and 17, each preview linked from its document, every sample a Magic one and said so.
**Must not:** edit a shipped spec, name a collectible in a core document outside a labelled sample, or add RSpec over prose (`.claude/rules/testing.md`: documents are verified by reading, recorded in `verification.md`).

### FR-3: The browser proof

**Must:** `spec/system/design_system_wish_list_spec.rb`, in the pattern of `design_system_deck_components_spec.rb`: the row's markup is added to a real page's `c-collection` wrapper of a set width and measured (AC-2.2 to AC-2.4), and the six-link header is the live header with a sixth link cloned in, measured at AC-4.2's widths. The header helpers (`add_nav_links`, `header_fit`, `header_fits?`) are private to `design_system_deck_rules_spec.rb` today, and `blank_host` and `wrap` are copied in the deck specs: they move to `spec/support/design_system_probe.rb` (`DesignSystemProbe`) with YARD summaries, and every spec uses them. The browser spec also reads computed colours and the focus ring of the new parts (AC-1.3), the 313px result line and the Printing radios' markup (AC-3.3). A "can fail" control for each measure (the row without the rule overflows at 313px; seven links do not fit).
**Also:** the example "reports a header with a sixth link as not fitting at 640px" in `design_system_deck_rules_spec.rb` becomes a seventh-link one (decision 10).

## Non-Functional Requirements

### Accessibility

- Text takes only token colours that hold 4.5:1 in both themes; the tag's meaning is carried by words and an icon; each link and button shows the 2px `focus` ring; a coarse pointer gets the 44px floor from the existing rules (`Touch` rule, spec 075), which #489 adds its pages to in `small_controls_touch_floor_spec.rb`.
- Rows are a list (`ul`/`li`); the menu's trigger is named for its row; the thumbnail is decorative (`alt=""`, its link `aria-hidden` and out of the tab order) because the name is the link.

### Performance

- The previews load no remote asset and no script beyond the one line that reads `?theme=dark`; the new CSS adds a few hundred bytes of rules and is not measured separately.

### Hosted door

Checked against the hosted-door rules ([north star](../../../../docs/north-star.md)): the spec adds no collector-owned data, so there is nothing to export, no per-account state, no sign-up, email or billing, and no data of a source a hosted instance would have to expose. Cost per account: none (documents, one stylesheet, previews and specs).

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A 141-character name or a 200-character note | Breaks inside the word and stays in the container (AC-2.3) |
| A wish with no market price | "No market price", muted; no tag (decision 4) |
| Prices in two currencies | Both shown; no tag |
| Six links don't fit at 640px beside the mark | The scoped rule tightens the links' padding one step (decision 10) |
| One wish, and none | One row; the empty state for none |

## Supersedes

- [Spec 092](../092-rename-to-wyrms-hoard/spec.md) decision 14 (the logo mark stands in for the wordmark from 640px to 761px while the nav holds two or more links): for a header with six links only; decision 10. `AppHeader.md` and the specs index say so.
- [Spec 062](../062-create-rename-remove-a-deck/spec.md) AC-4.2's guard ("the guard still fails on a sixth link"): it now fails on a seventh (decision 10); the five-link header is unchanged.
- [Spec 057](../057-deck-design-rules/spec.md) AC-8.1 ("no preview names Wishlist") and the README's "Wishlist is planned": `AppHeader.html` and `MorePage.html` now draw it (decision 9).
- [Spec 021](../021-unowned-tile-marker/spec.md) and `UnownedTile.md`'s closing line "A wishlist or set checklist built later uses this pattern, not the fade": rewritten (decision 2); the pattern itself is unchanged.
- Nothing of a frozen spec's text is edited: the supersessions are recorded here and in `docs/specs/README.md` (both directions).

## Verification

Browser criteria are RSpec in headless Firefox (`spec/system/design_system_wish_list_spec.rb`, FR-3: AC-1.3's colours and focus ring, AC-2.2 to AC-2.4, the 313px part of AC-3.3, AC-4.2, AC-4.3) and the guard spec (`spec/design_system_files_spec.rb`: AC-5.2). Document and preview criteria (AC-1.1, AC-1.2, AC-1.3's overflow, AC-2.1, AC-2.5, AC-3.1 to AC-3.3, AC-3.4, AC-4.1, AC-4.4, AC-4.5, AC-4.6, AC-5.1) are read against the text and the screenshots, with the verdicts in `verification.md` (`.claude/rules/testing.md`). No contrast probe is added: colours are proved as computed values equal to tokens.

## Files

| File | Change |
|------|--------|
| `docs/design-system/components/WishlistPage.md`, `WishRow.md`, `AddToWishlist.md`, `GotIt.md` | New |
| `docs/design-system/components/AppHeader.md`, `MorePage.md`, `TabBar.md`, `TextWordmark.md`, `ItemPage.md`, `ItemPagePhone.md`, `Badge.md`, `UnownedTile.md`, `ImageFit.md`, `TableActions.md`, `FilterSelect.md`, `StatusAction.md`, `Pager.md`, `EmptyState.md` | A line or a few each (decisions 1, 2, 5, 6, 7, 9, 10, 12, 15) |
| `docs/design-system/README.md` | Navigation (including its band sentence), Components, App additions (spec 105), Iconography |
| `docs/design-system/previews/` | Eight new and three changed previews (decision 14) |
| `app/assets/stylesheets/wyrms_hoard/additions.css` | The two blocks of FR-1 |
| `spec/design_system_files_spec.rb` | A `describe` for the two blocks (AC-5.2) |
| `spec/system/design_system_wish_list_spec.rb` | New (FR-3) |
| `spec/system/design_system_deck_rules_spec.rb`, `spec/support/design_system_probe.rb` | The header helpers move; the sixth-link example becomes a seventh-link one |
| `docs/specs/README.md` | One row, and the supersession notes |
| `docs/specs/105-wish-list-design-system/` | This spec, the plan and `verification.md` with `screenshots/` |

## Open Questions

For Gate A, not the maintainer's:

1. Spec 094 records only decisions 1 to 6 as ruled (its header and Open Questions); decisions 7 to 10 await a review round. #488 itself cites decision 10, so this spec follows decisions 7 to 10 as drafted, unreviewed and not ruled, and does not edit spec 094. If a review changes 7 to 10, decisions 4, 7, 8, 9, 10, 12 and 15 here change with them. The coordinator confirmed this at Gate A (2026-12-23) and told the maintainer.
2. Decision 10 settles the six-link header here (rule, band, changed guard example) rather than leaving it to #489, because the issue asks for the wide header's Wishlist and a rule invented by #489 would be the first pattern.
3. Decision 2 reads #488's "tiles for a card not owned use `UnownedTile`" as "the image is untouched and the state is in words", with rows only. The alternatives are a dashed frame and a "Not owned" tag on the thumbnail at "You own 0", or also drawing a tile state.

## Out of Scope (Future Considerations)

- The Wishlist as a grid of `UnownedTile`s, if the maintainer asks for one later.
- A "To get" section (2.0, #354) and any price chart or alert (spec 094 Non-Goals).
