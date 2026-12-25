# WishRow

One wish on the Wishlist page: the card's thumbnail, its name, the printing and finish asked for, what you want and own, the market price and the price you'd pay, and a "…" menu. A row, not a tile. The samples are Magic: The Gathering cards (spec 105 decision 4); the row's rules name no collectible.

**Markup** — a `ul.c-wishlist` of `li.c-wish` inside a `.c-collection`, the container the row answers (the same `collection` container the tables use). The consumer provides every word and figure; the row does no work of its own.

```html
<div class="c-collection">
  <ul class="c-wishlist">
    <li class="c-wish">
      <a class="c-wish__image" href="#" tabindex="-1" aria-hidden="true"><img src="…" alt="" width="56" height="78"></a>
      <div class="c-wish__body">
        <a class="c-wish__name" href="#">Sol Ring</a>
        <span class="c-wish__printing">C21 · 263 · Foil</span>
        <span class="c-wish__counts">Want <span class="is-data">1</span> · You own <span class="is-data">0</span></span>
        <span class="c-wish__note">Note: for the cube</span>
      </div>
      <div class="c-wish__prices">
        <span class="c-wish__market">Market <span class="is-data">$3.10</span></span>
        <span class="c-wish__pay">You'd pay <span class="is-data">$4.00</span></span>
        <span class="c-badge c-badge--success"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m5 12 5 5 9-10"/></svg>At or under your price</span>
      </div>
      <details class="c-menu c-wish__menu" data-controller="menu">
        <summary class="c-btn c-btn--ghost c-btn--sm c-btn--icon" aria-label="Actions for Sol Ring, C21 · 263 · Foil"><svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="5" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="19" cy="12" r="1.8"/></svg></summary>
        <div class="c-menu__list"><a class="c-menu__item" href="#">Got it</a><a class="c-menu__item" href="#">Edit</a><div class="c-menu__sep"></div><a class="c-menu__item c-menu__item--danger" href="#">Remove</a></div>
      </details>
    </li>
  </ul>
</div>
```

The parts that come and go (spec 105 decisions 3, 4 and 5). A part that is absent is left out of the markup, with no empty line where it would sit:

```html
<!-- a card with no image: an empty, decorative slot of the thumbnail's size (no link, no img) -->
<span class="c-wish__image" aria-hidden="true"></span>
<!-- a card with no printing at all has no card page: the empty slot, and the name as text, not a link -->
<span class="c-wish__name">Sol Ring</span>
<!-- a retired printing: the tag after the set and number, before the finish, the line reading "2XM · 270 · Retired · Foil" -->
<span class="c-wish__printing">2XM · 270 · <span class="c-tag">Retired</span> · Foil</span>
<!-- no market price, and a price from the printings when no printing is named -->
<span class="c-wish__market is-muted">No market price</span>
<span class="c-wish__market">Market from <span class="is-data">$1.42</span></span>
<!-- a price in another currency than the account's, written with its code -->
<span class="c-wish__market">Market from <span class="is-data">$2.10 USD</span></span>
<!-- a twin's price: the tag after the amount, inside the market line (spec 124 decision 5, AC-1.7) -->
<span class="c-wish__market">Market <span class="is-data">$3.10</span> <span class="c-price__tag">English printing</span></span>
```

**Why a row, not a tile (spec 105 decision 2).** A wish carries two counts, two prices, a tag and a note, which a grid tile cannot hold in a readable line, and spec 094's own sketch is rows. `UnownedTile` stays the tile for a card you don't own wherever a tile is shown (search results, a card's printings); a grid of wishes, if one is ever asked for, would use that pattern. The Wishlist page is a list. The row says "You own 0" in words, as the tile says "Not owned", and never fades, tints or overlays the image.

**The sample rows (spec 105 decision 4).** The words are spec 094 decision 9's: "Any printing", "Any finish", "Want N", "You own N", "Market $X", "Market from $X", "No market price", "You'd pay $X", "At or under your price", "Retired". The preview draws these eight rows; the names are Magic samples, and the last two stand for their state.

| Row | Printing line | Counts | Market | You'd pay | Tag | Note |
|---|---|---|---|---|---|---|
| Lightning Bolt | Any printing · Any finish | Want 4 · You own 1 | Market from $1.42 | none | none | none |
| Sol Ring | C21 · 263 · Foil | Want 1 · You own 0 | Market $3.10 | You'd pay $4.00 | At or under your price | Note: for the cube |
| Counterspell | MH2 · 267 · Any finish | Want 2 · You own 2 | Market from $1.05 | You'd pay $1.00 | none | none |
| Swords to Plowshares | Any printing · Foil | Want 1 · You own 3 | Market from $2.10 | You'd pay $2.50 | At or under your price | none |
| Mana Crypt | 2XM · 270 · Retired · Foil | Want 1 · You own 0 | No market price | You'd pay $40.00 | none | none |
| Force of Will | ALL · 28 · Nonfoil | Want 9,999 · You own 1,204 | Market $62,000.00 | You'd pay $55,000.00 | none | none |
| A card in two currencies | Any printing · Any finish | Want 1 · You own 0 | Market from $2.10 USD | You'd pay £3.00 | none (two currencies) | none |
| A card with no image | Any printing · Any finish | Want 1 · You own 0 | Market from $0.25 | none | none | none |

The menu names of the same rows (see "The menu" below):

| Row | Trigger's name |
|---|---|
| Lightning Bolt | Actions for Lightning Bolt, any printing, any finish |
| Sol Ring | Actions for Sol Ring, C21 · 263 · Foil |
| Counterspell | Actions for Counterspell, MH2 · 267 · any finish |
| Swords to Plowshares | Actions for Swords to Plowshares, any printing, Foil |
| Mana Crypt | Actions for Mana Crypt, 2XM · 270 · Foil |
| Force of Will | Actions for Force of Will, ALL · 28 · Nonfoil |
| A card in two currencies | Actions for A card in two currencies, any printing, any finish |
| A card with no image | Actions for A card with no image, any printing, any finish |

**Anatomy (spec 105 decision 3).**

- From 640px of the row's container: thumbnail, body, prices and menu, left to right, centred on one line. The body is the card's name (the link to its card page, `brand`, semibold), then a muted line with the printing and finish, a muted line with the counts, and, when there is one, the note as a muted line "Note: for the cube". The prices block is right-aligned: "Market $3.10" (or "Market from $1.42", or "No market price" muted), "You'd pay $4.00" when there is one, and the tag.
- Below 640px of the container: the thumbnail and body share the first line, the menu stays at the top end of it, and the prices block drops under the body and wraps, the tag on a line of its own when it doesn't fit beside the figures.
- The row answers its container (`@container collection`), never the window, so the same row at 639px has the prices below in a window wider than 640px. The app shell answers the viewport; the row doesn't.
- Every figure is `is-data` (mono). The export gives `is-data` its mono face only inside a table, so the row sets it itself (`.c-wish .is-data`).
- The thumbnail is 56px wide in a slot at 63:88, shown whole (`ImageFit`: `object-fit: contain`), on the slot's `surface-sunken` ground, never cropped, faded, tinted, filtered or blended. The image is decorative (`alt=""`): the name is the link, so the thumbnail's own link is `aria-hidden` and out of the tab order (`tabindex="-1"`).
- A card with no image shows an empty, `aria-hidden` sunken slot at the same 56px by 63:88, not the tile's name-in-a-box fallback, which would not fit 56px (the table's precedent, `CollectionTable`). Its name is still the link to its card page.
- A card with no printing at all has no card page: the slot is empty and the name is plain text in `ink`, with no link and no underline on hover (`span.c-wish__name`; spec 110 decision 5, AC-3.7).

**The rules (spec 105 decisions 4, 5 and 6).**

- The name is the printing's for a wish that names one (localized for a non-English printing) and the card's for any printing. A wish for any printing is drawn with the newest English searchable printing, else the newest searchable one, else the newest of any; it never reads "Retired", since it names no printing (spec 110 decision 5).
- "You own" is an exact match: the copies of the card, or of the printing the wish names, narrowed to the finish when it names one. A copy with no recorded finish counts only towards "any finish"; copies in decks count; proxies never do (spec 110 decision 6).
- A named printing always shows its finish, "Nonfoil" included: "ALL · 28 · Nonfoil", "C21 · 263 · Foil". A wish for any printing says "Any printing", and a wish for any finish says "Any finish".
- "Retired" is a `c-tag` after the printing's set and number, this spec's choice (the printings page writes it as muted text). A wish on a printing the catalog retires stays, tagged "Retired", as owned copies do (spec 094).
- The tag is a success badge: `c-badge c-badge--success` with the check icon `Badge` draws, the words "At or under your price" and no class of its own. It shows only when the row has both prices, the market price is in the account's currency and it is at or under the price you'd pay (spec 124 decision 4, AC-1.1, AC-1.2). A row in two currencies shows both and no tag, since nothing is converted (AC-1.8); a row with no market price shows no tag (AC-1.6). The words and the icon carry the meaning, never the colour alone. Its label is longer than `Badge`'s one or two words, an exception `Badge` records: it is never cut or wrapped inside, about 165px wide, so it fits a 313px row on its own line.
- "You own" at or above "Want" is shown as is, with nothing marking it. A wish for 4 is one row.
- The source and the date of the prices are a note under the list, once, not a row's (`WishlistPage`; spec 124 decision 6, AC-1.9, which reads spec 094 decision 9's "footer line" as that note).
- "Market $X" is the price of a wish that names a printing and a finish; a wish that leaves either open reads "Market from $X", even when only one price was found (spec 124 decision 3). Which price that is: [collection and lots](../../architecture/collection-and-lots.md#the-wish-list).
- A row with no market price reads "No market price", muted, with or without a price you'd pay. A row whose collectible type has no price source shows no market line and no tag, and without a "You'd pay" it has no prices block (spec 124 decision 5, AC-1.6, AC-1.11).
- A price that is another printing's carries `MarketPrice`'s tag, "English printing" (the language's name from the source), after the amount; a price in another currency than the account's is written with its code (spec 124 decision 5, AC-1.7, AC-1.8).
- A row with no price, no tag or no note has no empty line where it would sit: the part is left out.

**The menu (spec 105 decision 6).** The row's "…" is `TableActions`' `Menu`: Got it, Edit, then after a separator Remove (`c-menu__item--danger`, last, to a confirm page; `ConfirmPage`). The trigger's name carries the card, the printing and the finish, because one card can be wished twice: "Actions for Sol Ring, C21 · 263 · Foil" for a named printing and finish; "any printing" and "any finish" in lower case when the wish doesn't name one ("Actions for Lightning Bolt, any printing, any finish", "Actions for Swords to Plowshares, any printing, Foil", "Actions for Counterspell, MH2 · 267 · any finish"). A named printing is written as the printing line writes it, `SET · number`, and "Retired" is left out of the name. The trigger is `TableActions`' small icon button, 28px square with a mouse and at least 44px square on a touch screen (README, Touch rule, spec 075); a row near the bottom of a phone opens its menu clear of the tab bar (`Menu`, spec 074). Got it, Edit and Remove are `GotIt` and `AddToWishlist`.

**Widths (spec 105 decisions 3 and 5).**

- The width the row is measured at is 313px: a 360px phone, less the classic scrollbar and the page's 32px of gutters, as spec 060 measured. A live page's body also keeps the browser's 8px margins, so a container can be a few pixels narrower (312px, or 297px with a classic scrollbar); the row wraps rather than overflows, and a row never scrolls sideways at 313px.
- The name, the printing line, the counts, the note and the prices break inside a word and may shrink: a 141-character name or a 200-character note with no space stays in a 313px row, breaking inside the word. The widest figures, "Want 9,999 · You own 1,204" and "Market $62,000.00 · You'd pay $55,000.00", fit at 313px.
- "Market from $62,000.00 USD" with "English printing" and "You'd pay £99,999,999.99", and in one currency the same row with both tags, read whole, with no sideways scroll, at 313, 639, 640, 899 and 900px of container (spec 124 AC-3.4; `spec/system/wishlist_prices_spec.rb`).
- The preview shows the part at both widths side by side, a 640px container and a 313px one, and an image that isn't 63:88 shown whole in the slot.

**Focus and touch.** The name link and the menu trigger show the 2px `focus` ring on keyboard focus. Text takes only token colours (`ink`, `ink-muted`, `brand`, `success`). On a touch screen the "…" trigger takes the 44px floor from the existing Touch rule; nothing in the row sets a height of its own.

**The card page's line (spec 105 decision 12).** `ItemPage` says when a card is on the list, in a muted paragraph after the type line and before the rules text and the stats:

```html
<p class="c-wish__onlist">On <a href="#">your wishlist</a>: want 2</p>
```

The link text is "your wishlist", to the Wishlist; the number is the sum of the card's wishes, whichever printing they name. It is `ink-muted`, its link in the app's link colour with the `focus` ring. Directly in the card body it sits close under the head: the body's flex gap (`space-6`) supplies the room, and the line pulls up by `space-4` (a top margin of minus `space-4`, so 8px under the head and the gap below). Inside a face section (`c-face`) it takes no margin (`ItemPage`).

Used by `WishlistPage`. The preview is `previews/WishRow.html`: the eight sample rows in a 640px and a 313px container, then a retired printing with no image and an image of another proportion.

**In the household collection** (spec 127). A row's counts read "Want 1 · The household owns 0", and the card page's line "On the household wishlist: want 2" (AC-1.2, AC-1.3). "You'd pay" and "At or under your price" stay (decision 4).
