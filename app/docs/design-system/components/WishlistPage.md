# WishlistPage

The cards you want: the page head, a filter and a sort, one row per wish and the pager. Shown for Magic: The Gathering cards (the samples are Magic ones, spec 105 decision 4); the page's rules name no collectible.

**Markup** — the app bar with six links, Wishlist current, then `main` with the page class `c-wishes` beside `c-main` and `c-page`, and the whole list in a `.c-collection`.

```html
<body class="c-shell">
  <header class="c-appbar">…brand, nav (Collection, Decks, Search, Scan, Locations, <a aria-current="page">Wishlist</a>), avatar…</header>
  <main class="c-main c-page c-wishes">
    <div class="c-pagehead">
      <div><h1 class="c-pagehead__title">Wishlist</h1><p class="c-pagehead__stats">128 cards</p></div>
    </div>
    <div class="c-collection">
      <form class="c-filterbar" role="search" action="/wishlist" method="get">
        <label class="c-input"><svg …search…/><input type="search" name="q" placeholder="Filter by name" aria-label="Filter by name"></label>
        <div class="c-filterbar__filters">
          <label class="c-select"><span class="c-field__label">Sort</span><select name="sort"><option value="name" selected>Name</option><option value="market">Market price</option><option value="newest">Newest</option></select></label>
          <input type="submit" value="Filter" class="c-btn c-btn--secondary c-btn--sm">
        </div>
      </form>
      <ul class="c-wishlist">…one li.c-wish per wish (WishRow)…</ul>
      <p class="c-price__note">TCGplayer market price via <a href="https://scryfall.com/docs/api" rel="noopener">Scryfall</a> · as of Nov 12</p>
      <nav class="c-pager" aria-label="Pagination">…Page 1 of 3…</nav>
    </div>
  </main>
  <nav class="c-tabbar" aria-label="Main">…five tabs, none current…</nav>
</body>
```

- **The head** (spec 105 decision 7): `c-pagehead` with the title "Wishlist" and a muted `c-pagehead__stats` line "128 cards". The number counts the wishes across all pages, not the rows shown; a wish for 4 is one card of the list. The page has no actions in its head at any width: adding is from a card's page.
- **The bar** is `FilterBar` with the name filter, a GET form with a "Filter" submit as the collection's, and one sort select, "Sort": Name, Market price, Newest. It is a `FilterSelect` use, except that its name is visible: the label's text "Sort" is a `c-field__label` span, as number entry's Language is, not `c-sr`. The choice is a URL parameter (`sort=name`, `market` or `newest`), so a sorted, filtered page is a link. Name is the default, and what any other value reads as (spec 124 AC-2.1, AC-2.4).
- **The rows** are `WishRow`, in order of the sort (the preview's eight samples follow decision 4's table, not a name order, because they show states). The page carries `c-wishes`, the class every wish page shares: a long card name in a page title or the Remove heading breaks inside a word, and so does the status line, a sibling before `main`, which `body:has(.c-wishes)` reaches. Since spec 113 the status line's wrap is global (`StatusMessage`), so that scoped rule is redundant; it stays.
- **The over-limit line** (spec 124 decision 7, AC-2.6). The market price order works while the filter keeps at most 1,200 wishes. Above that the rows are in the Name order, the select still says "Market price", each row still shows its price, and one line sits above the list: a `MarketPrice` note paragraph, not a live region, at every width.

  ```html
  <p class="c-price__note">Sorting by market price works for up to 1,200 wishes. Filter by name to sort these.</p>
  <ul class="c-wishlist">…</ul>
  ```

- **The note** (spec 124 decision 6, AC-1.8 to AC-1.12). One note under the list, above the pager, says where the prices of the rows shown come from, never once a row and not in the app's footer. It is `MarketPrice`'s note, shown at every width: the source line, then the currency sentence when a shown price is in another currency; or, when no row shows a price, "Market prices haven't been loaded yet." (a source with no finished refresh) or "No market price for the rows on this page.". A page with no rows, or none of a type with a price source, has no note.
- **The pager** is `Pager` ("Page 1 of 3"). It renders nothing for one page. The preview draws a list of 128 cards with the first eight rows, so the screen shows the pager; a page holds more rows than the eight the preview draws.
- **The navigation.** Wishlist is the current section of the wide header (`aria-current="page"`: a 2px `brand` underline and `ink` text), the sixth link after Locations (`AppHeader`). On a phone no tab is current while the page is open, because Wishlist starts in More and the tab bar keeps its five tabs (`TabBar`, `MorePage`; spec 057 decision 6, spec 094 decision 10), as for Locations. The add, Edit, Remove and Got it pages carry `c-wishes` and mark no section current, as the card page's own forms don't.

**An empty wishlist** shows no filter bar, since there is nothing to filter (`EmptyState`): the head, then one sentence on what the list is and one next step.

```html
<p class="c-empty">Your wishlist lists the cards you want. Search for a card and choose Add to wishlist. <a href="/catalog/entries">Search cards</a></p>
```

**A filter that matches nothing** keeps the bar, with what was typed in it, and says `EmptyState`'s sentence:

```html
<p class="c-empty">No cards match "zzz". Check the spelling or try part of the name.</p>
```

**What a change says.** A `StatusMessage` in the live region under the header says what a change did, one sentence with exact numbers:

- After the add form merges into a wish already on the list, the card page says "You now want 3." (`AddToWishlist`);
- After Edit, "Saved your wish for Sol Ring.", or "You now want 3." when the edit merged two wishes into one; after Remove, "Removed Sol Ring from your wishlist.";
- After Got it, a `StatusAction` with Undo, for example "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1."; after its Undo, "Undid 2 × Sol Ring (C21 · 263), and you now want 3.", or an alert (`GotIt`).

A location name with no space stays inside the message at 313px (`c-wishes` reaches the status line).

**The filter, the order and the pages (spec 110 decision 11).** The filter matches the card's name, or the wished printing's name or localized name, trimmed and cut as the collection's is. Name orders by the card name, Market price by the price the row shows, cheapest first with unpriced wishes last (spec 124 decision 7), Newest by when the wish was made; the full order is in [collection and lots](../../architecture/collection-and-lots.md). A page holds 120 wishes. The filter and sort are in the address, the pager keeps them, and Got it, Edit and Remove come back to the same filter, sort and page (spec 124 FR-2, AC-2.3, AC-2.5). Back fetches the page again (`turbo-cache-control: no-cache`), so it never shows a stale filter.

**Widths.** The rows answer their container at 640px (`WishRow`). The head wraps, the bar follows `FilterBar`'s narrow layout below 640px of the collection, and nothing on the page scrolls sideways at 313px of container. A phone's tab bar is as on every page.

Previews: `previews/WishlistPage.html` and `previews/WishlistPagePhone.html` (the same markup, the phone file opened in a 390px frame): the screen, then the empty list, the filter that matches nothing and the over-limit line as labelled parts. The add form is `AddToWishlist` and the Got it pages are `GotIt`; the row is `WishRow`.

**In the household collection** (spec 127). The empty page says "The household wishlist lists the cards the household wants."; the lines afterwards are "The household now wants 3.", "Saved the household wish for Sol Ring.", "Removed Sol Ring from the household wishlist.", and Got it's and its Undo's as `GotIt` gives them (AC-1.3, AC-2.1).
