# BorrowedCopies

What a page shows of household copies that are lent to a member (spec 142). A borrowed copy stays the household's: it is counted as owned there, is not free to use until it is returned, and says who has it. No household page names the borrower's deck or zone (ADR 0039).

**Where a place is written** it reads "Borrowed by <name>": the collection table's Location cell and its phone line (`CollectionTable`), the grid tile's place line (`ItemTile`), and the card page's copies (`ItemPage`). It is plain text in the place's own element, with no tag, badge or icon, and it sorts as that text among places. A borrower's several loans read alike; on a tile they count as one place.

```html
<td class="is-opt c-table__place"><span class="c-table__place-name">Borrowed by Sam</span></td>
<span class="c-tile__place"><span class="c-tile__place-name">Borrowed by Sam</span> <span class="c-tile__place-more">+1 more</span></span>
```

**The card page's count.** While any copy of the card is lent, the stats strip has a fourth stat after Free to use, so Owned is In decks plus Free to use plus Borrowed. At 0 the stat is absent and the strip is the three-column one.

```html
<dl class="c-stats c-stats--four">
  …Owned, In decks, Free to use…
  <div class="c-stat"><dt>Borrowed</dt><dd>2</dd><small>by members</small></div>
</dl>
```

`c-stats--four` is the four-up strip, two by two below 800px of the page container: beside the card's image four columns are too narrow for "Free to use" on a page under that.

**The filter.** While a copy is lent, the household collection's location filter offers "Borrowed" after "No location" (`FilterSelect`), even with no place and no deck. A search under it that matches nothing reads `No borrowed cards in the household collection match "<q>".`

**A lent lot is closed.** Its row menu, on the card page and in the table, holds only "Mark returned…": no Edit copy, Move copies, Move to my collection or Remove. In bulk mode it has no checkbox and the bar says how many copies can't be selected (`BulkForm`).

**Mark returned** is `Move copies`' form on a page of its own, `main.c-page.c-household` (a borrower's long name wraps): the heading "Mark copies of <name> (SET · number) returned", the lot's line with "Borrowed by <name>" and its quantity, a "Copies" number field prefilled with all, the primary "Mark returned" and a secondary "Cancel" back to the card. A count out of range reads "Choose from 1 to N copies." under the field. The form sends a hidden `shown_quantity`; a send after the lot's quantity changed, as of one form sent twice, reads "This lot changed. Check the quantity and try again." under the field (spec 154).

**Use a household copy** is how a borrower swaps a proxy of their deck for the household's card: the proxy row's menu item (`DeckPage`), there while households show and the household has a free copy of the card, to a page under `main.c-page.c-decks` in Use my copy's shape (`UseMyCopy`). The heading is "Use a household copy of <name>", the line under it "Replaces 2 proxies in <deck> › <zone> · SET · number, Foil", the pick list holds the household's free lots under "This printing" and "Other printings" with prices in the household's currency, and the actions are "Use these copies" (primary) and "Cancel". With nothing free it reads "The household collection has no free copy of <name> to use." and a link back to the deck. The result line is "Borrowed 1 × <name> (SET · number) for <deck> › <zone>.". The page is the borrower's own collection's; in the household collection it is a 404.

**Return to the household** is the borrower's way back from their deck: the row menu's "Return to the household…" (`DeckPage`), to a page under `main.c-page.c-decks`. The heading is "Return <name> to the household", the line under it "From <deck> › <zone> · SET · number", and a `c-pick` fieldset "Which copies" holds each borrowed lot of that printing in that zone: "SET · number finish, condition, paid <price in the household's currency>, from <place>, ×N borrowed" ("from no location" where there is none or the place was removed) with a number field prefilled with all of it. The actions are "Return to the household" (primary) and "Cancel". A number over the lot's reads "Choose from 1 to N copies." under its field, all zeros the same for the lots together under the fieldset, and the 9,999 cap "One lot can hold at most 9,999 copies.". Each lot has a hidden `shown[<lot id>]`, as in `UseMyCopy`; a send with a number above 0 for a lot that no longer holds that quantity reads "Those copies changed. Check the numbers and try again." under the fieldset (spec 154). The result line is "Returned 1 × <name> (SET · number) to the household collection.". The page is the borrower's own collection's; in the household collection, or with nothing borrowed there, it is a 404.

**The borrower's deck** (spec 142 decision 6) counts them beside Owned and Proxy and never as owned: the `c-borrowed` tag (`ProxyTag`), the zone tables' and the Decks list's Borrowed column (`DeckPage`, `DecksIndex`), the shape panel's parts (`DeckShape`), Check deck's lines (`DeckCheck`) and the card page's In decks column (`ItemPage`). Each is there only while there is a borrowed copy to show. No other member's page shows them in a deck, and the borrower's own collection, its bulk mode and its export hold none.

**Words.** Never "you" for the borrower on a household page, and never the borrower's deck or zone.
