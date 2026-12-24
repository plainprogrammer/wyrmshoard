# GotIt

The pages that turn a wish into copies: the chooser that finds a printing when the wish names none, the form that records the copies, its refusal over the wish's quantity, and the Wishlist's line with Undo that says what was added. Opened from a wish row's menu ("Got it", `WishRow`). The samples are Magic: The Gathering cards (spec 105 decision 15); the rules name no collectible.

All the pages are detail pages: `c-appbar--detail` with a back arrow to the Wishlist, the six-link header with no section current, the five-tab tab bar with no tab current, and `main` of `c-main c-page c-wishes` (`AddToWishlist` lists what `c-wishes` gives). "Cancel" on every page returns to the Wishlist. The Wishlist's menu keeps "Got it" in the row until the wish is gone.

## The chooser, for a wish for any printing

A wish that names a printing opens the form at once. A wish for any printing opens this page first: `AddProxy`'s printing chooser with the heading "Which printing did you get?", the name field dropped (the card is known), and the wish in a muted line under the heading.

```html
<div class="c-pagehead"><div>
  <h1 class="c-pagehead__title">Which printing did you get?</h1>
  <p class="c-pagehead__stats">Wanted: Any printing · Foil, want 2.</p>
</div></div>
<div class="c-collection">
  <form class="c-filterbar" role="search" method="get">
    <div class="c-filterbar__filters"><label class="c-select"><span class="c-sr">Set</span><select name="set"><option value="">All sets</option>…</select></label>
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

- **The rows** are the card's searchable printings, only those that come in the wish's finish when it names one (the preview's wish is for Foil, so every row comes in Foil), with retired printings left out. A row reads `SET · number` in mono, as `AddProxy`'s does; "Choose" opens the form with that printing settled. A wish for any finish lists every searchable printing.
- **The Set select and the `Pager`** are kept (`FilterSelect`, `Pager`); the select narrows the list to one set and, on a coarse pointer, is at least 44px high (spec 072). The `Pager` pages the printings ("Page 1 of 2"); it renders nothing for one page. The preview draws five rows of a page that holds more.
- The count beside the card's name is the number of printings in the wish's finish ("14 in Foil"), short because `c-section__count` does not wrap.
- **No name field.** The card is the wish's. There is no "Search" button: the select's button is "Filter", the word the collection's bar uses.

## The form

Quantity, Finish, Condition, Price paid per copy and Location follow `lots/_form`'s order and words (`AddProxy`, "Add a new copy"). The printing, settled by the wish or by the chooser, is a read-only value above them.

```html
<div class="c-pagehead"><div>
  <h1 class="c-pagehead__title">Got it: Sol Ring</h1>
  <p class="c-pagehead__stats">Wanted: C21 · 263 · Foil, want 2.</p>
</div></div>
<form class="c-form" action="/wishlist/…/acquisition" method="post"><!-- the route is #492's: spec 105 names none -->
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
  <div class="c-form__actions"><input type="submit" value="Got it" class="c-btn c-btn--primary"><a class="c-btn c-btn--secondary" href="/wishlist">Cancel</a></div>
</form>
```

- **The wish** is the muted line under the heading, "Wanted: C21 · 263 · Foil, want 2.", written as the row writes it (`SET · number`, the finish or "Any finish", "want N"); the heading names the card.
- **Quantity** is a `c-input` number field, `min` 1 and `max` the wish's quantity, and **its first value is the wish's quantity**, where `AddProxy`'s Add a new copy starts at 1. Add a new copy starts at 1 because one click would otherwise replace every proxy, the destructive end of its range (spec 070 decision 5). Got it is not destructive: it adds copies and takes nothing away, the wish shrinks by what was added, and Undo is on the next page, so the likeliest answer, "I got all of them", is the default (spec 105 decision 15). The `max` stops the field asking for more than the wish wants.
- **Printing and Finish read-only.** For a wish that names them each is a `p.c-field__label` (a `p`, not a `label`, because it labels no control) over a `p.c-field__value`: no select, no input, no hidden field. `c-field__value` has no margin and breaks inside a word, and the label above it takes no margin, from `c-wishes` (`AddProxy` has the same rule under `c-decks`).
- **Finish when the wish names none** is `AddProxy`'s Finish: a native `select` of the printing's finishes in the collectible's order, "Choose…" first, nothing chosen and `required` when there are several; the only finish chosen, with no blank option, when there is one; no Finish field when the printing lists none. The refusal "Choose a finish." goes under it (`AddProxy`). The preview draws a wish for a printing and any finish.
- **Condition** has "Not specified" first, then the collectible's conditions. **Price paid per copy** is optional with the currency prefix and the hint "Optional." **Location** is the grouped picker (`Form`, spec 057): "No location", an `optgroup` "Places" and an `optgroup` "Decks" whose options are written "Deck › Zone"; a group with nothing in it is left out. Selects take the 44px floor on a coarse pointer.
- **The actions** are "Got it" (the only primary) and "Cancel" (secondary, to the Wishlist). The page works without scripting.

### The refusal

A quantity over the wish's quantity (or under 1) is refused with one sentence under Quantity, as `AddProxy` words its own: "Enter a number from 1 to N." with N the wish's quantity: "Enter a number from 1 to 2." The page answers `422`, keeps what was typed and writes nothing. It is a `c-field__error` tied to the field by `aria-describedby`, with `c-field--invalid` on the field (`Form`).

## What the Wishlist says afterwards

A `StatusAction` in the live region of the Wishlist: one sentence and an "Undo" button (a `POST`, never a link), as `StatusAction` asks. The sentence is the lot controller's ("Added … to …") with what is left of the wish:

- "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1." when copies were added to a place and the wish still has copies to get;
- "Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done." when the wish reached zero and no location was chosen (with no location chosen the sentence says "to your collection" where a place would be named).

The location is written as the collector's own name: a 60-character name with no space breaks inside the word and stays inside the message (and inside the Location select), by `c-wishes`' rule on the status line, which is a sibling before `main` and so is reached with `body:has(.c-wishes)`. Since spec 113 the status line's wrap is global (`StatusMessage`), so that scoped rule is redundant; it stays. The message and the button wrap onto two lines on a phone, the button at the end.

## The preview

`previews/GotIt.html` and `GotItPhone.html` (the same markup; open the phone file in a 390px frame) hold, as captioned parts: the chooser; the form for a wish that names a printing and a finish (both read-only); the form for a wish that names only a printing (a Finish select); the refusal over the quantity; and the three status lines (the two wordings and one with a 60-character location). The row's menu is `WishRow`, the page it returns to `WishlistPage`.

Sources: spec 105 decision 15 and AC-3.3; spec 094 decisions 9 and 10; spec 068 and spec 070 (`AddProxy`, Add a new copy); spec 057 (the location picker).
