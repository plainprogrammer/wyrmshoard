# AddToWishlist

The page that adds a card to the wishlist from the "Add to wishlist" of the card page or of the printings page, and, in the same markup, the page that edits a wish and the confirmation that removes one. A `Form` page in `ChoicePage`'s shape, like `AddToDeck`. The samples are Magic: The Gathering cards (spec 105 decisions 8 and 16); the rules name no collectible.

All three are detail pages: `c-appbar--detail` with a back arrow, the six-link header (`AppHeader`) with no section current (the card page's own forms mark none), the five-tab tab bar with no tab current, and `main` of `c-main c-page c-wishes`. `c-wishes` is the class every wish page shares (`additions.css`, "Wish row (spec 105)"): the page title and the Remove heading break inside a word, `p.c-field__label` and `.c-field__value` take no margin and break inside a word, the Printing radios take the 44px floor on a coarse pointer, a page head's actions stay below 640px (the printings page's menu, below), and the status line, a sibling before `main`, wraps a long word (`WishlistPage`).

## The add form

From the card page it is `GET /catalog/entries/:external_key/wishes/new`; the back arrow and "Cancel" go to the card. The heading names the card, with the fields in spec 094 decision 10's order: Printing, Finish, Quantity, Price you'd pay, Note.

```html
<header class="c-appbar c-appbar--detail">…back link to the card, brand, six links (none current), avatar…</header>
<main class="c-main c-page c-wishes">
  <div class="c-pagehead"><div><h1 class="c-pagehead__title">Add Lightning Bolt to your wishlist</h1></div></div>
  <form class="c-form" action="/catalog/entries/…/wishes" method="post">
    <fieldset class="c-choices c-pick">
      <legend class="c-field__label">Printing</legend>
      <label class="c-check"><input type="radio" name="wish[printing]" value="any" checked>Any printing</label>
      <label class="c-check"><input type="radio" name="wish[printing]" value="this">This printing, <span class="is-data">M10 · 146</span></label>
    </fieldset>
    <div class="c-field">
      <label class="c-field__label" for="wish_finish">Finish</label>
      <select id="wish_finish" name="wish[finish]"><option value="">Any finish</option><option value="nonfoil">Nonfoil</option><option value="foil">Foil</option></select>
    </div>
    <div class="c-field">
      <label class="c-field__label" for="wish_quantity">Quantity</label>
      <label class="c-input"><input type="number" id="wish_quantity" name="wish[quantity]" min="1" max="9999" step="1" value="1" inputmode="numeric" required></label>
    </div>
    <div class="c-field">
      <label class="c-field__label" for="wish_price">Price you'd pay (USD)</label>
      <label class="c-input"><span aria-hidden="true">$</span><input type="text" id="wish_price" name="wish[price]" inputmode="decimal" placeholder="1.25" aria-describedby="wish_price-hint"></label>
      <p class="c-field__hint" id="wish_price-hint">The most you would pay for one copy. Optional.</p>
    </div>
    <div class="c-field">
      <label class="c-field__label" for="wish_note">Note</label>
      <label class="c-input"><input type="text" id="wish_note" name="wish[note]" maxlength="200" aria-describedby="wish_note-hint"></label>
      <p class="c-field__hint" id="wish_note-hint">Optional. Up to 200 characters.</p>
    </div>
    <div class="c-form__actions">
      <input type="submit" value="Add to wishlist" class="c-btn c-btn--primary">
      <a class="c-btn c-btn--secondary" href="/catalog/entries/…">Cancel</a>
    </div>
  </form>
</main>
```

- **Printing** is a `c-choices c-pick` fieldset of two `c-check` radios with a visible legend: "Any printing" (chosen) and "This printing, `M10 · 146`" (the printing the card page shows, `SET · number` in mono). Spec 094 decision 1: any printing and any finish are the defaults. The fieldset has `min-width: 0` and its rows wrap and break inside a word (`c-pick`, `AddToDeck`); each row shows the 2px `focus` ring while its control has keyboard focus; on a coarse pointer a row is at least the 44px touch floor (`.c-wishes .c-pick .c-check`).
- **Finish** is one native `select`: "Any finish" first (chosen, submits an empty value), then every finish the card's printings come in, in the collectible's order. Nothing needs scripting: choosing "This printing" and a finish the printing doesn't come in is refused by the server with the sentence below (spec 105 decision 8). The select takes the app-wide 44px floor on a coarse pointer (`Form`, spec 072).
- **Quantity** is a `c-input` number field, `min` 1, `max` 9,999, 1 at first, `required`.
- **Price you'd pay** is optional, with `lots/_form`'s currency prefix and the account's currency code in the label (`Price you'd pay (USD)` for a US-dollar account): `<label class="c-input"><span aria-hidden="true">$</span><input …></label>`, `inputmode="decimal"`, and the hint "The most you would pay for one copy. Optional." under it.
- **Note** is optional, a text input with `maxlength="200"` and the hint "Optional. Up to 200 characters."
- **The actions** are "Add to wishlist" (the only primary) and "Cancel" (secondary, back to the page it was opened from). The page works without scripting.
- **After adding** the form returns to the card page with a `StatusMessage` in the live region (`303`): "Added Lightning Bolt to your wishlist." for a new wish, and "You now want 3." when the form merged into a wish already on the list (spec 094 AC-1.2); the card page then says "On your wishlist: want 3" (`ItemPage`). The preview draws both lines.

### From the printings page

The printings page adds the card in any printing (spec 110 decision 3). Its page head gains a "More actions" menu for a signed-in collector, when the card has a printing that can be wished; the tiles are unchanged:

```html
<main class="c-main c-wishes">
  …crumbs…
  <div class="c-pagehead">
    <div>…title, "N printings", "Show all sets"…</div>
    <div class="c-pagehead__actions">
      <details class="c-menu" data-controller="menu">
        <summary class="c-btn c-btn--secondary c-btn--icon" aria-label="More actions">…</summary>
        <div class="c-menu__list"><a class="c-menu__item" href="/catalog/identities/…/wishes/new?return_to=…">…bookmark…Add to wishlist</a></div>
      </details>
    </div>
  </div>
  …the tiles and the pager…
</main>
```

The export hides a page head's actions below 640px, so `main` takes `c-wishes`, whose rule in `additions.css` keeps them at every width (`@media (max-width: 639px) { .c-wishes .c-pagehead__actions { display:flex; } }`; spec 110 FR-4).

The form it opens has no printing choice. "Any printing" is read-only, with a hint under it:

```html
<div class="c-field">
  <p class="c-field__label">Printing</p>
  <p class="c-field__value">Any printing</p>
  <p class="c-field__hint">To ask for one printing, open it and choose Add to wishlist there.</p>
</div>
```

Finish, Quantity, Price you'd pay and Note are the card page form's. The back arrow and "Cancel" go to the printings page it was opened from, its set filter and page kept, and so does adding, with the same `StatusMessage` (spec 110 AC-2.6).

### The refusals

The page answers `422` and keeps what was typed. Each refusal is a `c-field__error` paragraph under its own field, tied to the control by `aria-describedby` and an `id`, with `c-field--invalid` on the field (`Form`):

| Field | Refusal |
|---|---|
| Finish | That printing doesn't come in Foil. (a printing is named) |
| Finish | No printing of this card comes in Foil. (any printing) |
| Finish | Choose one of the listed finishes. (a finish key the collectible doesn't know) |
| Quantity | Enter a number from 1 to 9,999. |
| Quantity | A wish can hold at most 9,999. You already want 9,000. (a merge over 9,999) |
| Price you'd pay | Price must be a non-negative amount with at most two decimal places. |
| Price you'd pay | Price can be at most 99,999,999.99. |
| Note | Note must be at most 200 characters. |

The first two Finish sentences name the finish asked for (spec 094 AC-1.3; spec 110 Error Scenarios); `AddProxy`'s "That finish isn't available for this printing." is its own page's. The Price sentence is `Lot::Form`'s form with the field named for this form. A field with a hint and an error lists both in `aria-describedby`, the hint first.

```html
<div class="c-field c-field--invalid">
  <label class="c-field__label" for="wish_quantity">Quantity</label>
  <label class="c-input"><input type="number" id="wish_quantity" … value="0" required aria-describedby="wish_quantity-error"></label>
  <p class="c-field__error" id="wish_quantity-error">Enter a number from 1 to 9,999.</p>
</div>
```

## Edit

`GET /wishlist/:id/edit` (spec 110 AC-4.1). It is the add form with the wish's values chosen: the heading "Edit your wish for Sol Ring", the Printing, Finish, Quantity, Price you'd pay and Note of the wish in their fields (a stored price reads "4.00"), "Save" for "Add to wishlist", and the back arrow and "Cancel" going to the Wishlist the collector came from, with its filter, sort and page (spec 105 decision 16). The printing and the finish stay changeable.

- **Printing.** "This printing" names the wish's printing; for an any-printing wish it names the card's shown printing (`WishRow`) when that can be wished, with "Any printing" staying chosen. With neither there is no choice to make, and the field reads "Any printing":

```html
<div class="c-field">
  <p class="c-field__label">Printing</p>
  <p class="c-field__value">Any printing</p>
</div>
```

- The named printing travels in the address (`printing=<external_key>`), never in a field.
- **Finish** offers the card's finishes and the wish's own, even when no searchable printing lists it now. The stored printing and finish can always be kept, retired or not (spec 110 decisions 7 and 8).
- The refusals are the add form's. A refused edit answers `422`, keeps what was typed and writes nothing.
- After "Save" the Wishlist shows "Saved your wish for Sol Ring." (a `StatusMessage`, 303). A blank price or note clears the stored one.
- **An edit that makes two wishes the same** (one printing, or any printing of one card, in one finish) merges them: the other wish takes the summed quantity, and the price and note typed when given, the edited one is removed, and the Wishlist shows "You now want 3." (spec 110 decision 2). A sum over 9,999 is refused under Quantity and both stay.

## Remove

A `ConfirmPage`, so the "…" menu links to it and never deletes directly: a `c-confirm` section, at most 560px wide, in the same `c-wishes` main (its heading breaks inside a word):

```html
<section class="c-confirm">
  <h1 class="c-pagehead__title">Remove Sol Ring from your wishlist?</h1>
  <p>C21 · 263 · Foil, want 1. This removes the wish. It doesn't change your collection.</p>
  <div class="c-form__actions">
    <form class="button_to" method="post" action="/wishlist/…"><input type="hidden" name="_method" value="delete"><button class="c-btn c-btn--danger" type="submit">Remove</button></form>
    <a class="c-btn c-btn--secondary" href="/wishlist">Cancel</a>
  </div>
</section>
```

The paragraph is the wish as the row says it (`SET · number · finish`, or "Any printing" and "Any finish", then "want N") and the consequence in one sentence that says the collection is untouched. "Remove" is the only danger-coloured control and a button that sends DELETE, so it works without scripting; the back arrow and "Cancel" go to the Wishlist the collector came from. It is `GET /wishlist/:id/removal/new`, and `DELETE /wishlist/:id` answers `303`. A retired printing carries its "Retired" tag in the paragraph, as its row does. After it the Wishlist shows "Removed Sol Ring from your wishlist."

## What the pages say afterwards

A `StatusMessage` under the header, one sentence with exact numbers: "Added Lightning Bolt to your wishlist." and "You now want 3." on the card page or the printings page it was added from; "Saved your wish for Sol Ring." (or "You now want 3." after an edit that merges) and "Removed Sol Ring from your wishlist." on the Wishlist. After Got it the Wishlist's line carries Undo (`GotIt`, `StatusAction`).

## The preview

`previews/AddToWishlist.html` and `AddToWishlistPhone.html` (the same markup; open the phone file in a 390px frame) hold the screen as parts, each with a caption: the add form; the four refusals in one form; Edit; Remove; and the four status lines. A preview has one app bar, the add form's, so it draws the Edit and Remove pages' back arrow to the Wishlist only in words. It doesn't draw the printings page's menu or its form. The routes: the add form at `GET /catalog/entries/:external_key/wishes/new` and `GET /catalog/identities/:external_key/wishes/new`, Edit at `GET /wishlist/:id/edit` and Remove at `GET /wishlist/:id/removal/new`. Wish row and page: `WishRow`, `WishlistPage`; the next step of a wish: `GotIt`.

Sources: spec 105 decisions 8, 14 and 16 and AC-3.2; spec 094 decisions 1 and 10 and AC-1.2 and AC-1.3; spec 110 decisions 2, 3, 7 and 8, FR-4, AC-2.6 and AC-4.1.

**In the household collection** (spec 127). The headings are "Add Lightning Bolt to the household wishlist", "Edit the household wish for Sol Ring" and "Remove Sol Ring from the household wishlist?", and the removal says "It doesn't change the household collection." The lines are "Added Lightning Bolt to the household wishlist.", "The household now wants 3.", "Saved the household wish for Sol Ring." and "Removed Sol Ring from the household wishlist."; the merge cap reads "A wish can hold at most 9,999. The household already wants 9,000."; the card page says "On the household wishlist: want 3" (AC-1.2, AC-1.3, AC-2.1, AC-2.2). "Price you'd pay" stays (decision 4).
