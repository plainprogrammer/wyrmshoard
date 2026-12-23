# Verification: spec 105, design system: the wish list

**Spec:** [spec.md](spec.md) 0.3.2 | **Plan:** retired in `d51b5e1e9d30b94d599be28ec46799c1d603bb4a`; read it with `git show d51b5e1e9d30b94d599be28ec46799c1d603bb4a^:docs/specs/105-wish-list-design-system/plan.md` | **Issue:** [#488](https://github.com/plainprogrammer/wyrmshoard/issues/488)
**Started:** 2026-12-23, on branch `105-wish-list-design-system`, after the plan's tasks T0 to T3 (`77643dbd`, `e728f3cc`, `f0b42e25`, `7c5e4100`) and T4 (this commit). The document criteria of T5 to T8 are appended by those tasks; the rows below are the ones T4 can fill.

## Browser criteria (RSpec, headless Firefox)

`script/worktree/with_mise bin/rspec spec/system/design_system_wish_list_spec.rb spec/design_system_files_spec.rb`, run once at T4: **38 + 22 examples, 0 failures** (60 examples, seed 56397, 11.79 seconds). The guard spec's 22 examples include the ten T0 added; the system spec's 38 are T2's ten (the header) and T3's 28 (the row and the `c-wishes` page).

| Describe | Criteria |
|---|---|
| `spec/system/design_system_wish_list_spec.rb`: "a header with six links" (six links at 640, 700, 794, 795, 796 and 1280px; five links keep 12px padding at 640 and 1280px; six links take 8px; a seventh link does not fit at 640px) | AC-4.2, AC-4.3 |
| "the wish row" (one line from 640px of the container, the prices under the body below it, a row answers its container and not the window; a 141-character name and a 200-character note at 313px; the widest figures at 313px; the Sol Ring row whole at 313, 343, 639 and 640px with its tag one line high; the thumbnail contained and unfiltered; the empty slot sunken at 63:88; figures in mono outside a table; token colours and the focus ring in both themes; the card page's line) | AC-1.3 (colours and focus ring), AC-2.2, AC-2.3, AC-2.4 |
| "a page with the c-wishes class" (a long title and a Remove heading wrap; the read-only value and its label; a 60-character location in the real status line at 313px; the Location select; the Printing radios' coarse floor) | AC-3.3 (the 313px part), AC-3.2's coarse-pointer floor (the rule), AC-1.3 |
| `spec/design_system_files_spec.rb`: "the wish list's blocks (spec 105)" (each block found once under its heading; tokens only; `border-box` on every sized rule; the comments cite none of the counted specs; the header block directly after the five-link block and both before the reduced-motion block; no `opacity`, `filter` or `mix-blend-mode` in the wish block) | AC-5.2 |

Controls ("the measure can fail"): the wish spec holds eight (`grep -c "the measure can fail" spec/system/design_system_wish_list_spec.rb` is 8): seven break the same markup without the rule and expect the overflow, the stretched image, the sideways-scrolling status line or the short radio rows, and the eighth is the header's seventh-link example.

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
| T4 case: the page's parts exist | `WishlistPage.html`: one head, one bar, eight rows, the Pager and the two parts; the second and third heads and the second bar are the parts' own; `cmp docs/design-system/previews/WishlistPage.html docs/design-system/previews/WishlistPagePhone.html` prints nothing (the files are byte-identical) | met |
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

The final screenshots are T8's, below under "T8: screenshots and the last readings".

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
| 3.4 | `previews/ItemPage.html` and `ItemPagePhone.html` (DOM read at 1280px): `p.c-wish__onlist` reads "On your wishlist: want 2", its link text is "your wishlist", and it is a child of `c-item__body` in the order `c-item__head`, `c-wish__onlist`, `c-rules`, `c-stats c-stats--three`, so it sits between the head and the stats strip (the rules text, which was already between them, follows it). It computes to `ink-muted` (rgb 95, 90, 82 = `#5f5a52`), margins 8px above and 16px below (`space-2`, `space-4`; superseded by `b6270376`: a top margin of minus `space-4`, see Visual notes), its link to `brand` (`#13595a`). `cmp previews/ItemPage.html previews/ItemPagePhone.html` prints nothing (the files are byte-identical, spec 060 AC-7.4). `ItemPage.md` documents the line (markup sample, place, words, class, the sum rule: the sum of the card's wishes whichever printing they name) and `ItemPagePhone.md` says it keeps its place | met |
| 4.1 | `previews/AppHeader.html` at 1280px (DOM read): header 0 reads Collection, Decks, Search, Scan, Locations, Wishlist (Collection current); header 1 reads the same with Wishlist current, its link `ink` text (`rgb(31, 29, 26)` = `#1f1d1a`) over a 2px `brand` bottom border (`rgb(19, 89, 90)` = `#13595a`). A caption says the other previews keep five links until #489 builds the live link. Both headers keep the old markup otherwise | met |
| 4.4 | `previews/MorePage.html`: the list reads Signed in as Sam, Locations, Wishlist, Currency, Export collection, Import collection, Add by number, Users and sign-up, Catalog, Jobs, Sign out, so Locations is followed by Wishlist and then Currency; no section is current in the header or the tab bar (zero `aria-current` in either); the tab bar has five tabs. At a 361px frame (a 360px phone's viewport with the classic scrollbar, so a 314px list: the 313px of container plus the list's border) no element passes the list's right edge, no row scrolls and the document does not scroll sideways (346 / 346); at a 345px frame (a 298px list) the same holds (330 / 330). `MorePage.md` lists Wishlist after Locations, says it starts in More and why, and its markup sample has the row | met |
| 4.5 | `previews/TabBar.html` holds five tabs (`grep -c` of its tab links is 5; no Wishlist); `TabBar.md` says in its first paragraph and in its "Never more than five tabs" bullet that Wishlist starts in More, after Locations | met |
| T6 case: the header reads in order | See AC-4.1 | met |
| T6 case: More lists Wishlist after Locations | See AC-4.4 | met |
| T6 case: the card page's line | See AC-3.4 | met |
| T6 case: the two ItemPage previews are identical | `cmp` prints nothing (see AC-3.4) | met |
| T6 case: TabBar keeps five tabs | See AC-4.5 | met |

Also done, beyond the plan's list: `AppHeader.md` listed Wishlist as "planned" in its sections bullet; it now says Wishlist follows Locations once #489 builds it, and has a bullet on the preview's two headers and the caption (the six-link paragraph that T2 wrote is unchanged). `TextWordmark.md` was read and is right as it stands.

Decisions the plan did not settle: the card page's line sits directly after `c-item__head` and before the rules text (the plan's "between the head and the stats" leaves the rules text's side open; under the head is where a collector sees it first); `MorePage.html` draws the six-link header (it draws the app as it will be once #489 adds the link) with the `+` of the shell, and the admin's More rows. The body's `gap: var(--space-6)` of `c-item__body` adds to the line's own margins, so the line had about 32px above and 40px below it; fixed in `b6270376` (a top margin of minus `space-4`, 8px under the head and the gap below) and the screenshots retaken.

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

## T8: screenshots and the last readings

### Screenshots (AC-5.1)

In [screenshots/](screenshots/) (26 files, 3.8 MB in all, the largest 267 KB, so none was compressed). Taken in headless Firefox (selenium, geckodriver by Selenium Manager) from a static server rooted at `app/`; `data-theme` set explicitly for light as well as dark (headless Firefox prefers dark otherwise), a 0.7s pause after each switch; 1280px is a 1280px window, 390px and 700px are same-origin frames of that width (headless Firefox windows cannot go below 500px) whose height is the framed document's `scrollHeight`; the window was made as tall as the page, so each file shows the whole page without a scrollbar, and `AppHeader-1280-*` is cropped to its content (the window cannot be made shorter than 815px). The 390px files are named for the screen (`ItemPage-390-*` comes from `ItemPagePhone.html`, as spec 060 named `AddToDeck-390-*` from `AddToDeckPhone.html`).

| Preview file | Width | Theme | File | Shows |
|---|---|---|---|---|
| `WishlistPage.html` | 1280px | light | [WishlistPage-1280-light.png](screenshots/WishlistPage-1280-light.png) | the list with its Pager, the empty part and the no-match part |
| `WishlistPage.html` | 1280px | dark | [WishlistPage-1280-dark.png](screenshots/WishlistPage-1280-dark.png) | the list with its Pager, the empty part and the no-match part |
| `WishlistPagePhone.html` | 390px | light | [WishlistPage-390-light.png](screenshots/WishlistPage-390-light.png) | the same parts |
| `WishlistPagePhone.html` | 390px | dark | [WishlistPage-390-dark.png](screenshots/WishlistPage-390-dark.png) | the same parts |
| `AddToWishlist.html` | 1280px | light | [AddToWishlist-1280-light.png](screenshots/AddToWishlist-1280-light.png) | the form, the four refusals, Edit, Remove and the result lines |
| `AddToWishlist.html` | 1280px | dark | [AddToWishlist-1280-dark.png](screenshots/AddToWishlist-1280-dark.png) | the form, the four refusals, Edit, Remove and the result lines |
| `AddToWishlistPhone.html` | 390px | light | [AddToWishlist-390-light.png](screenshots/AddToWishlist-390-light.png) | the same parts |
| `AddToWishlistPhone.html` | 390px | dark | [AddToWishlist-390-dark.png](screenshots/AddToWishlist-390-dark.png) | the same parts |
| `GotIt.html` | 1280px | light | [GotIt-1280-light.png](screenshots/GotIt-1280-light.png) | the chooser, both forms, the refusal and the three result lines |
| `GotIt.html` | 1280px | dark | [GotIt-1280-dark.png](screenshots/GotIt-1280-dark.png) | the chooser, both forms, the refusal and the three result lines |
| `GotItPhone.html` | 390px | light | [GotIt-390-light.png](screenshots/GotIt-390-light.png) | the same parts |
| `GotItPhone.html` | 390px | dark | [GotIt-390-dark.png](screenshots/GotIt-390-dark.png) | the same parts |
| `WishRow.html` | 1280px | light | [WishRow-1280-light.png](screenshots/WishRow-1280-light.png) | the eight rows and the two extra, at 640px and 313px side by side |
| `WishRow.html` | 1280px | dark | [WishRow-1280-dark.png](screenshots/WishRow-1280-dark.png) | the eight rows and the two extra, at 640px and 313px side by side |
| `MorePage.html` | 1280px | light | [MorePage-1280-light.png](screenshots/MorePage-1280-light.png) | the More list |
| `MorePage.html` | 1280px | dark | [MorePage-1280-dark.png](screenshots/MorePage-1280-dark.png) | the More list |
| `MorePage.html` | 390px | light | [MorePage-390-light.png](screenshots/MorePage-390-light.png) | the More list in a 390px frame |
| `MorePage.html` | 390px | dark | [MorePage-390-dark.png](screenshots/MorePage-390-dark.png) | the More list in a 390px frame |
| `AppHeader.html` | 1280px | light | [AppHeader-1280-light.png](screenshots/AppHeader-1280-light.png) | two six-link headers, Collection and Wishlist current |
| `AppHeader.html` | 1280px | dark | [AppHeader-1280-dark.png](screenshots/AppHeader-1280-dark.png) | two six-link headers, Collection and Wishlist current |
| `AppHeader.html` | 700px | light | [AppHeader-700-light.png](screenshots/AppHeader-700-light.png) | the same, in a 700px frame (mark standing in) |
| `AppHeader.html` | 700px | dark | [AppHeader-700-dark.png](screenshots/AppHeader-700-dark.png) | the same, in a 700px frame (mark standing in) |
| `ItemPage.html` | 1280px | light | [ItemPage-1280-light.png](screenshots/ItemPage-1280-light.png) | the card page with the wishlist line |
| `ItemPage.html` | 1280px | dark | [ItemPage-1280-dark.png](screenshots/ItemPage-1280-dark.png) | the card page with the wishlist line |
| `ItemPagePhone.html` | 390px | light | [ItemPage-390-light.png](screenshots/ItemPage-390-light.png) | the card page in a 390px frame |
| `ItemPagePhone.html` | 390px | dark | [ItemPage-390-dark.png](screenshots/ItemPage-390-dark.png) | the card page in a 390px frame |

Reading at the shot: in every one of the 26 captures `document.documentElement.scrollWidth` equalled `clientWidth` (1280 / 1280, 390 / 390, 700 / 700), so none scrolls sideways.

**AC-5.1: met.** All 26 files exist for the pairs the criterion lists (WishlistPage, AddToWishlist and GotIt at both widths, with every part they hold; WishRow at 1280px; MorePage at 390px and 1280px; AppHeader at 1280px and 700px; ItemPage at 1280px and ItemPagePhone at 390px), each in light and dark. Whether they please is the maintainer's, in the pull request.

### Visual notes

Opened and read with the image reader: `WishlistPage-1280-light`, `WishlistPage-390-dark`, `AddToWishlist-390-light`, `GotIt-1280-dark`, `AppHeader-700-light`, `ItemPage-1280-light`, and also `WishRow-1280-dark`, `MorePage-390-dark` and `ItemPage-390-light`. The other files are the same markup in the other theme or width and were not opened. None of the nine shows clipped text, overlapping elements or unreadable text. What each shows, and every point worth the maintainer's eye:

- `WishlistPage-1280-light`: the six-link header with Wishlist current (ink text, 2px brand underline); the head "Wishlist" and "128 cards"; the filter, "Sort" select and "Filter" button on one line; eight rows, each with its thumbnail, name in the link colour, printing line, counts, the "Market"/"You'd pay" figures right-aligned in mono and the `...` menu; the two "At or under your price" badges whole on one line; "Retired" as a bordered tag inside the Mana Crypt line; the empty-image slot as a pale sunken box; the Pager; then the empty part (a muted box with a link) and the no-match part with the bar kept. Reads cleanly. On a 1280px row the body and prices are far apart (a wide empty middle); that is the row's one-line layout as designed, not a defect.
- `WishlistPage-390-dark`: from 390px the prices drop under the body (Market and You'd pay on one line, the badge under them, left-aligned with the body) and the menu stays at the top right; every figure whole, no clipping, text readable on the dark surface; the empty-image slot is nearly black with a faint border, which reads as a hole against the dark surface (it is the sunken token; noted, not a fault); in the empty part the link "Search cards" wraps to a line of its own, centred. The tab bar and the header are drawn at the foot and head of the frame (see the capture note below).
- `AddToWishlist-390-light`: Printing's two radios, Finish select, Quantity, the price field with its `$` prefix and hints, Note, then the primary and secondary buttons side by side; the four refusals read in red under their fields with the red borders; the long note value is cut at the input's edge (an input scrolling its own text, as any input does); Edit and Remove (the danger button) and the four result lines are whole. No overlap.
- `GotIt-1280-dark`: the chooser (Set select and Filter, "Lightning Bolt 14 in Foil", five rows with "Choose" buttons right-aligned, Pager, Cancel), the two forms with a read-only Printing/Finish as plain text, the refusal in a legible red-pink, three result lines with Undo; the 60-character location name sits inside its line. The forms are a narrow column on the left with the right side empty, as the lots form is (the app's form width); noted, as it makes the 1280px page look sparse.
- `AppHeader-700-light`: both six-link headers fit at 700px with the logo mark standing in for the wordmark and the account button at the right, with room to spare (about 100px, T2's measurement); no link is cut or wrapped; Wishlist current reads as ink text over the underline. Nothing wrong.
- `ItemPage-1280-light`: the line "On your wishlist: want 2" (link text "your wishlist" in the link colour) sits under the card's title row and above the rules box. It looked loose when first shot: about 32px above (between the title row and the line) and about 40px below (to the rules box), because the `c-item__body` flex gap added to the line's own margins, as T6 recorded. **Fixed in `b6270376`** (`.c-wish__onlist` takes a negative top margin of `calc(var(--space-4) * -1)`) and the four ItemPage shots were retaken: read in the browser, the line now starts 8px under the head and ends 24px above the rules box (the normal gap of the flex column), the same at 1280px and in the 390px frame, light and dark; the retaken `ItemPage-1280-light` and `ItemPage-390-light` were opened and show the line close under the type row. The header on this page keeps five links, as decided (the other previews match the live app until #489).
- `WishRow-1280-dark`: the eight rows at 640px on the left (one line each) and at 313px on the right (prices under the body, the badge on its own line); both extra rows (an empty slot with a retired printing, a wide image shown whole with the empty band under it). Reads cleanly. The left column has about 290px of empty space between its eight rows and the next caption because the two columns share grid rows and the 313px column is taller; that is the preview's layout, not a CSS fault.
- `MorePage-390-dark`: Signed in as Sam, Locations, Wishlist, Currency, Export collection, Import collection, Add by number, Users and sign-up, Catalog, Jobs, Sign out; no tab or header link current; rules between the rows; nothing clipped.
- `ItemPage-390-light`: the line sits between the title row with its buttons and the rules box, after the retake the line sits 8px under the head and 24px above the rules box (the 1280px note above).
- Capture note: in the 390px frames the page's fixed header and tab bar are drawn at the head and foot of the whole page, because the frame is as tall as the page; a phone shows them fixed to the screen. This is the method, not a defect.

### AC-1.3

| Part of the criterion | Evidence | Verdict |
|---|---|---|
| The eleven previews have no sideways scroll at 1280px and 390px, light and dark | The T4, T5 and T6 "Previews" tables above: 11 files, 4 cells each, every cell fits (`scrollWidth` at or under `clientWidth`), and a per-element reading (no box past the viewport, no element scrolling its own content) found nothing; the 26 screenshots were each read again at capture (see above) with the same result | met |
| Each text computes to the colour of its token | `spec/system/design_system_wish_list_spec.rb`: "takes token colours and rings a link and the menu's trigger in the light theme" and "... in the dark theme" (the row's name, printing line, counts, prices, note and badge), "mutes the card page's line, spaces it, sets its link in the link colour and rings the link" (the `c-wish__onlist` line), "sets the figures in the mono family outside a table, which a row without the rules does not" (the figures' family); the screens' other parts use existing classes (`c-btn`, `c-field`, `c-status`, `c-section`), whose colours spec 057's token spec holds | met |
| Each interactive element shows the focus ring | The same two colour examples read the focus ring of the row's name link and the menu's trigger in both themes; the form controls, buttons and links of `AddToWishlist` and `GotIt` are the existing `c-btn`, `c-input`, `c-select`, `c-check` and `c-link` classes, whose ring is `components.css`'s and is read by the earlier design-system specs; the one new interactive rule (the Printing radios' coarse floor) is read as a rule (AC-3.2) | met |

### The document criteria the earlier tasks left to this one

Each was read again against the previews and the documents at T8 (headless Firefox, DOM text read; `cmp`, `grep`), not only copied from the earlier rows.

| AC | Evidence read at T8 | Verdict |
|---|---|---|
| 2.1 | `WishRow.html`: the eight rows' text, read from the DOM, is: Lightning Bolt (Any printing, Any finish; Want 4, You own 1; Market from $1.42), Sol Ring (C21 · 263 · Foil; Want 1, You own 0; Note: for the cube; Market $3.10; You'd pay $4.00; At or under your price), Counterspell (MH2 · 267 · Any finish; Want 2, You own 2; Market from $1.05; You'd pay $1.00), Swords to Plowshares (Any printing · Foil; Want 1, You own 3; Market from $2.10; You'd pay $2.50; the tag), Mana Crypt (2XM · 270 · Retired · Foil; Want 1, You own 0; No market price; You'd pay $40.00), Force of Will (ALL · 28 · Nonfoil; Want 9,999, You own 1,204; Market $62,000.00; You'd pay $55,000.00), A card in two currencies (Market from $2.10; You'd pay £3.00), A card with no image (Market from $0.25, no "You'd pay"); they equal decision 4's table and `WishRow.md`'s; a row without a note, price or tag has no line for it (visible in `WishRow-1280-light`) | met |
| 2.5 | The eight menu triggers' `aria-label`s read "Actions for <card>, <printing or any printing>, <finish or any finish>" (for example "Actions for Counterspell, MH2 · 267 · any finish"); size and floor are `TableActions`' (30px with a mouse, `--touch-floor` on a coarse pointer by `additions.css`'s spec 075 rule; headless Firefox has a fine pointer, so the 44px is read as a rule, as spec 060 recorded) | met |
| 3.1 | `WishlistPage.html`: the head "Wishlist" with "128 cards", the filter and the "Sort" select (Name, Market price, Newest), eight rows, "Page 1 of 3", the empty part (no bar) and the no-match part (bar kept) with their sentences, all read from the DOM and visible in `WishlistPage-1280-light` and `-390-dark`; the Phone file is byte-identical (`cmp`) | met |
| 3.2 | `AddToWishlist.html`: the field order Printing, Finish, Quantity, Price you'd pay (USD), Note with their hints; the four refusal sentences read from the DOM equal decision 8's; Edit ("Edit your wish for Sol Ring") and Remove ("Remove Sol Ring from your wishlist?"); the 44px floor as a rule (see AC-2.5); visible in `AddToWishlist-390-light`; Phone file identical (`cmp`) | met |
| 3.3 | `GotIt.html`: the chooser, both forms, the refusal "Enter a number from 1 to 2.", the three result lines each with Undo, read from the DOM and visible in `GotIt-1280-dark`; the 60-character location inside its line, and the 313px measure is the wish spec's "keeps a 60-character location in the real status line inside 313px" and "holds a 60-character Location option inside the form at 313px"; Phone file identical (`cmp`) | met |
| 3.4 | `ItemPage.html` and `ItemPagePhone.html`: "On your wishlist: want 2", link text "your wishlist", between `c-item__head` and `c-rules` (before the stats), identical files (`cmp`); the spacing looked loose at T8 and was fixed in `b6270376` (Visual notes); the criterion is met | met |
| 4.1 | `AppHeader.html`: the two navs read Collection, Decks, Search, Scan, Locations, Wishlist; the first has Collection current, the second Wishlist (ink text, 2px brand underline, visible in `AppHeader-700-light`) | met |
| 4.4 | `MorePage.html`: Locations, then Wishlist, then Currency; no `aria-current`; no sideways scroll at 390px (`MorePage-390-dark`) and at the 361px and 345px frames T6 read | met |
| 4.5 | `TabBar.html` has five tabs (read from the DOM) and `TabBar.md` says in its first paragraph and its "Never more than five tabs" bullet that Wishlist starts in More, after Locations | met |
| 4.6 | From `app/`, after `git fetch origin`: `git diff $(git merge-base HEAD origin/main) -- app/views app/helpers app/controllers app/models app/javascript config db lib` prints nothing (exit 0; merge base `cdc57eb9`, which is `origin/main`'s head at the time). Its control, `git diff --stat $(git merge-base HEAD origin/main) -- app/assets spec docs`, is not empty: 42 files changed, 2691 insertions and 91 deletions (`app/assets/stylesheets/wyrms_hoard/additions.css`, the spec files, the design-system documents and previews), so the empty result is not an empty pathspec | met |
| 1.1, 1.2 | Rows above (T4, T5, T7); nothing changed since | met |

(The paths are relative to `app/`, where the command runs: `app/views` is the Rails app's own `app/app/views` from the repository root.)

### Summary

Spec and check runs recorded in this document:

| Run | Where | Result |
|---|---|---|
| `bin/rspec spec/system/design_system_wish_list_spec.rb spec/design_system_files_spec.rb` | T4 | 38 + 22 = 60 examples, 0 failures (seed 56397) |
| `bin/ci checks` | T7 | all steps green, exit 0 |
| Browser readings of the 11 previews (T4 to T6) | headless Firefox | 44 cells, all fit |
| Screenshots (T8) | headless Firefox | 26 files, all read at 0 sideways overflow; 9 opened and described |
| AC-4.6 diff and its control | T8 | empty; 42 files changed |
| ItemPage screenshots retaken after `b6270376` | headless Firefox | 4 files; the wishlist line is 8px under the head and 24px above the rules box, at 1280px and 390px in both themes |

T8 ran no spec (it changes a document and images). The coordinator's targeted run of the seven files and the final `bin/ci checks` are T9's and are recorded there.

Open for the maintainer, from the Visual notes: the sparse right side of the 1280px forms (the app's own form width), and the nearly black empty-image slot in the dark theme.

## T9: the final runs

| Run | Where | Result |
|---|---|---|
| `bin/rspec` on the seven files (`spec/design_system_files_spec.rb`, `spec/design_system_tokens_spec.rb`, and `spec/system/` `design_system_wish_list_spec.rb`, `design_system_deck_rules_spec.rb`, `design_system_deck_components_spec.rb`, `design_system_scanner_components_spec.rb`, `app_bar_headers_spec.rb`) | at `be146c53`, before the review's fixes | 203 examples, 0 failures (seed 27031) |
| the same seven files | after the review's fixes (one new example, "No market price") | 204 examples, 0 failures (seed 17835) |
| `bin/ci checks` | at `be146c53`, and again after the review's fixes | green both times (RuboCop, YARD, comment ratchet, Brakeman, bundler-audit, importmap audit, licences: 151 components, old-name check) |
| `git merge origin/main` | before the review | already up to date |
| AC-4.6 diff | from `app/`, empty; control non-empty | recorded in the T8 section |

The full `bin/ci` and the weekly serial run are the push's: the pre-push hook runs them under the coordinator's slot.

## Implementation review

SPEC-ALIGNED WITH NOTES

Read-only review on Opus, effort high, one round, of the branch at `be146c53` (spec 0.3.2). It ran no test, by instruction; the pass counts above are the author's. No Critical finding. Every acceptance criterion is met, AC-3.1 only in part (the Pager is drawn under the main screen's rows, not in a part of its own, as disclosed in the T4 section).

Findings and what became of each:

| # | Finding | Outcome |
|---|---|---|
| Important 1 | no recorded run covers the final code | this section |
| Important 2 | the README said all previews draw six links | fixed: the `AppHeader`, `MorePage` and wish list previews draw six; the others keep five until #489 |
| Important 3 | the specs index row said Draft and none | fixed: Approved (Gate A, 2026-12-23; not merged), plan present |
| Minor 1, 2, 3 | superseded margins read as current; spec version; the control count | fixed in this document |
| Minor 4 | the screenshot table said "the Pager part" | fixed: the Pager sits in the list's screen |
| Minor 5 | the sort says Name but the samples follow decision 4's order | `WishlistPage.md` says so |
| Minor 6 | 313px is not the narrowest live container | `WishRow.md` says the width is the one measured at and that a live page can be 312px or 297px; the row wraps |
| Minor 7 | the "No market price" colour was untested | a new example, with the plain price as its control |
| Minor 8 | the spec fixture put Retired after the finish | the fixture puts it before, as `WishRow.md` writes it |
| Minor 11 | the placement guard did not order the block after the Licences and Untabbed shell blocks | two index comparisons added |
| Minor 12 | the probe summary was out of date | reworded |
| Minor 13 | `GotIt.md` named a route without saying it is not decided | a comment in the form says the route is #492's |
| Minor 9, 10 | a tall image is untested; two examples overlap | left: the thumbnail rule is the one the spec 019 doc gives (`object-fit: contain` in a slot at 63:88) and the 639px example is cheap; neither changes a criterion |

Declined to judge by the reviewer, and so open: F, W and the 19px spare need a browser (they are the author's measurements from headless Firefox); the "MH2 · 138" sample as a Lightning Bolt printing in `GotIt.html` (a sample, labelled as Magic); visual taste.

## Distillation (`distill-feature`)

The feature's current rules are the design system's own documents: the four new component documents, the README's Navigation, Components, App additions and Iconography lines, the previews and `additions.css`, so there is no `docs/architecture/` area doc to write, as for spec 060. The index row is Frozen by the design system README, its Plan reads "retirement owed", and the supersessions are in the rows of 021, 057, 062 and 092 and in the Supersedes cell of this row. No ADR is proposed: the header rule is recorded in spec 105 decision 10. The plan is retired in a housekeeping commit after the merge.
