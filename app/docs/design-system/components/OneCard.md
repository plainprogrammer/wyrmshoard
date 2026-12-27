# OneCard

Build mode's One card view: one card of the zone at a time, large, between its neighbours, with Previous and Next beside its name and its buttons in the bar at the foot. Drawn by spec 164; no view renders it yet (#352 is the first). The shell is `BuildMode`'s (with `c-build--one`), the view switch `BuildTools`' and the card's frame `ItemTile`'s.

**Markup.** The zone holds `c-onecard`; the card's buttons are in the bar at the foot, in `c-buildbar__card`.

```html
<div class="c-onecard">
  <ul class="c-onecard__row" aria-label="Cards in Considering">
    <li class="c-onecard__item" aria-hidden="true" inert><div class="c-tile__media c-onecard__media"><span class="c-tile__missing">Eternal Witness</span></div></li>
    <li class="c-onecard__item is-current"><div class="c-tile__media c-onecard__media"><span class="c-tile__missing">Evolution Sage</span></div></li>
    <li class="c-onecard__item" aria-hidden="true" inert><div class="c-tile__media c-onecard__media"><span class="c-tile__missing">Doubling Season</span></div></li>
  </ul>
  <div class="c-onecard__caption">
    <a class="c-btn c-btn--secondary c-btn--icon c-onecard__prev" href="#" aria-label="Previous card"><svg …></svg></a>
    <div class="c-onecard__text">
      <h3 class="c-onecard__name">Evolution Sage</h3>
      <p class="c-onecard__meta"><span>WAR · 159</span> <span class="c-topull">To pull <b>1</b></span></p>
      <p class="c-onecard__where">1 free in Binder 2 · card 12 of 48</p>
    </div>
    <a class="c-btn c-btn--secondary c-btn--icon c-onecard__next" href="#" aria-label="Next card"><svg …></svg></a>
  </div>
</div>

<div class="c-buildbar__card">
  <button type="button" class="c-btn c-btn--secondary">Cut<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
  <!-- a several-copies format: the c-stepper of BuildRow -->
  <button type="button" class="c-btn c-btn--primary">To Main<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
</div>
```

**States.**

- **As served** the card row does not scroll, and the current card is in its middle. Previous and Next are links to the neighbouring card.
- **With `c-onecard--swipe`**, which the building feature's script adds, the row scrolls sideways and snaps one card at a time (`scroll-snap-type: x mandatory`, `scroll-snap-stop: always`), keeps a sideways swipe to itself and uses no smooth scrolling.
- **At an end** the missing neighbour is an empty `li.c-onecard__item.c-onecard__item--none`, so the card stays in the middle, and in place of the link stands a disabled `button` with the same classes and name. With `c-onecard--swipe` the empty place is not displayed, so a swipe never stops on no card; the row's padding centres the first and last cards.
- **An empty zone** shows its sentence, "No cards in Considering yet.": no card, no Previous or Next, and no card buttons.

**Phone and wide.**

- The card is 220px wide at most, smaller on a short viewport and never under 140px, so that it, its caption and its buttons are in view together. Under 640px the row runs past the page's padding to the shell's edges, where the app bar and the foot bar end, so the neighbours are not cut short.
- One card shows one zone at every width. From 992px of the page container the zone keeps its tabs and draws the card in a centred column beside the shape panel. Under 992px the zone's head is hidden, as in the other views.
- The bar's buttons stay on one line: "Cut" and the move button share it, and the stepper keeps its own width between them. From 640px they are at most 14rem each, in the middle of the bar.

**Accessible names and roles.** The row is a list named for its zone ("Cards in Considering"). The neighbours are `aria-hidden` and `inert`. The card is named by the heading under it. "Previous card" and "Next card" name the two ways. The buttons are named as a row's are (`BuildRow`): "Cut: Evolution Sage, WAR · 159", "To Main: …".

**From the collectible.** The image. The rest names no collectible.

**Script.** None as served. #352 owes the script that turns scrolling on (`c-onecard--swipe`) and keeps the name, set, tags, position, Previous, Next and the bar's buttons on the card in view, so that a swipe only browses and no button ever points at a card that is off screen. It also moves `is-current` to the card in view and takes `aria-hidden` and `inert` off it, putting both on every other card.

**Left to the building feature.** What follows the last card, where "card 12 of 48" counts from and how the card in view is kept (#352).

**Preview:** `previews/OneCard.html` (a format that allows several copies, beside the panel) and `previews/OneCardPhone.html` (the first card and the empty zone captioned).
