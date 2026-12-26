# CollectionTable

The alternate collection view, and the only place bulk actions happen: one dense row per item, for scanning, sorting and editing many items at once.

**Markup** — a `<table class="c-table c-table--collection">` (`c-table` is the plain table; the modifier is the collection's, see the padding rule below); the consumer provides the columns. Mark numeric cells `is-num` (right-aligned mono), codes `is-data` (mono), secondary text `is-muted`, and a selected row with `aria-selected="true"`. Mark columns that can drop on phones `is-opt` and repeat their key facts in a `c-table__sub` line under the name. Wrap the collection in `.c-collection`.

```html
<table class="c-table c-table--collection">
  <thead><tr><th>…</th><th>Name</th><th>Set</th><th class="is-num">Qty</th>…</tr></thead>
  <tbody><tr><td><input type="checkbox" …></td><td><div class="c-table__item"><img class="c-table__thumb" …>Lightning Bolt</div></td><td class="is-data">2X2 · 117</td><td class="is-num">4</td>…</tr></tbody>
</table>
```

- Available through the view switch; the user's choice is remembered. Grid stays the default.

**Bulk mode.** All multi-item operations (move, set condition, update prices, remove, lend) live here and nowhere else.

- Choosing a bulk action anywhere — including from the grid — opens the table with the same search, filters and sort, with checkboxes shown and the `c-bulkbar` pinned above it.
- The bar shows the selection count against the filtered total ("2 of 4,812 selected"), the actions as `c-btn--sm` secondary buttons, `Remove` as `c-btn--danger`, and `Done` as the one primary.
- "Select all" in the header selects every item matching the filters, not only the visible page, and the count says so.
- `Done` (or Esc) leaves bulk mode and returns to the user's saved view (usually the grid), keeping search and filters. Bulk mode never changes the saved preference.
- Narrow (below 640px): `is-opt` columns hide and `c-table__sub` shows set and location under the name; the bar keeps the count, a "…" menu (`c-bulkbar__more`) holding the actions, and `Done`. Wrap the wide-screen action buttons in `c-bulkbar__extra` so they hide.
- Actions submit forms and answer with Turbo Streams that replace the changed rows and the count.
- Destructive bulk actions confirm with the count ("Remove 12 items?") and offer undo afterwards.

```html
<div class="c-bulkbar" role="region" aria-label="Bulk actions">
  <div class="c-bulkbar__count"><span>2</span> of 4,812 selected</div>
  <div class="c-bulkbar__extra">
    <button class="c-btn c-btn--secondary c-btn--sm">Move to…</button>
    <button class="c-btn c-btn--danger c-btn--sm">Remove</button>
  </div>
  <details class="c-menu c-bulkbar__more">…the same actions as c-menu__item…</details>
  <a class="c-btn c-btn--primary c-btn--sm" href="?view=grid">Done</a>
</div>
```
- Location in the app (spec 033, spec 048): a plain `is-opt` "Location" column (`c-table__place`) after Qty and before Paid, with the lot's location name in a `c-table__place-name` span, or "No location" (`is-muted`); on phones the column is hidden and the place ends the `c-table__sub` line under the name (nothing is added for an unplaced lot). A row's place wraps, where a tile's is cut with an ellipsis: the line under the name wraps below 640px so a 60-character name fits 360px, and the named cell wraps (`white-space: normal`, overriding the table's `nowrap`) with the name capped at 20rem by the span (the cap is on the span because Firefox ignores `max-width` on a table cell), so a long name makes a taller row and never a sideways scroll; the line and the `c-table__place-name` span both break a name with no space inside it (`overflow-wrap: anywhere`). The column and the place on the line are left out while the account has no location; the line's wrap rule applies to every narrow collection table. The column isn't sortable.
- Borrowed copies (spec 142): in the household collection a lent lot's place reads "Borrowed by <name>", in the cell and in the line under the name, and the column shows while any copy is lent, with no place and no deck too (`BorrowedCopies`). A lent row's menu holds only "Mark returned…", and in bulk mode it has no checkbox (`BulkForm`).
- Market price (spec 101): a "Market" column (`is-num is-opt`) after Paid, one copy's price for the row's finish and a note under the table; on phones the price joins the line under the name before the place, the column being hidden. It is shown only while a price source is registered for the lots on the page, and the grid has none. The column (`c-table__market`) and the note are hidden for a container of 640 to 899px (AC-2.8 of spec 101): the name column's sizing leaves that band no room, and the widest realistic row needs a table 859.5px wide, so a 640 to 899px table shows no market price (the price is in the phone line below 640px; the card page always shows it). See `MarketPrice`.
- Side padding from 700 to 819px of container (issue #536): the collection's table carries `c-table--collection`, and in that band its cells take `space-1` side padding (8px between two columns) for `space-3`, so a 20-character name with a paid price no longer makes the page scroll sideways, with a place or without one. Nothing is hidden, cut or wrapped to do it, the rows stay as high (the padding above and below is unchanged), and every other width and every other `c-table` is as before. The band ends at 819px, not 799px, because at `space-3` the widest rows measured need a table of 811px (the etched badge, "No location", 12.00 paid in CHF) and 809px (the etched badge, 1,200.00 paid in GBP and a quantity of 9,999); at `space-1` they need 667px and 665px. Limits: below 700px of container nothing changed, and those two rows still scroll sideways for containers of 640 to about 694px; a much longer name can still overflow.
- Default columns: select, name (with a 24px thumbnail), set · number, condition, quantity, location, price. Comics swap set for series · issue and condition for grade.
- The header sticks; columns sort on click with `aria-sort`.
- Prices and quantities are always right-aligned mono so digits line up.
