# Verification: spec 105, design system: the wish list

**Spec:** [spec.md](spec.md) 0.3.1 | **Plan:** [plan.md](plan.md) | **Issue:** [#488](https://github.com/plainprogrammer/wyrmshoard/issues/488)
**Started:** 2026-12-23, on branch `105-wish-list-design-system`, after the plan's tasks T0 to T3 (`77643dbd`, `e728f3cc`, `f0b42e25`, `7c5e4100`) and T4 (this commit). The document criteria of T5 to T8 are appended by those tasks; the rows below are the ones T4 can fill.

## Browser criteria (RSpec, headless Firefox)

`script/worktree/with_mise bin/rspec spec/system/design_system_wish_list_spec.rb spec/design_system_files_spec.rb`, run once at T4: **38 + 22 examples, 0 failures** (60 examples, seed 56397, 11.79 seconds). The guard spec's 22 examples include the ten T0 added; the system spec's 38 are T2's ten (the header) and T3's 28 (the row and the `c-wishes` page).

| Describe | Criteria |
|---|---|
| `spec/system/design_system_wish_list_spec.rb`: "a header with six links" (six links at 640, 700, 794, 795, 796 and 1280px; five links keep 12px padding at 640 and 1280px; six links take 8px; a seventh link does not fit at 640px) | AC-4.2, AC-4.3 |
| "the wish row" (one line from 640px of the container, the prices under the body below it, a row answers its container and not the window; a 141-character name and a 200-character note at 313px; the widest figures at 313px; the Sol Ring row whole at 313, 343, 639 and 640px with its tag one line high; the thumbnail contained and unfiltered; the empty slot sunken at 63:88; figures in mono outside a table; token colours and the focus ring in both themes; the card page's line) | AC-1.3 (colours and focus ring), AC-2.2, AC-2.3, AC-2.4 |
| "a page with the c-wishes class" (a long title and a Remove heading wrap; the read-only value and its label; a 60-character location in the real status line at 313px; the Location select; the Printing radios' coarse floor) | AC-3.3 (the 313px part), AC-3.2's coarse-pointer floor (the rule), AC-1.3 |
| `spec/design_system_files_spec.rb`: "the wish list's blocks (spec 105)" (each block found once under its heading; tokens only; `border-box` on every sized rule; the comments cite none of the counted specs; the header block directly after the five-link block and both before the reduced-motion block; no `opacity`, `filter` or `mix-blend-mode` in the wish block) | AC-5.2 |

Controls ("the measure can fail"): the wish spec holds eight, each of which breaks the same markup without the rule and expects the overflow, the stretched image, the sideways-scrolling status line or the short radio rows (`grep -c "the measure can fail" spec/system/design_system_wish_list_spec.rb` is 8), and the seventh-link example is the header's.

### Red first (T0 to T3), as git records it

The implementers' red outputs went to the coordinator in their reports and are not in git. What git shows:

| Task | Commit | Red | What turned it green |
|---|---|---|---|
| T0, the guards | `77643dbd` | Ten examples over the two blocks (four per block, the placement example and the no-fade example). `additions.css` at that commit has no heading of the form `(spec 105)`, so each example failed on the block's missing heading (`git show 77643dbd:./app/assets/stylesheets/wyrms_hoard/additions.css \| grep -c "(spec 105)"` is 0) | T2's block, then T3's |
| T1, the probe | `e728f3cc` | A refactor: `add_nav_links`, `header_fit`, `header_fits?`, `blank_host`, `wrap` and `mono_family` moved into `DesignSystemProbe` with YARD summaries, the specs' local copies deleted, no behaviour change; the deck specs that use them passed before and after | not applicable |
| T2, the six-link header | `f0b42e25` | The plan's order of work: the example "six links fit at 640px" first, red because the sixth link did not fit; then the padding step alone; then F measured in a throwaway example; then the swap rule. The commit holds the six-link, five-link, padding and seventh-link examples; the deck rules spec's sixth-link example became a seventh-link one in the same commit | the block "Header room for six links (spec 105)" |
| T3, the wish row | `7c5e4100` | T0's wish-block guards red (no block), and the browser examples red without the rules; the commit message says each measure is proved with a control. The controls are the committed "(the measure can fail)" examples above | the block "Wish row (spec 105)" |

## Measurements recorded

- **F = 770px, W = 795px.** Six links first fit beside the text wordmark at 770px of frame width (scrollbar included, which the media queries answer), so *W* = *F* + 25px = 795px. The logo mark stands in from 640px to 794px and the text wordmark returns from 795px (`f0b42e25`; `AppHeader.md`; the block's comment).
- **Spare at 640px beside the mark: 19px.** The nav ends 43px before the account menu, 19px more than the bar's 24px gap. That is above the plan's 4px stop, so nothing was escalated. Spec decision 10 accepts a spare under 25px at 640px as measured.
- **Five links are unchanged:** 12px padding at 640px and 1280px, `header_fits?` true; six links take 8px; seven do not fit at 640px.
- **Row containers.** The row examples measure a wrapper of 313px, 343px, 639px and 640px (`wrap(width, html, container: "collection")`). 313px is the narrowest container: a 360px phone less the 15px classic scrollbar and the page's 32px of gutters. The frame examples (the status line, the `c-wishes` heads and the Location select) use `open_in_viewport_frame(..., viewport: 361)`: 361px, less the 8px body margin and the 16px gutter each side, gives a 313px status message (the example asserts 313 within 1px).
- **The wish block's rules** are one block, "Wish row (spec 105)", before the reduced-motion block, with no `opacity`, `filter` or `mix-blend-mode`.

## Document criteria (read against the text)

| AC | Where, and what it says | Verdict |
|----|-------------------------|---------|
| 1.1 | `WishRow.md` and `WishlistPage.md` (the two T4 writes; `AddToWishlist.md` and `GotIt.md` are T5's): each gives its markup, its widths and states and its words; says its samples are Magic ones in its first paragraph; names no collectible outside the labelled samples (the finish words and set codes are the samples') | met for `WishRow` and `WishlistPage`; `AddToWishlist` and `GotIt` pending T5 |
| 2.1 | `WishRow.md` "The sample rows": the eight rows of decision 4 verbatim (name, printing line, counts, market, you'd pay, tag, note). The preview was read in headless Firefox (the DOM dump of `WishlistPage.html`, the same eight rows as `WishRow.html`): each row's name, printing line, counts, "Market" line, "You'd pay" line, tag and note equal the table's, for example Mana Crypt "2XM · 270 · Retired · Foil" (the tag is the `c-tag` between the dots), Force of Will "Want 9,999 · You own 1,204", "A card in two currencies" "You'd pay £3.00" and no tag; no row has an empty `c-wish__body` or `c-wish__prices` child (zero empty parts in all eight); a row with no note, no "You'd pay" or no tag has no element for it | met |
| 2.5 | `WishRow.md` "The menu": the trigger's name is "Actions for <card>, <printing or any printing>, <finish or any finish>"; the eight triggers' names in the preview read "Actions for Lightning Bolt, any printing, any finish", "Actions for Sol Ring, C21 · 263 · Foil", "Actions for Counterspell, MH2 · 267 · any finish", "Actions for Swords to Plowshares, any printing, Foil", "Actions for Mana Crypt, 2XM · 270 · Foil", "Actions for Force of Will, ALL · 28 · Nonfoil", and the last two "any printing, any finish". Size and touch floor are `TableActions`' (an existing rule, read, not measured on a coarse pointer): `.c-btn--sm.c-btn--icon` is 28px wide with a mouse (`components.css`; the box measured 30 × 30px in the preview at 1280px, the 1px border added) and `@media (pointer: coarse) { .c-btn--sm { min-height:var(--touch-floor) } .c-btn--sm.c-btn--icon { min-width:var(--touch-floor) } }` (`additions.css`, spec 075) takes it to 44px; headless Firefox has a fine pointer (`matchMedia('(pointer: coarse)')` is false), so the 44px floor cannot be measured there, as spec 060 recorded | met |
| 3.1 | `WishlistPage.md` and `previews/WishlistPage.html`: the head "Wishlist" with "128 cards", the filter (name input, "Filter" submit) and the "Sort" select (Name, Market price, Newest), the eight sample rows and, under them, the Pager "Page 1 of 3" (drawn in the screen itself, the list being the first eight rows of 128: the brief of T4 put it there, where the spec's decision 7 had it in a second part of a full list); the empty part (no bar; "Your wishlist lists the cards you want. Search for a card and choose Add to wishlist." and "Search cards") and the no-match part (the bar kept with "zzz"; `No cards match "zzz". Check the spelling or try part of the name.`). Navigation: the six links read Collection, Decks, Search, Scan, Locations, Wishlist with Wishlist current, and the tab bar has five tabs with none current (the DOM dump) | met |
| T4 case: the page's parts exist | `WishlistPage.html`: one head, one bar, eight rows, the Pager part and the two parts; the second and third heads and the second bar are the parts' own; `cmp docs/design-system/previews/WishlistPage.html docs/design-system/previews/WishlistPagePhone.html` prints nothing (the files are byte-identical) | met |
| T4 case: the tag is a success badge | The two rows with a tag (Sol Ring, Swords to Plowshares) carry `c-badge c-badge--success` with the check icon and "At or under your price"; the classes in all the rows are those of `WishRow.md`'s markup and `c-tag` for Retired, `is-data`, `is-muted`; no class of the block is new | met |
| T4 case: the menu trigger is named for its row | See AC-2.5 | met |

## Previews

Each new preview was opened in headless Firefox (selenium, a static server rooted at `app/` so `../../../app/assets/...` resolves) at 1280px and in a 390px same-origin iframe, in light and in `?theme=dark`, and read: `document.documentElement.scrollWidth <= clientWidth`. The page has a classic scrollbar, so `clientWidth` is 15px under the window's width (1265 for 1280, 375 for the frame's 390), which is the figure the comparison uses. Every reading fits.

| File | 1280px light | 1280px dark | 390px light | 390px dark |
|---|---|---|---|---|
| `WishRow.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |
| `WishlistPage.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |
| `WishlistPagePhone.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |

(Each cell is `scrollWidth / clientWidth`.) Every stylesheet, the logo and the fonts `preview-fonts.css` names loaded (200 from the static server). The only 404s are the favicon and the `/wyrms_hoard/*.woff2` URLs of the app's own `@font-face` rules, which a static server rooted at `app/` doesn't serve (every existing preview does the same, and `preview-fonts.css` supplies the fonts). The previews load no remote asset: the card images are inline SVG data URIs. No browser console was read: headless Selenium can't, as spec 060 recorded, and says so here.

`WishRow.html` was also measured per part: in the 640px wrapper all ten rows (the eight and two extra) are one line (thumbnail, body, prices and menu left to right, overlapping vertical extents) and in the 313px wrapper none is (the prices under the body); no part of any row sticks out of its `li` (zero in both widths); both tags are one badge high (22px with the border, never wrapped inside). The extra rows show an empty image slot with a retired printing (Time Walk, "LEA · 84 · Retired · Nonfoil") and an image wider than tall, shown whole in the slot (Tazeem).

The final screenshots are T8's.

## T5: `AddToWishlist` and `GotIt` (appended by the commit "the add form, Edit, Remove and Got it")

### Document criteria (read against the text)

| AC | Where, and what it says | Verdict |
|----|-------------------------|---------|
| 1.1 (the rest) | `AddToWishlist.md` and `GotIt.md` complete the four new documents. Each gives its markup (the add form, a refusal, Remove, the chooser, the form, the status line), its widths and states (the `c-wishes` page, the 313px status line, the coarse-pointer floors), and its words (decision 8's, 15's and 16's sentences verbatim); each says in its first paragraph that its samples are Magic cards and that the rules name no collectible; the set codes, finishes and card names appear only in the labelled samples. With T4's two, all four documents now exist and meet the criterion | met |
| 3.2 | `previews/AddToWishlist.html` (DOM read in headless Firefox, selenium, at 1280px): Part 1 has the fields in the order Printing, Finish, Quantity, Price you'd pay (USD), Note; Printing is a `c-choices c-pick` fieldset of two radios, "Any printing" checked and "This printing, M10 · 146"; Finish has "Any finish" selected then Nonfoil, Foil; Quantity is `min` 1, `max` 9999, value 1; the price field has the `$` prefix (`<span aria-hidden="true">`) and the hint "The most you would pay for one copy. Optional."; Note has `maxlength` 200 and "Optional. Up to 200 characters."; the actions are "Add to wishlist" (`c-btn--primary`) and "Cancel" (`c-btn--secondary`). Part 2 holds the four refusals, each a `c-field__error` under its field, its field `c-field--invalid`, its `id` in the control's `aria-describedby` (four of four true): Finish "That printing doesn't come in Foil.", Quantity "Enter a number from 1 to 9,999.", Price "Price must be a non-negative amount with at most two decimal places.", Note "Note must be at most 200 characters.". Part 3 is Edit ("Edit your wish for Sol Ring", Foil, 1, 4.00, "for the cube", "Save", "Cancel"); Part 4 is the Remove confirmation ("Remove Sol Ring from your wishlist?", one danger button "Remove", "Cancel"). The 44px floor of the Printing radios on a coarse pointer is `additions.css`'s rule `@media (pointer: coarse) { .c-wishes .c-pick .c-check { min-height:var(--touch-floor); } }` (T3, measured as a rule in the wish spec's "a page with the c-wishes class"); headless Firefox has a fine pointer, so the 44px cannot be measured here, as spec 060 recorded (AC-2.5) | met |
| 3.3 | `previews/GotIt.html` (DOM read): the chooser has no name field (zero inputs in its bar but the submit), one Set select, the Pager "Page 1 of 2", and five rows (`2X2 · 117`, `M10 · 146`, `M11 · 149`, `MH2 · 138`, `STA · 42`), none retired, for a wish for any printing in Foil; the form for a wish that names a printing and a finish has the Printing and Finish as `p.c-field__label` over `p.c-field__value` ("C21 · 263", "Foil") and Quantity `min` 1, `max` 2, value 2; the form for a wish that names only a printing has a Finish `select` (Choose…, Nonfoil, Foil; `required`) and a read-only Printing; Condition's first option is "Not specified", Price paid per copy (USD) is optional and Location is the grouped picker (No location; Places: Blue binder, Red box; Decks: Izzet Tempo › Main, Sideboard, Considering); the refusal "Enter a number from 1 to 2." sits under Quantity, tied by `aria-describedby`; the three status lines are one `span` and one Undo button each ("Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1.", "Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done.", and the first with a 60-character no-space location). The 60-character line in a 361px frame (the status message 314px wide, its `scrollWidth` 312 against `clientWidth` 312, no child past its right edge) and the Location select (314px, as wide as its form) stay inside; the document does not scroll sideways (346 / 346). T3's examples hold the same at 313px | met |
| T5 case: the five fields are in spec 094's order with their hints | See AC-3.2 | met |
| T5 case: the refusals read as the spec words them | See AC-3.2: the four sentences equal decision 8's, character for character | met |
| T5 case: Edit and Remove are drawn | See AC-3.2, Parts 3 and 4 | met |
| T5 case: Got it covers the wish shapes | See AC-3.3 | met |

Decisions the plan did not settle, taken in these files and flagged for review: the chooser carries the same muted line as the form ("Wanted: Any printing · Foil, want 2.") and a Cancel link; its filter button is "Filter" (there is no name to search); its count is "14 in Foil" (short, because `c-section__count` does not wrap); the read-only Printing sits first in the Got it form, above Quantity (decision 15 names it a read-only value and the lots form's order for the rest, without placing it); the preview draws the location picker from `Form.md` (`AddNewCopy.html` draws the read-only Location, not the picker).

### Previews

Opened as for T4 (headless Firefox through selenium; a static server rooted at `app/`; 1280px and a 390px same-origin frame; light and `?theme=dark`; `document.documentElement.scrollWidth` against `clientWidth`, which is 15px under the window's width for the classic scrollbar). A second reading looked at every element for a box past the viewport and for an element scrolling its own content: none in any cell. Every cell fits; `cmp` of each Phone file with its wide file prints nothing.

| File | 1280px light | 1280px dark | 390px light | 390px dark |
|---|---|---|---|---|
| `AddToWishlist.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |
| `AddToWishlistPhone.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |
| `GotIt.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |
| `GotItPhone.html` | 1265 / 1265, fits | 1265 / 1265, fits | 375 / 375, fits | 375 / 375, fits |

(Each cell is `scrollWidth / clientWidth`.) The previews load no remote asset and carry no image. As for T4's, the app's own `@font-face` URLs 404 on the static server and `preview-fonts.css` supplies the fonts; no browser console was read.

## T6: the navigation and the card page (appended by the commit "Wishlist in the navigation and on the card page")

### Document criteria (read against the text)

| AC | Where, and what it says | Verdict |
|----|-------------------------|---------|
| 3.4 | `previews/ItemPage.html` and `ItemPagePhone.html` (DOM read at 1280px): `p.c-wish__onlist` reads "On your wishlist: want 2", its link text is "your wishlist", and it is a child of `c-item__body` in the order `c-item__head`, `c-wish__onlist`, `c-rules`, `c-stats c-stats--three`, so it sits between the head and the stats strip (the rules text, which was already between them, follows it). It computes to `ink-muted` (rgb 95, 90, 82 = `#5f5a52`), margins 8px above and 16px below (`space-2`, `space-4`), its link to `brand` (`#13595a`). `cmp previews/ItemPage.html previews/ItemPagePhone.html` prints nothing (the files are byte-identical, spec 060 AC-7.4). `ItemPage.md` documents the line (markup sample, place, words, class, the sum rule: the sum of the card's wishes whichever printing they name) and `ItemPagePhone.md` says it keeps its place | met |
| 4.1 | `previews/AppHeader.html` at 1280px (DOM read): header 0 reads Collection, Decks, Search, Scan, Locations, Wishlist (Collection current); header 1 reads the same with Wishlist current, its link `ink` text (`rgb(31, 29, 26)` = `#1f1d1a`) over a 2px `brand` bottom border (`rgb(19, 89, 90)` = `#13595a`). A caption says the other previews keep five links until #489 builds the live link. Both headers keep the old markup otherwise | met |
| 4.4 | `previews/MorePage.html`: the list reads Signed in as Sam, Locations, Wishlist, Currency, Export collection, Import collection, Add by number, Users and sign-up, Catalog, Jobs, Sign out, so Locations is followed by Wishlist and then Currency; no section is current in the header or the tab bar (zero `aria-current` in either); the tab bar has five tabs. At a 361px frame (a 360px phone's viewport with the classic scrollbar, so a 314px list: the 313px of container plus the list's border) no element passes the list's right edge, no row scrolls and the document does not scroll sideways (346 / 346); at a 345px frame (a 298px list) the same holds (330 / 330). `MorePage.md` lists Wishlist after Locations, says it starts in More and why, and its markup sample has the row | met |
| 4.5 | `previews/TabBar.html` holds five tabs (`grep -c` of its tab links is 5; no Wishlist); `TabBar.md` says in its first paragraph and in its "Never more than five tabs" bullet that Wishlist starts in More, after Locations | met |
| T6 case: the header reads in order | See AC-4.1 | met |
| T6 case: More lists Wishlist after Locations | See AC-4.4 | met |
| T6 case: the card page's line | See AC-3.4 | met |
| T6 case: the two ItemPage previews are identical | `cmp` prints nothing (see AC-3.4) | met |
| T6 case: TabBar keeps five tabs | See AC-4.5 | met |

Also done, beyond the plan's list: `AppHeader.md` listed Wishlist as "planned" in its sections bullet; it now says Wishlist follows Locations once #489 builds it, and has a bullet on the preview's two headers and the caption (the six-link paragraph that T2 wrote is unchanged). `TextWordmark.md` was read and is right as it stands.

Decisions the plan did not settle: the card page's line sits directly after `c-item__head` and before the rules text (the plan's "between the head and the stats" leaves the rules text's side open; under the head is where a collector sees it first); `MorePage.html` draws the six-link header (it draws the app as it will be once #489 adds the link) with the `+` of the shell, and the admin's More rows. The body's `gap: var(--space-6)` of `c-item__body` adds to the line's own margins, so the line has about 32px above and 40px below it; that is the T3 rule as written and is left as it is.

### Previews

Read as for T5 (headless Firefox, static server rooted at `app/`, 1280px window and a same-origin frame, light and `?theme=dark`, `scrollWidth` against `clientWidth`, then every element checked for a box past the viewport or for its own horizontal scroll). The two ItemPage files hide the body's overflow (`overflow:hidden` in their own style, as before), so their scrollWidth reading cannot fail; the per-element reading is the one that counts for them, and it found nothing. Every cell fits, and no element sticks out in any cell.

| File | 1280px light | 1280px dark | 390px light | 390px dark |
|---|---|---|---|---|
| `AppHeader.html` | 1280 / 1280, fits | 1280 / 1280, fits | 390 / 390, fits | 390 / 390, fits |
| `MorePage.html` | 1280 / 1280, fits | 1280 / 1280, fits | 375 / 375, fits | 375 / 375, fits |
| `ItemPage.html` | 1280 / 1280, fits | 1280 / 1280, fits | 390 / 390, fits | 390 / 390, fits |
| `ItemPagePhone.html` | 1280 / 1280, fits | 1280 / 1280, fits | 390 / 390, fits | 390 / 390, fits |

(Each cell is `scrollWidth / clientWidth`; the preview with a long page shows a 15px classic scrollbar in the 390px frame, the others do not need one.) The six-link header of `AppHeader.html` in frames of 640px, 700px and 1280px: the nav ends 42px (640px), 102px (700px) and 533px (1280px) before the account menu, no header scrolls sideways (608 / 608, 668 / 668, 1248 / 1248), the logo mark stands in at 640px and 700px and the text wordmark shows at 1280px, as T2 measured.

## T7: the README and the remaining document lines (appended by the commit "README, Badge, UnownedTile and the other design-system lines")

### No stale line remains

`grep -rn "Wishlist is planned" docs/design-system` prints nothing (exit status 1), and `grep -rn "built later uses this pattern" docs/design-system` prints nothing (exit status 1). The README's old sentence "Wishlist is planned" is replaced by the six-link order and the tab bar's statement, and `UnownedTile.md`'s closing bullet "A wishlist or set checklist built later uses this pattern, not the fade." is rewritten. No capitalised "Collector" was added to any document of T7 (the only match in the README is a pre-existing issue URL).

### AC-1.2

| AC | Where, and what it says | Verdict |
|----|-------------------------|---------|
| 1.2 | `README.md` Components: `WishlistPage`, `AddToWishlist` (with its Edit and Remove pages) and `GotIt` are in the full-screens list and `WishRow` in the parts list; the new paragraph "App additions (spec 105, in `wyrms_hoard/additions.css`)" names `c-wishlist`, `c-wish` and its parts (`__image`, `__body`, `__name`, `__printing`, `__counts`, `__note`, `__prices`, `__market`, `__pay`, `__menu`, `__onlist`), the page class `c-wishes` with what it carries (the title's and confirm heading's wrap, the read-only field's margin and wrap, the Printing radios' 44px coarse floor, the status line's wrap through `body:has(.c-wishes) .c-status__message`) and the header's six-link rule, and says the tag is `c-badge c-badge--success` with no class of its own. Iconography lists the bookmark `M6 3h12v18l-6-4-6 4z` (24px viewBox, stroke 1.5) as the wishlist's icon on the "Add to wishlist" menu item, with no new icon file. The names agree with the "Wish row (spec 105)" and "Header room for six links (spec 105)" blocks of `additions.css` | met |

### One row per changed document

| Document | The line it gained (decision) | Verdict |
|----------|-------------------------------|---------|
| `README.md`, Navigation | The wide header's order ends Locations, Wishlist (six links; the live header and More gain the link with #489, spec 094 build issue 2; the previews draw it); the tab bar stays at five tabs with Wishlist starting in More after Locations; "the tab bar is full" rule unchanged; the band sentence: a six-link header keeps the mark from 640px to 794px and the text from 795px with `space-2` padding (decisions 9, 10; F = 770px, W = 795px as `verification.md` records) | read, agrees with `AppHeader.md`, `TabBar.md`, `MorePage.md` |
| `README.md`, Components, App additions, Iconography | See AC-1.2 (decisions 1, 5, 11) | read |
| `components/Badge.md` | The exception for a status that needs a clause: the wish row's "At or under your price", never cut or wrapped inside, no class of its own; `Badge.html` already carries "Listed for trade" (decision 5) | read |
| `components/UnownedTile.md` | The closing bullet rewritten: a grid of wishes or a set checklist would use the pattern; the Wishlist page is a list (`WishRow`) with a whole thumbnail and "You own 0" in words; the tile is unchanged (decision 2) | read |
| `components/ImageFit.md` | The wish row's thumbnail is another place the whole image is shown, its rule in the wish block, the spec 019 block unchanged (decision 2) | read |
| `components/TableActions.md` | Used by the wish row, trigger named for the card, printing and finish (decision 6) | read |
| `components/FilterSelect.md` | The Wishlist's "Sort" select (Name, Market price, Newest) is a use of it with a visible label (decision 7) | read |
| `components/StatusAction.md` | Got it's result with Undo is one sentence (decision 15) | read |
| `components/Pager.md` | The Wishlist pages a long list, "Page 1 of 3" (decision 7) | read |
| `components/EmptyState.md` | The Wishlist's empty and no-match sentences; an empty list shows no filter bar (decision 7) | read |

`AppHeader.md`, `MorePage.md`, `TabBar.md`, `TextWordmark.md`, `ItemPage.md` and `ItemPagePhone.md` are T6's rows above; `bin/ci checks` ran once at the end of T7: all steps green (YARD, licences, old-name check included), exit 0, 31 seconds.
