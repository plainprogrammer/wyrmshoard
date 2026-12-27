# DeckCardTile

One card of build mode's Cards view: its image, name, set and tags over the same buttons a row has. Drawn by spec 164; no view renders it yet (#351 is the first). The shell is `BuildMode`'s and the view switch `BuildTools`'.

**Markup** — a zone's tiles are a `ul.c-buildgrid`. A tile's image takes `ItemTile`'s frame and placeholder.

```html
<ul class="c-buildgrid">
  <li class="c-buildtile">
    <div class="c-tile__media c-buildtile__media" aria-hidden="true"><span class="c-tile__missing">Deepglow Skate</span></div>
    <a class="c-buildtile__name" href="#">Deepglow Skate</a>
    <p class="c-buildtile__meta"><span>CM2 · 39</span> <span class="c-proxy">Proxy <b>1</b></span></p>
    <!-- a several-copies format: the c-stepper of BuildRow -->
    <div class="c-buildtile__actions">
      <button type="button" class="c-btn c-btn--secondary">Cut<span class="c-sr">: Deepglow Skate, CM2 · 39</span></button>
      <button type="button" class="c-btn c-btn--secondary">To Main<span class="c-sr">: Deepglow Skate, CM2 · 39</span></button>
    </div>
  </li>
</ul>
```

**States.**

- **With an image:** an `img` in place of `c-tile__missing`, its `alt` empty.
- **With no image:** the placeholder shows the card's name.
- **One-copy and several-copies formats,** tags and disabled buttons: as in `BuildRow`. Both buttons are secondary, and the move button reads "To Main" at every width.
- **An empty zone** shows its sentence in place of the tiles, "No cards in Considering yet."

**Phone and wide.** There are always at least two tiles across: two on a 360px phone and in a column, more where each can be 136px wide or more. In a column of 300px each is a little under 136px. A tile's buttons share a line where they fit and wrap where they don't; a long name breaks anywhere.

**Accessible names and roles.** A list of cards. The image's place is `aria-hidden`, because the name link under it names the card. Buttons are named as a row's are (`BuildRow`): "Cut: Deepglow Skate, CM2 · 39", "To Main: …".

**From the collectible.** The image. The grid has no type groups.

**Script.** None.

**Left to the building feature.** Tile sizes, type groups in the grid and the handling of a card with no image beyond the placeholder (#351).

**Preview:** `previews/BuildCards.html` and `previews/BuildCardsPhone.html`.
