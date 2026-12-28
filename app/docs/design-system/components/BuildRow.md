# BuildRow

One card of build mode's List view: its name, set and tags, a visible "Cut" and move button, and a count stepper where the format allows several copies. Rows stand in groups under a heading. Drawn by spec 164; built by spec 173 (#260). The shell around it is `BuildMode`'s.

**As built (spec 173), where it differs from the drawing below.**

- Each button is the button of a form of its own (`c-buildform`), not `type="button"`.
- A row has a stepper where its card may have more than one copy in the deck's format, or the row already holds more than one. So a one-copy format's basic land has one, and so has an illegal second copy, which needs a way out (decision 5).
- A disabled "One more" says why in a `c-buildrow__free` line, which describes the button: "No free copy of this printing to add.", "At the limit of 4 copies." ("of 1 copy"), "At the limit: restricted to 1.", or Add to deck's sentence for a copy that can't be moved into a deck.
- A row of borrowed copies only has no buttons and says "Borrowed copies leave by a return." (decision 4).
- A Considering row's two move buttons are one group, `div.c-buildrow__moves`, at the end of the line, which wraps inside itself.

**Markup.** A group is an `h3.c-buildgroup` with its count, then a `ul.c-buildrows`. A button's name ends with the card, its set and its number, in a `c-sr` span after the visible words.

```html
<h3 class="c-buildgroup">Creatures <span>14</span></h3>
<ul class="c-buildrows">
  <li class="c-buildrow">
    <div class="c-buildrow__top">
      <div class="c-buildrow__who">
        <a class="c-buildrow__name" href="#">Evolution Sage</a>
        <p class="c-buildrow__meta"><span class="c-buildrow__set">WAR · 159</span> <span class="c-topull">To pull <b>1</b></span></p>
        <p class="c-buildrow__free">1 free in Binder 2</p>
      </div>
      <span class="c-cost" role="img" aria-label="Mana cost: 2, G">…pips…</span>
    </div>
    <div class="c-buildrow__actions">
      <div class="c-stepper" role="group" aria-label="Copies of Evolution Sage, WAR · 159">
        <button type="button" class="c-btn c-btn--secondary c-btn--icon"><span aria-hidden="true">−</span><span class="c-sr">One fewer: Evolution Sage, WAR · 159</span></button>
        <span class="c-stepper__count">4</span>
        <button type="button" class="c-btn c-btn--secondary c-btn--icon"><span aria-hidden="true">+</span><span class="c-sr">One more: Evolution Sage, WAR · 159</span></button>
      </div>
      <button type="button" class="c-btn c-btn--secondary">Cut<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
      <button type="button" class="c-btn c-btn--secondary c-buildrow__move"><span class="c-buildrow__long">Move to</span><span class="c-buildrow__short">To</span> Main<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
    </div>
  </li>
</ul>
```

Leave no space between the `c-buildrow__long` and `c-buildrow__short` spans.

**States.**

- **A one-copy format:** "Cut" and the move button, no stepper.
- **A several-copies format:** the stepper first. A button that can't act is `disabled`, as "One more" is at the limit of copies.
- **Tags**, in the line after set and number: `c-proxy` and `c-borrowed` (`ProxyTag`), `c-topull` and `c-toget` (`PlanTags`), then the legality marker as `DeckPage` draws it. A tag is never shown with a count of zero.
- **A free copy:** `c-buildrow__free` says where it is ("1 free in Binder 2").
- **An empty zone** has no group and no list: `c-zone__empty` (`BuildMode`).

**Phone and wide.**

- The stepper is on a line of its own while the list is under 360px wide, and beside "Cut" and the move button from 360px. Buttons that don't fit one line wrap. The list is a container, so a narrow column and a phone answer alike.
- Under 992px of the page container the move button reads "Move to Main" and is filled `brand`. From 992px it reads "To Main" and keeps the secondary look.
- A long name breaks anywhere; a long cost wraps within half the row.

**Accessible names and roles.** "Cut: Evolution Sage, WAR · 159", "Move to Main: Evolution Sage, WAR · 159" ("To Main: …" in columns), "One fewer: …", "One more: …", so two printings of a card differ. The stepper is a `role="group"` named "Copies of Evolution Sage, WAR · 159". The `−` and `+` glyphs are `aria-hidden`. Firefox computes "Cut : Evolution Sage, …", with a space before the colon, because the hidden span is positioned.

**Focus.** The scroll margins (`BuildMode`) clear a focused control of the count block and the bar. The name link, which can wrap to four lines, has a larger margin at the top, here and in a tile.

**Households.** The row's words are the same in the household collection; the last action it leads to names the collection (`BuildMode`).

**From the collectible.** The cost, the type groups and their headings, and the legality marker. Without them a row is its name, set, tags and buttons, and a zone is one list with no heading.

**Script.** None of the row's own; focus and repeated presses are `BuildMode`'s controller's.

**What the buttons do** (spec 173). "Cut" takes the row's owned copies to the cuts place and removes its proxies. A move button takes both to that zone: from Considering one for each other zone ("To Main", "To Sideboard"), elsewhere "To Considering" (decision 1). "One fewer" takes a proxy first, else one owned copy to the cuts place; "One more" takes one free copy of that printing. Borrowed copies are never changed.

**Preview:** `previews/BuildMode.html` and `previews/BuildModePhone.html`.
