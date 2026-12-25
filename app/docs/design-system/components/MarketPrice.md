# MarketPrice

What a printing trades for, with where the price comes from and the day it is current as of. It appears in three places: a block on the card page, one row per finish; a Market cell in each row of the collection table with one note under the table; and a line in each row of the Wishlist with one note under the list. Nothing else shows a market price (spec 101 decision 8; spec 124, which adds the wish row).

**What the page provides**: the prices, read by `Prices::Reader` and prepared by the controller (a view runs no query); the words come from the source (its label for the series, its name, its address and its attribution text), so the pattern names no marketplace.

## The card page's block

A `<section class="c-price">` in the item's body, after the card's details and before the collector's stats, shown to every viewer (a visitor of an open catalog sees it too). The heading is the page's section head.

```html
<section class="c-price" id="market-price">
  <div class="c-section__head"><h2 class="c-section__title">Market price</h2></div>
  <ul class="c-price__rows">
    <li class="c-price__row"><span class="c-price__finish">Nonfoil</span><span class="c-price__amount">$1.42</span></li>
    <li class="c-price__row"><span class="c-price__finish">Foil</span><span class="c-price__amount">$3.10</span></li>
    <li class="c-price__row"><span class="c-price__finish">Etched</span><span class="c-price__amount is-muted">No price</span></li>
  </ul>
  <p class="c-price__source">TCGplayer market price via <a href="https://scryfall.com/docs/api" rel="noopener">Scryfall</a> · as of Nov 12</p>
  <p class="c-price__source">Shown in US dollars; not converted to GBP.</p>
  <p class="c-price__source">Price of the English printing, MH3 · 214</p>
  <p class="c-price__source">Prices are provided by the source…</p>
</section>
```

- **Rows.** One per finish the printing lists, in the finish order the collectible's vocabulary gives (nonfoil, foil, etched). The finish is on the left, the amount on the right in mono, so digits line up. A finish with no price reads "No price" in `ink-muted`.
- **Absence.** A printing with no priced finish, or with no listed finish, shows "No market price for this printing." in place of the rows. An instance with a source and no finished refresh shows "Market prices haven't been loaded yet." A printing of a type with no price source shows no block at all.
- **The source line.** "<series label> via <source name> · as of <date>". The source's name is a link with `rel="noopener"` only when the source gives an `https` address, and plain text otherwise; the link is brand-coloured with no underline until hover, as the footer's links are. The date is "Nov 12" in the current year and "Nov 12, 2025" in another, in UTC.
- **The currency sentence.** Shown only when the price is not in the currency asked for. A collector reads "Shown in US dollars; not converted to GBP." (their own currency's code at the end); a visitor, who has no account currency, reads "Shown in US dollars." The amount is then written with its code: "$1.42 USD". A price is never converted, and never written with the symbol of a currency it is not in.
- **A twin's price.** A printing whose price is another printing's reads "Price of the English printing, MH3 · 214" under the source line (the language's name comes from the source).
- **The attribution.** The source's attribution text, once, as the last paragraph.
- Every line is `ink-muted`, 13px, and wraps; an amount never wraps.

## The collection table's cell and note

The column is "Market", after "Paid": `th.is-num.is-opt` and `td.is-num.is-opt`, so it hides on a phone with the other optional columns. It also carries `c-table__market`, which hides the column for a container of 640 to 899px, and the same rule hides the note under the table, named as the table's later sibling (`.c-table ~ .c-price__note`), so a note that follows no table, such as the wish list's, shows at every width (spec 101 AC-2.8; spec 124 FR-2, AC-3.4): the #208 and spec 048 sizing of the name column leaves that band no room for the column, and the widest realistic row (a 20-character name, a place, a paid price, a three-digit price with its currency code and the twin's tag) needs a table 859.5px wide, so it fits a container from 900px up. The price is in the phone line below 640px, a 640 to 899px table shows no market price, and the card page always does. The cell is one copy's price, never multiplied by the row's quantity.

```html
<th class="is-num is-opt c-table__market">Market</th>
…
<td class="is-num is-opt c-table__market"><span class="c-price__amount">$3.10</span> <span class="c-price__tag">English printing</span></td>
<td class="is-num is-opt is-muted c-table__market">—</td>
…
<p class="c-price__note">TCGplayer market price via <a href="https://scryfall.com/docs/api" rel="noopener">Scryfall</a> · as of Nov 12</p>
```

- A row with no price (a lot with no finish, a finish the source does not quote, no refresh yet) shows a muted "—".
- A price that is another printing's carries the tag **English printing** (the language's name from the source): a dashed 1px `ink-muted` outline and the words, 20px high on one line, `radius-sm`, never a fill and never a colour, as `ProxyTag` is built. In the Market cell the tag drops under the price when the cell is narrow, and its words may stack on two lines ("English" over "printing", the tag growing a line, never clipped), which takes that widest row's table down to 859.5px; the price itself stays whole. The tag is repeated in the phone line, right after the price, because the cell that carries it is hidden there.
- The note under the table is the source line once, then the currency sentence when there is one, each its own `c-price__note` paragraph; or "Market prices haven't been loaded yet."; or, when a source is loaded but no row of the page has a price (every lot without a finish, say), "No market price for the rows on this page." The table shows neither the column nor the note when the collection's types offer no price source.
- The grid's tiles show no price.

## The phone line

Below 640px of the container the Market column is hidden, and the price goes into the line under the name (`c-table__sub`), after the finish, condition and language and before the place, so the place stays last: "MH3 · 214 · Foil · NM · EN · $1.42 · Binder", and a price that is a twin's carries its tag after it: "MH3 · 214 · Foil · NM · JA · $3.10 English printing · Binder". A row with no price adds nothing to the line, which is then exactly what it was.

## The wish row and the note under the list

The row is `WishRow`'s: the market line is its `c-wish__market`, not a `c-price__amount`, and reads "Market $X", "Market from $X" or "No market price" muted. A twin's price carries `c-price__tag` after the amount, and a price in another currency is written with its code. The note is the table's, the same paragraphs and sentences, under the `ul.c-wishlist` and built from the prices the rows shown carry (`WishlistPage`, which also uses `c-price__note` for the line a price sort over its limit shows above the list) (spec 124 decisions 5 to 7, AC-1.7 to AC-1.10).

```html
<span class="c-wish__market">Market <span class="is-data">$3.10</span> <span class="c-price__tag">English printing</span></span>
…
<p class="c-price__note">TCGplayer market price via <a href="https://scryfall.com/docs/api" rel="noopener">Scryfall</a> · as of Nov 12</p>
```

## States

| State | Card page | Table | Wishlist |
| --- | --- | --- | --- |
| Priced | amount per finish, source line, attribution | amount, note | "Market $X" or "Market from $X", note |
| Finish with no price | "No price" muted | "—" muted | the lowest of the other finishes asked, else "No market price" |
| No finish priced | "No market price for this printing." | every cell "—", note "No market price for the rows on this page." | every row "No market price", the same note |
| No finished refresh | "Market prices haven't been loaded yet." | cells "—", the note says the same | rows "No market price", the note says the same |
| Type with no source | no block | no column, no note | no market line; no note when no row has a source |
| Price in another currency | "$1.42 USD" and the sentence | "$1.42 USD" and the sentence once in the note | "$1.42 USD", no "At or under your price", the sentence once in the note |

Both themes use tokens only; text holds 4.5:1 on `surface` and `surface-raised`.
