# ItemPage

One card in your collection, at desktop width: the card image, its rules text, what you own, every printing, the decks using it and where it is legal. Shown here for a Magic: The Gathering card.

**What the page provides**: the card's data (name, type line, mana cost, rules text, printings, legality; from your card data source, e.g. MTGJSON), the collector's copies grouped into lots, the decks that use it, and the image of the printing being shown.

```html
<body class="c-shell">
  <header class="c-appbar c-appbar--detail">…back link, brand, nav, avatar…</header>
  <main class="c-main c-page">
    <ol class="c-crumbs">…Collection / Trading cards / Lightning Bolt…</ol>
    <div class="c-item">
      <div class="c-item__media"><div class="c-item__image"><img …></div><p class="c-item__caption">Showing your 2X2 · 117 foil</p></div>
      <div class="c-item__body">
        <div class="c-item__head">…c-item__title, c-item__type (category chip, type line, ManaCost), c-item__actions: Add to deck (secondary, the decks icon), Add a copy (primary), the … menu…</div>
        <p class="c-wish__onlist">On <a href="…">your wishlist</a>: want 2</p>
        <p class="c-rules">…rules text…</p>
        <dl class="c-stats c-stats--three">…Owned, In decks, Free to use…</dl>
        <section>…Your copies (c-table in .c-collection)…</section>
        <section>…Printings…</section>
        <section>…In decks (c-table in .c-collection: Deck, Zone, Owned, Proxy)…</section>
        <section>…Format legality (c-legality)…</section>
      </div>
    </div>
  </main>
</body>
```

**Order of sections** (most-used first; the wishlist line, when there is one, comes before the rules text): stats, your copies, printings, in decks, format legality. Keep this order for every card game; a game without formats simply drops the legality section.

- **Head actions.** For a signed-in collector: `Add to deck` (a secondary link to `AddToDeck`, class `c-item__adddeck`, shown when the printing can be added to a deck), `Add a copy` (primary) and the `…` menu, drawn when the printing can be wished or has a Scryfall link: "Add to wishlist" (the bookmark) first, then "View on Scryfall" (spec 110 decision 4). A visitor sees neither button nor "Add to wishlist". The stats strip, Your copies and In decks are the page's body and the actions take no room from them (spec 071 decision 1). Below 640px of the page container the `Add to deck` link drops its icon and the row's gap is `var(--space-1)`, so the three controls stay on one line at 360px (spec 071 AC-1.5; the rule is in `additions.css`).
- **On your wishlist (spec 105 decision 12).** A card that is on the wishlist says so in a muted paragraph, `c-wish__onlist`, after the head and the type line and before the rules text and the stats (spec 110 AC-5.1). The app's card page draws the type line and rules text in a section per face (`c-face`), so there the line sits inside the first face's section, under its type line; a printing with no face data has it after the faces or, with no card data at all, after the head: `<p class="c-wish__onlist">On <a href="/wishlist">your wishlist</a>: want 2</p>`. The link text is "your wishlist" and goes to the Wishlist; the number is the sum of the card's wishes, whichever printing and finish they name (two wishes, one for 1 and one for 2, read "want 3"). The line is `ink-muted`, 14px. Directly in the card body it sits close under the head (the body's flex gap, `space-6`, gives the room; a top margin of minus `space-4` leaves 8px above and the gap below); inside a face section it takes no margin (`.c-face .c-wish__onlist`), the section's gap giving the room. Its link in the app's link colour (`brand`, underlined on hover) with the 2px `focus` ring; it has no icon. A card on no wishlist has no line and no empty paragraph. The words are the card page's, not the row's: the row says "Want 2" (`WishRow`). "Add to wishlist" stays the item of the "…" menu (the bookmark icon). The block is in `additions.css` under "Wish row (spec 105)".
- **Stats** answer the player's question first, three across at every width (`c-stats c-stats--three`): Owned ("N printings"), In decks ("in N decks") and Free to use ("not in a deck"). Free to use is the copies you own minus the copies in any deck zone, Considering included. A proxy never counts in Owned, In decks or Free to use (the README's Decks section). Est. value waits for prices: when it returns, the strip is the plain four-up `c-stats` again (spec 057 decisions 7, 8). The three numbers are always shown, 0 included; In decks counts the decks that hold at least one owned copy, so a deck with only a proxy is not counted (spec 073 decision 3). In the household collection, while members have borrowed copies of the card, a fourth stat "Borrowed" ("by members") follows and the strip is `c-stats c-stats--four`, so the four add up to Owned (`BorrowedCopies`, spec 142).
- **Your copies** are lots: one row per printing + finish + condition + language + location. A deck is a location, so copies in a deck appear here, the place written Deck › Zone (the README's Decks section). Each row has its own "…" menu (edit, move, remove); `Edit many` goes to bulk mode for this card's lots.
- **Printings** lists every known printing. Ones you don't own are muted with an `Add` ghost button, which makes this the fastest way to add a specific printing. The printing shown in the image is tagged `Shown`; clicking a row shows that printing's image.
- **In decks** is a full-width section after Printings, with Format legality below it. It is `CollectionTable`'s pattern (a `c-table` in `.c-collection`, numeric cells `is-num`): columns Deck (the deck's name as `TableItemLink` documents, its format muted beside it), Zone, Owned and Proxy, with a Borrowed column between Owned and Proxy only while a copy of the card is borrowed into a deck (a plain count or a muted dash, never a tag; a zone with only borrowed copies has Owned 0; neither the stats nor the count beside the heading counts them, spec 142). Owned counts the copies of the card in that zone and Proxy the proxies of the card in it, each across every printing, finish and condition; the Proxy column is always shown, with a muted dash for none; a zone with only a proxy has Owned 0 (spec 073 decisions 4 and 6). The count beside the heading reads "4 copies in 2 decks · 2 proxy" ("proxy" has no plural, as the deck pages say it; proxies only "2 proxy"; none, no count), and a card in no deck shows "This card isn't in any of your decks." with an "Add to deck" link when the printing can be added (spec 073 decision 5). When the section is narrower than 640px (a phone, or a laptop window with a narrow page column: the table's own container query) Zone folds under the deck name with the format (`c-table__sub`, "Modern · Main"), as in the other tables. The section adds three rules to `additions.css`, each scoped to `#in-decks` under the `(spec 073)` heading (spec 073 decision 10): a deck's name wraps at every width (`td:first-child`, `white-space:normal` and `overflow-wrap:anywhere`); below 640px of the page container the head wraps and the head count takes its own line (`.c-section__head` `flex-wrap:wrap`, `.c-section__count` `flex-basis:100%` and `white-space:normal`), as the deck pages' zone heads do, because the count's ellipsis cut "2 copies in 1 deck · 1 pr…" at 360px (AC-5.5); and the empty state's "Add to deck" link doesn't break across lines (`.c-empty a`, `white-space:nowrap`, AC-5.6). "Your copies" adds no rule: its Location cell takes the existing `c-table__place` class on a placed lot and its `c-table__place-name` span on every lot, spec 048's rules, so a 60-character zone label wraps there too (spec 073 decision 10).
- **Format legality**: `Legal` in `success` with a check; `Not legal` in `ink-muted` with a cross, never red, because not being legal in a format is information, not an error.
- The image column is sticky on desktop so the card stays in view while you scroll its data.

**Households (spec 113).** When households show, the page carries the collection bar (`CollectionSwitch`, #384), and each lot's row menu gains "Move to household collection…" (or "Move to my collection…") after "Move copies" (`MoveBetweenCollections`, #385). In the household collection the headings and sentences that say "your" or "you own" name it instead: "Household copies", "the household wishlist", "The household collection doesn't have this card yet." The labels Owned, In decks and Free to use stay (README, Households).

**Magic-specific rules**

- Mana cost uses the `ManaCost` pips (Wyrm's Hoard's own coloured circles with letters), never Wizards' mana symbols.
- Rarity is a word (Common, Uncommon, Rare, Mythic), never a set symbol or a rarity colour.
- Set codes and collector numbers are always `SET · number` in mono.
- The category chip reads "Magic: The Gathering", not just "Trading cards", on a card's own page.
- The image in this mock is a flat placeholder; prices and printings are illustrative.

**In the household collection** (spec 127). "Household copies" heads the lots, with "The household collection doesn't have this card yet." when there is none; a card in no deck shows "This card isn't in any of the household collection's decks."; the wishlist line is "On the household wishlist: want 2", its link "the household wishlist" (AC-1.2).
