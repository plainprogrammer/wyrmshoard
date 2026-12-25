# NumberEntry

Adding cards from one set by collector number (spec 026), to the collection or the wishlist (spec 118): where the next line goes, the chosen set and language, one line's fields in a row, a choice when a number matches more than one printing, and the list of what was added, with Undo and Done.

**Markup** — inside `.c-main.c-page`, after the page head:

```html
<div class="c-numentry">
  <form class="c-numentry__destination" method="get">
    <input type="hidden" name="type" value="mtg"><input type="hidden" name="set" value="mh3"><input type="hidden" name="language" value="en">
    <span class="c-field__label" id="number-entry-destination-label">Add to</span>
    <div class="c-seg" role="group" aria-labelledby="number-entry-destination-label">
      <button type="submit" aria-pressed="true">Collection</button>
      <button type="submit" name="to" value="wishlist" aria-pressed="false">Wishlist</button>
    </div>
  </form>
  <div class="c-numentry__set">
    <p class="c-numentry__setname"><strong>Modern Horizons 3</strong> <span class="c-numentry__data">MH3</span></p>
    <form class="c-numentry__language" method="get">…<select id="number_entry_language">…</select><input type="submit" class="c-btn c-btn--secondary c-btn--sm" value="Change language"></form>
    <a class="c-btn c-btn--ghost c-btn--sm" href="…">Change set</a>
  </div>
  <form class="c-numentry__line" method="post" data-controller="number-entry">
    <div class="c-field"><label class="c-field__label" for="line_number">Number</label><label class="c-input"><input id="line_number" name="line[number]" autofocus></label></div>
    <div class="c-field"><label class="c-field__label" for="line_quantity">Quantity</label><label class="c-input"><input type="number" id="line_quantity" name="line[quantity]" value="1"></label></div>
    <div class="c-field"><label class="c-field__label" for="line_finish">Finish</label><select id="line_finish" name="line[finish]">…</select></div>
    <div class="c-numentry__add"><input type="submit" class="c-btn c-btn--primary" value="Add"></div>
  </form>
  <section id="number_entry_list" class="c-numentry__list">
    <div class="c-section__head"><h2 class="c-section__title">This list: 3 lines, 6 cards</h2><span class="c-section__actions"><button class="c-btn c-btn--secondary c-btn--sm">Done</button></span></div>
    <ul class="c-list"><li><span>Psychic Frog</span><span class="c-list__meta"><span class="c-numentry__data">MH3 · 47 · ×4</span> · <span class="is-muted">Nonfoil</span></span><span class="c-list__end"><button class="c-btn c-btn--secondary c-btn--sm">Undo</button></span></li></ul>
  </section>
</div>
```

- "Add to" is the first thing in `c-numentry` whenever a form shows: a `c-seg` of two text buttons (no icons, so no `c-seg__label`) that submit a `GET` form of their own, so the choice reloads the page from its address (`to=wishlist`; Collection adds nothing) and works without scripting. The form carries the set, language, finish and location the page shows; on the set form it carries nothing. It adds no size rule: `c-seg button` already meets the touch floor on a coarse pointer (spec 075).
- With Wishlist chosen the line form has no Location field (a wish has no place; the location chosen before is kept in a hidden field), and every form and "Change set" on the page keeps Wishlist chosen.
- A wish line's row adds "on your wishlist" to its meta, its Undo is named "Undo … on your wishlist", and once its wish has changed it shows the `c-tag` "Changed in your wishlist" in place of Undo. Wish lines and collection lines share one list.
- The line's fields sit in one row on wide screens (number, quantity, finish, Add) and two columns below 640px of the page, with Add full width. Tab order is number, quantity, finish, Add; Enter in any field adds the line.
- Set codes, numbers and quantities use the `data` face (`c-numentry__data`, Plex Mono).
- A set with one language states it in place of the language form: `<p>Language: <span class="c-numentry__data">EN</span></p>`.
- Add lines up with the inputs, not their labels: its cell is padded by the label's line and the field's gap. Below 640px it spans both columns.
- A special finish shows as the `FinishBadge`; any other as muted text, as in the copies table.
- When a number matches more than one printing, `c-numentry__choice` lists one secondary button per match above the line form, the first focused.
- A line whose copies changed in the collection shows a `c-tag` ("Changed in your collection") in place of Undo.
- The list shows the 10 newest lines; the rest are behind "Show all N" in a `<details>` (`c-numentry__more`).
- The page uses `.c-main.c-page`, the detail-page container (`c-page`, from `ItemPage`), so its parts respond to the page's width below 640px.
- The number and quantity inputs take the `data` face through `c-numentry__data-input`.
- Everything works without scripting. The `number-entry` Stimulus controller selects a rejected number and lets Enter on the finish select add the line.
- The Language label and its select are one `c-select` label with a visible name and the `--space-2` gap `FilterSelect` gives every `c-select` with a visible name (issue #317); the language row adds no spacing rule for it.
- On a coarse pointer the Language select (`c-select`) and the line form's Finish and Location selects (`c-field`) are at least the touch floor (44px) high (`FilterSelect`, `Form`, spec 072); the language row (which already centred its controls) keeps its select and its "Change language" button, both 44px there (spec 075).

**In the household collection** (spec 127). A wish line says "on the household wishlist", in its row and in its Undo's name; a changed line's tag is "Changed in the household wishlist" or "Changed in the household collection" (AC-1.6). The result and Undo lines name the household collection or wishlist, and the list's title stays "This list" with its own refusal, "That line is no longer in your list." (decisions 3 and 4, AC-2.1).
