# GotIt

The pages that turn a wish into copies: the chooser that finds a printing when the wish names none, the form that records the copies, its refusal over the wish's quantity, and the Wishlist's line with Undo that says what was added. Opened from a wish row's menu ("Got it", `WishRow`). The samples are Magic: The Gathering cards (spec 105 decision 15); the rules name no collectible.

All the pages are detail pages: `c-appbar--detail` with a back arrow to the Wishlist, the six-link header with no section current, the five-tab tab bar with no tab current, and `main` of `c-main c-page c-wishes` (`AddToWishlist` lists what `c-wishes` gives). "Cancel" and the back arrow on every page return to the Wishlist page the collector came from, its filter, sort and page kept (`return_to`, followed only on this instance). The Wishlist's menu keeps "Got it" in the row until the wish is gone.

| Page or action | Address |
|---|---|
| The chooser (a wish for any printing) | `GET /wishlist/:wish_id/acquisition/new?set=&page=&return_to=` |
| The form | the same path for a printing wish; `?printing=<external_key>` for a chosen printing (a printing wish ignores it) |
| Got it | `POST /wishlist/:wish_id/acquisition?printing=&return_to=` |
| Undo | `POST /wishlist/acquisitions/:id/undo` with `return_to` |

The rules of what each does are in [collection and lots](../../architecture/collection-and-lots.md) (spec 117).

## The chooser, for a wish for any printing

A wish that names a printing opens the form at once. A wish for any printing opens this page first: `AddProxy`'s printing chooser with the heading "Which printing did you get?", the name field dropped (the card is known), and the wish in a muted line under the heading.

```html
<div class="c-pagehead"><div>
  <h1 class="c-pagehead__title">Which printing did you get?</h1>
  <p class="c-pagehead__stats">Wanted: Any printing · Foil, want 2.</p>
</div></div>
<div class="c-collection">
  <form class="c-filterbar" role="search" action="/wishlist/1/acquisition/new" method="get">
    <input type="hidden" name="return_to" value="/wishlist">
    <div class="c-filterbar__filters"><label class="c-select"><span class="c-sr">Set</span><select name="set"><option value="">All sets</option><option value="2x2">Double Masters 2022 (2X2)</option>…</select></label>
      <input type="submit" value="Filter" class="c-btn c-btn--secondary c-btn--sm"></div>
  </form>
  <section class="c-group" aria-labelledby="gi_chooser_title">
    <div class="c-section__head"><h2 class="c-section__title" id="gi_chooser_title">Lightning Bolt</h2><span class="c-section__count">14 in Foil</span></div>
    <ul class="c-list">
      <li><span class="is-data">2X2 · 117</span>
        <span class="c-list__end"><a class="c-btn c-btn--secondary c-btn--sm" href="…">Choose<span class="c-sr"> Lightning Bolt 2X2 · 117</span></a></span></li>
    </ul>
  </section>
  <nav class="c-pager" aria-label="Pagination"><span class="c-pager__position">Page 1 of 2</span><a rel="next" class="c-btn c-btn--secondary c-btn--sm" href="#">Next</a></nav>
  <div class="c-form__actions"><a class="c-btn c-btn--secondary" href="/wishlist">Cancel</a></div>
</div>
```

- **The rows** are the card's searchable printings, only those that come in the wish's finish when it names one (the preview's wish is for Foil, so every row comes in Foil), with retired printings and tokens left out, newest first. A row reads `SET · number` in mono, as `AddProxy`'s does, with ` · LANG` for a printing that isn't English, so two languages of one number can be told apart; "Choose" opens the form with that printing settled, and its accessible name carries the card and that line. A wish for any finish lists every searchable printing.
- **The Set select and the `Pager`** are kept (`FilterSelect`, `Pager`); the select lists the sets of those printings as "Name (CODE)" and narrows the list to one, a set that isn't among them reading as "All sets", and on a coarse pointer it is at least 44px high (spec 072). The `Pager` pages the printings, 12 to a page ("Page 1 of 2"); it renders nothing for one page. The set, the page and the Wishlist's address go on to the form. The preview draws five rows of a page that holds more.
- The count beside the card's name is the number of printings the set filter keeps, over all pages: "14 in Foil" for a wish that names a finish, else "1 printing" or "14 printings". It is short because `c-section__count` does not wrap.
- **A long card name wraps.** The export keeps `c-section__title` on one line; under `c-wishes` it wraps and breaks inside a word, and the count keeps its width, so nothing scrolls sideways on a phone and the count is never cut.
- **No name field.** The card is the wish's. There is no "Search" button: the select's button is "Filter", the word the collection's bar uses.
- **Nothing to choose.** A wish with no printing to list shows one muted sentence (`c-empty`) and "Cancel", with no Set select, list or pager: "No printing of this card can be added.", or for a wish that names a finish "No printing of this card can be added in Foil. Edit the wish to change its finish."

## The form

Quantity, Finish, Condition, Price paid per copy and Location follow `lots/_form`'s order and words (`AddProxy`, "Add a new copy"), and the form is that partial. The printing, settled by the wish or by the chooser, is a read-only value above them.

```html
<div class="c-pagehead"><div>
  <h1 class="c-pagehead__title">Got it: Sol Ring</h1>
  <p class="c-pagehead__stats">Wanted: C21 · 263 · Foil, want 2.</p>
</div></div>
<form class="c-form" action="/wishlist/1/acquisition?printing=…&amp;return_to=%2Fwishlist" method="post">
  <div class="c-field"><p class="c-field__label">Printing</p><p class="c-field__value"><span class="is-data">C21 · 263</span></p></div>
  <div class="c-field">
    <label class="c-field__label" for="gi_quantity">Quantity</label>
    <label class="c-input"><input type="number" id="gi_quantity" name="lot[quantity]" min="1" max="2" step="1" value="2" inputmode="numeric" required></label>
  </div>
  <div class="c-field"><p class="c-field__label">Finish</p><p class="c-field__value">Foil</p></div>
  <div class="c-field">
    <label class="c-field__label" for="gi_condition">Condition</label>
    <select id="gi_condition" name="lot[condition]"><option value="">Not specified</option><option value="near_mint">Near mint (NM)</option>…</select>
  </div>
  <div class="c-field">
    <label class="c-field__label" for="gi_price">Price paid per copy (USD)</label>
    <label class="c-input"><span aria-hidden="true">$</span><input type="text" id="gi_price" name="lot[price_paid]" inputmode="decimal" placeholder="1.25"></label>
    <p class="c-field__hint">Optional.</p>
  </div>
  <div class="c-field">
    <label class="c-field__label" for="gi_location">Location</label>
    <select id="gi_location" name="lot[location_id]">
      <option value="">No location</option>
      <optgroup label="Places"><option value="1">Blue binder</option><option value="2">Red box</option></optgroup>
      <optgroup label="Decks"><option value="3">Izzet Tempo › Main</option>…</optgroup>
    </select>
  </div>
  <input type="hidden" name="shown[quantity]" value="2">
  <input type="hidden" name="shown[printing]" value="…">
  <input type="hidden" name="shown[finish]" value="foil">
  <div class="c-form__actions"><input type="submit" value="Got it" class="c-btn c-btn--primary"><a class="c-btn c-btn--secondary" href="/wishlist">Cancel</a></div>
</form>
```

- **The wish** is the muted line under the heading, "Wanted: C21 · 263 · Foil, want 2.", written as the row writes it (`SET · number`, the finish or "Any finish", "want N"); the heading names the card.
- **Quantity** is a `c-input` number field, `min` 1 and `max` the wish's quantity, and **its first value is the wish's quantity**, where `AddProxy`'s Add a new copy starts at 1. Add a new copy starts at 1 because one click would otherwise replace every proxy, the destructive end of its range (spec 070 decision 5). Got it is not destructive: it adds copies and takes nothing away, the wish shrinks by what was added, and Undo is on the next page, so the likeliest answer, "I got all of them", is the default (spec 105 decision 15). The `max` stops the field asking for more than the wish wants.
- **Printing and Finish read-only.** Each is a `p.c-field__label` (a `p`, not a `label`, because it labels no control) over a `p.c-field__value`: no select and no input. Printing is always one; Finish is one for a wish that names a finish the printing lists, and the copies get that finish whatever a request sends. `c-field__value` has no margin and breaks inside a word, and the label above it takes no margin, from `c-wishes` (`AddProxy` has the same rule under `c-decks`). The Printing value is `SET · number` in mono (`span.is-data`, which `c-wishes` gives its face inside a value), with ` · LANG` when not English and " · " and the "Retired" `c-tag` for a retired printing, which can still be got.
- **What the wish showed.** The form sends back the wish it was drawn from in three hidden fields, `shown[quantity]`, `shown[printing]` (the printing's external key, blank for any printing) and `shown[finish]` (blank for any finish), so a wish that has changed since is not acted on (spec 117 decision 6). The printing travels in the address, never in a field.
- **Finish when the wish names none** is `AddProxy`'s Finish: a native `select` of the printing's finishes in the collectible's order, "Choose…" first, nothing chosen and `required` when there are several; the only finish chosen, with no blank option, when there is one; no Finish field when the printing lists none. The refusal "Choose a finish." goes under it (`AddProxy`). The preview draws a wish for a printing and any finish. A wish whose named finish the printing no longer lists (a catalog refresh can take it away) gets this Finish too, since a lot can't record that finish.
- **Condition** has "Not specified" first, then the collectible's conditions. **Price paid per copy** is optional with the currency prefix and the hint "Optional." **Location** is the grouped picker (`Form`, spec 057): "No location", an `optgroup` "Places" and an `optgroup` "Decks" whose options are written "Deck › Zone"; a group with nothing in it is left out, and with no place or deck at all the field is the hint "Add a location" as Add a copy has it. Selects take the 44px floor on a coarse pointer.
- **The actions** are "Got it" (the only primary) and "Cancel" (secondary, to the Wishlist). The page works without scripting.

### The refusal

A quantity over the wish's quantity, under 1, blank, not a whole number or not sent at all is refused with one sentence under Quantity, as `AddProxy` words its own: "Enter a number from 1 to N." with N the wish's quantity: "Enter a number from 1 to 2." The page answers `422`, keeps what was typed and writes nothing. It is a `c-field__error` tied to the field by `aria-describedby`, with `c-field--invalid` on the field (`Form`). The other refusals are drawn the same way, under their fields: "Choose a finish.", Add a copy's sentences for the price and the finish, and "One lot can hold at most 9,999 copies." under Quantity.

**A wish that changed** since the form was drawn (lowered, or edited to another printing or finish, or a form sent twice) writes nothing either. When the printing in the address can still be listed for the wish as it now is, the form is drawn again with a `422` and only "This wish changed. Check it and try again." under Quantity: Quantity and its `max` take the wish's quantity now, and condition, price, location and a finish still offered keep what was typed. Otherwise the answer goes to the chooser, with that sentence as an alert.

## What the Wishlist says afterwards

A `StatusAction` in the live region of the Wishlist: one sentence and an "Undo" button (a `POST`, never a link), as `StatusAction` asks. The sentence is the lot controller's ("Added … to …") with what is left of the wish. It names the printing whose copies were added as that printing is shown to the collector (localized for a non-English printing) with `SET · number` and no language, and counts of 1,000 or more are delimited:

- "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1." when copies were added to a place and the wish still has copies to get;
- "Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done." when the wish reached zero and no location was chosen (with no location chosen the sentence says "to your collection" where a place would be named).

**After Undo** the same page says, with no button, "Undid 2 × Sol Ring (C21 · 263), and you now want 3.", or as an alert (`StatusMessage`): "Those copies have changed in your collection, so this can't be undone." (the lot is gone or holds fewer), "This can no longer be undone." (used, or superseded by a later Got it or an import), or "A wish can hold at most 9,999. You already want N.". Undo is offered once, in the message right after Got it, and only for the session's latest one.

The location is written as the collector's own name: a 60-character name with no space breaks inside the word and stays inside the message (and inside the Location select), by `c-wishes`' rule on the status line, which is a sibling before `main` and so is reached with `body:has(.c-wishes)`. Since spec 113 the status line's wrap is global (`StatusMessage`), so that scoped rule is redundant; it stays. The message and the button wrap onto two lines on a phone, the button at the end.

## The preview

`previews/GotIt.html` and `GotItPhone.html` (the same markup; open the phone file in a 390px frame) hold, as captioned parts: the chooser; the form for a wish that names a printing and a finish (both read-only); the form for a wish that names only a printing (a Finish select); the refusal over the quantity; and the three status lines (the two wordings and one with a 60-character location). The row's menu is `WishRow`, the page it returns to `WishlistPage`. They are the design as drawn before the pages were built: their form and Undo addresses are placeholders and they leave out the three `shown` fields.

Sources: spec 105 decision 15 and AC-3.3; spec 117 ([#492](https://github.com/plainprogrammer/wyrmshoard/issues/492)), the pages as built: decisions 1 to 8 and AC-5.1; spec 094 decisions 9 and 10; spec 068 and spec 070 (`AddProxy`, Add a new copy); spec 057 (the location picker).

**In the household collection** (spec 127). The result reads "Added 2 × Sol Ring (C21 · 263) to Blue binder in the household collection, and the household still wants 1." or "Added 1 × Sol Ring (C21 · 263) to the household collection, and the wish is done."; after Undo, "Undid 2 × Sol Ring (C21 · 263) in the household collection, and the household now wants 3."; the refusals are "Those copies have changed in the household collection, so this can't be undone." and "A wish can hold at most 9,999. The household already wants N." (decisions 2 and 3, AC-2.1, AC-2.2).
