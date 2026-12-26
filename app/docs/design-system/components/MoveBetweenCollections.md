# MoveBetweenCollections

Moving copies, a selection or a deck between your own collection and the household collection, one pattern for the three. Drawn by spec 113 and built: one lot (spec 139, #385), a deck (spec 141, #387) and many lots from bulk mode (spec 140, #386). Every name and figure in this document is a sample (Magic: The Gathering cards; a deck called Goblins), and the URLs and field names in the markup and the previews are not contracts. The words are spec 113's; the names of things are the README's Households section.

- The actions show only when households show (`CollectionSwitch`).
- Only your own collection and the household collection are ever offered; another member's never is.
- A move is a separate action beside `Move copies`, not a choice inside it, and the picker lists only the destination's own places.

## A lot: the row menu item (#385)

On a lot's row menu, after "Move copies": "Move to household collection…" from your own collection, "Move to my collection…" from the household's.

```html
<div class="c-menu__list">
  <a class="c-menu__item" href="#">Edit copy</a>
  <a class="c-menu__item" href="#">Move copies</a>
  <a class="c-menu__item" href="#">Move to household collection…</a>
  <div class="c-menu__sep"></div>
  <a class="c-menu__item c-menu__item--danger" href="#">Remove</a>
</div>
```

## A lot: the move page (#385)

A `Form` page in `Move copies`' shape, whose `main` carries `c-household`. It is reached from a card page, so it carries the collection bar.

```html
<main class="c-main c-page c-household">
  <div class="c-pagehead">
    <div>
      <h1 class="c-pagehead__title">Move copies of Sol Ring (C21 · 263) to the household collection</h1>
      <p class="c-pagehead__stats">NM · Blue binder · ×3 · in your collection</p>
    </div>
  </div>
  <form class="c-form" action="#" method="post">
    <input type="hidden" name="kind" value="personal">
    <input type="hidden" name="direction" value="shared">
    <input type="hidden" name="household_stamp" value="…">
    <input type="hidden" name="shown_quantity" value="3">
    <input type="hidden" name="shown_location" value="4">
    <div class="c-field">
      <label class="c-field__label" for="move_copies">Copies</label>
      <label class="c-input"><input type="number" id="move_copies" name="move[copies]" min="1" max="3" value="2" inputmode="numeric" required></label>
    </div>
    <div class="c-field">
      <label class="c-field__label" for="move_location_id">Place in the household collection</label>
      <select id="move_location_id" name="move[location_id]"><option value="" selected>No location</option><optgroup label="Places"><option value="7">Shelf box</option></optgroup><optgroup label="Decks"><option value="9">Atraxa › Main</option></optgroup></select>
      <p class="c-field__hint">Everyone in the household can see, change and remove them there.</p>
    </div>
    <div class="c-form__actions"><button class="c-btn c-btn--primary" type="submit">Move to household</button><a class="c-btn c-btn--secondary" href="#">Cancel</a></div>
  </form>
</main>
```

The two directions:

| Part | Into the household collection | Into your own |
|---|---|---|
| Heading | "Move copies of Sol Ring (C21 · 263) to the household collection" | "Move copies of Sol Ring (C21 · 263) to your collection" |
| Stats | "NM · Blue binder · ×3 · in your collection" | "NM · Shelf box · ×3 · in the household collection" |
| Picker's label | "Place in the household collection" | "Place in your collection" |
| Hint | "Everyone in the household can see, change and remove them there." | "Only you can see them there." |
| Button | "Move to household" | "Move to my collection" |

- The picker is the grouped picker of `Form` over the destination's own places and deck zones only, "No location" first and chosen. A destination with no places still moves, to "No location".
- No Undo: one lot has none (spec 139), and neither has a selection (spec 140 decision 8).
- The stats line is the lot's usual line, so it also shows the set, number, finish, language and price paid.

**Price paid.** When the two collections' currencies differ and a moving copy has a price paid, the page adds a line saying what happens to it: "Price paid stays 4.00 and is read in GBP there.", or, for a selection or a deck, "Prices paid stay as written and are read in GBP there." One lot's move keeps the price as the number it is and merges only into a lot of the same identity (spec 139).

```html
<p class="c-field__hint">Price paid stays 4.00 and is read in GBP there.</p>
```

On the move page and the bulk page it is that hint, under the destination's own hint and above the buttons. On the deck's confirmation it is a second plain paragraph under the sentence (`<p>Prices paid stay as written and are read in GBP there.</p>`).

## A selection: bulk mode (#386)

Bulk mode's bar and its "More bulk actions" menu gain "Move to household…" (or "Move to my collection…"), after "Move to…" where that shows and after "Set condition…" otherwise (`BulkForm`). It shows when households show, whether or not the collection the copies are in has places. Every copy of every selected lot moves, lots in deck zones included (spec 140 decision 3); borrowed copies are never selected, so none moves, and the page says nothing about them (spec 142).

```html
<button type="submit" form="bulk" name="go" value="move_collection" class="c-btn c-btn--secondary c-btn--sm">Move to household…</button>
```

The button submits the selection's form, `#bulk`, so that form carries the hidden `kind` it was drawn for. It opens a page titled "Move 12 items to the household collection" (into your own, "Move 12 items to your collection"; "1 item"), whose document title is "Move items · Wyrm's Hoard". It has the place picker, "No location" first and chosen, no Copies field, and under the picker a hint of its own for each of these, in this order:

| Hint | When |
|---|---|
| "Everyone in the household can see, change and remove them there." (into your own, "Only you can see them there.") | Always |
| "They leave their places and decks here." | A selected lot is in a place or a deck zone (spec 140 decision 8) |
| "Prices paid stay as written and are read in GBP there." | The currencies differ and a selected lot has a price paid |

Besides `kind` and `direction`, the form sends `household_stamp`, as one lot's does, `counted` (an opaque digest of the lots the page counted and the copies of each, so that a changed selection moves nothing) and the place as `move[location_id]`, blank for "No location". Back and "Cancel" return to the bulk table it came from. There is no Undo (spec 140 decision 8). Its `main` carries `c-household`, as the move page's does:

```html
<main class="c-main c-page c-household">
  <div class="c-pagehead"><div><h1 class="c-pagehead__title">Move 12 items to the household collection</h1></div></div>
  <form class="c-form" action="#" method="post">
    <input type="hidden" name="kind" value="personal">
    <input type="hidden" name="direction" value="shared">
    <input type="hidden" name="household_stamp" value="…">
    <input type="hidden" name="counted" value="…">
    <div class="c-field">
      <label class="c-field__label" for="move_location_id">Place in the household collection</label>
      <select id="move_location_id" name="move[location_id]"><option value="" selected>No location</option><optgroup label="Places"><option value="7">Shelf box</option></optgroup></select>
    </div>
    <p class="c-field__hint">Everyone in the household can see, change and remove them there.</p>
    <p class="c-field__hint">They leave their places and decks here.</p>
    <div class="c-form__actions"><button class="c-btn c-btn--primary" type="submit">Move to household</button><a class="c-btn c-btn--secondary" href="#">Cancel</a></div>
  </form>
</main>
```

Each refusal moves nothing, keeps the selection and draws this page again (422) with a fresh count, its sentence as the page's alert:

| Refusal | Sentence |
|---|---|
| No selected lot is left | "None of the selected items are in your collection any more." ("… in the household collection any more.") |
| More than 5,000 lots, its own count | "This selection has 8,210 lots. At most 5,000 can move at once. Filter the collection and move it in parts." This page has no picker and no move button, only "Cancel", and says it as soon as it opens |
| The selection changed since the page counted it | "The selection changed since this page opened. Check the count and move again." |
| A lot's finish or condition is no longer offered | "Nothing moved. Sol Ring (C21 · 263) has a finish or condition that isn't offered any more. Edit that copy first." |
| A destination lot would pass 9,999 | "Nothing moved. Sol Ring (C21 · 263) would have more than 9,999 copies in one lot." |

## A deck (#387)

A deck moves whole and needs no place. Its sentence takes the singular for one ("1 copy and 1 proxy") and writes a count of 1,000 or more with a separator; a deck with no proxies drops "and N proxies" (spec 141 AC-1.4). Its "…" menu gains "Move to household collection…" (or "Move to my collection…"); the Decks list's row buttons gain nothing.

```html
<div class="c-menu__list"><a class="c-menu__item" href="#">Change format</a><a class="c-menu__item" href="#">Move to household collection…</a><div class="c-menu__sep"></div><a class="c-menu__item c-menu__item--danger" href="#">Remove deck</a></div>
```

The item opens a confirmation, a `ConfirmPage` under `c-decks`, whose rule wraps its text, with `c-household` for its buttons. A move destroys nothing, so the button is primary.

| Part | Into the household collection | Into your own |
|---|---|---|
| Heading | "Move Goblins to the household collection?" | "Move Goblins to your collection?" |
| Sentence | "It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there." | "It moves whole, with 74 copies and 2 proxies in its zones. Only you can see it there." |
| Buttons | "Move deck", "Cancel" | "Move deck", "Cancel" |

A deck without copies words its first sentence its own way, before the same second sentence (spec 141 decision 6, AC-1.4):

| The deck holds | First sentence |
|---|---|
| Proxies and no copy | "It moves whole, with 2 proxies in its zones." |
| Neither | "It moves whole. Its zones are empty." |

When the two collections' currencies differ and a moving lot has a price paid, a second paragraph follows the sentence, "Prices paid stay as written and are read in GBP there.", naming the destination's currency; it is absent otherwise (spec 141 AC-5.2).

The button's form sends the `kind` the page was drawn for, the `direction` (the destination's kind, `shared` or `personal`) and the `household_stamp` of the household collection the page was drawn for, as the lot's move page does (spec 141 decision 7, AC-1.3).

```html
<main class="c-main c-page c-decks c-household">
  <section class="c-confirm">
    <h1 class="c-pagehead__title">Move Goblins to the household collection?</h1>
    <p>It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there.</p>
    <p>Prices paid stay as written and are read in GBP there.</p>
    <div class="c-form__actions">
      <form class="button_to" method="post" action="#"><input type="hidden" name="kind" value="personal"><input type="hidden" name="direction" value="shared"><input type="hidden" name="household_stamp" value="…"><button class="c-btn c-btn--primary" type="submit">Move deck</button></form>
      <a class="c-btn c-btn--secondary" href="#">Cancel</a>
    </div>
  </section>
</main>
```

Three refusals, the same page shape, each headed "Goblins can't move yet" with one action, "Back to Goblins". Nothing moves.

| Refusal | Sentence into the household collection | Sentence into your own |
|---|---|---|
| The deck holds borrowed copies (spec 142) | "Return the borrowed copies first." | Not reached: a household deck borrows nothing |
| Deck name taken | "The household collection already has a place or a deck named “Goblins”. Rename one of them, then move the deck." | "Your collection already has a place or a deck named “Goblins”. Rename one of them, then move the deck." |
| The 500 limit | "The household collection already has 500 places and decks. Remove one, then move the deck." | "Your collection already has 500 places and decks. Remove one, then move the deck." |

## Field errors and refused moves

Under "Copies" on the move page, as any `Form` error:

| Error | When |
|---|---|
| "This lot changed. Check the quantity and try again." | The lot no longer holds the quantity the page showed (`shown_quantity`), as after the same form was sent once already (spec 154). The page is drawn with the lot's quantity now and the number typed kept |
| "This lot was moved. Check its location and try again." | The lot is no longer where the page showed it (`shown_location`, blank for no location), its quantity unchanged |
| "Choose from 1 to N copies." | The number is not one the lot holds; N is the lot's copies |
| "One lot can hold at most 9,999 copies." | The lot at the destination would pass 9,999 |

```html
<div class="c-field c-field--invalid">
  <label class="c-field__label" for="move_copies">Copies</label>
  <label class="c-input"><input type="number" id="move_copies" name="move[copies]" min="1" max="3" value="4" inputmode="numeric" required aria-describedby="move_copies-error"></label>
  <p class="c-field__error" id="move_copies-error">Choose from 1 to 3 copies.</p>
</div>
```

A selection's move has no field to mark: its refusals are under "A selection: bulk mode" above.

## Result lines

Each is a `StatusMessage`, and lands in the collection you are in: a lot on its card page, a selection on the bulk table it came from with nothing selected, a deck on Decks (its own page now belongs to the other collection). A move writes across the two collections, so its line names the one it went to.

| Result | Into the household collection | Into your own |
|---|---|---|
| A lot | "Moved 2 × Sol Ring (C21 · 263) to the household collection, Shelf box, and 1 is still in your collection." | "Moved 2 × Sol Ring (C21 · 263) to your collection, Blue binder, and 1 is still in the household collection." |
| A selection | "Moved 12 items to the household collection, Shelf box." | "Moved 12 items to your collection, Blue binder." |
| A deck | "Moved Goblins to the household collection." | "Moved Goblins to your collection." |

With "No location" the place is left out of the line. The last clause of a lot's line shows only when copies remain, and takes the plural for more than one ("and 2 are still in your collection"). It is one sentence, as `StatusAction` asks of a line with an Undo.

## Contracts

- A move names its destination by direction (into your collection or the household's) and its place or zone by an id looked up through the destination account, so another account's id is a 404. It never takes an account id.
- Every form and confirmation button here also carries the kind it was drawn for, `personal` or `shared` (`CollectionSwitch`, the drawn-for rule).

The previews are `previews/MoveBetweenCollections.html` and `MoveBetweenCollectionsPhone.html` (the same markup; open the phone file in a 390px frame): the move page both ways, the row menus, the price line and the errors, the bulk bar and page, the deck's menu, confirmation and refusals, and the result lines.
