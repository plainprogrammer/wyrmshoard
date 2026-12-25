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

**Mark returned** is `Move copies`' form on a page of its own, `main.c-page.c-household` (a borrower's long name wraps): the heading "Mark copies of <name> (SET · number) returned", the lot's line with "Borrowed by <name>" and its quantity, a "Copies" number field prefilled with all, the primary "Mark returned" and a secondary "Cancel" back to the card. A count out of range reads "Choose from 1 to N copies." under the field.

**Words.** Never "you" for the borrower on a household page, and never the borrower's deck or zone.
