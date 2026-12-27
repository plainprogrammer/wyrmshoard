# BuildTools

Build mode's find box and view switch: find a card by name, and choose how the cards are shown. Drawn by spec 164; no view renders them yet (#350 finds, #351 and #352 add views).

**Markup** — a `c-buildfind` in `c-build__tools` (`BuildMode`), holding the find box twice and the switch. The switch is `ViewSwitch`'s `c-seg`, unchanged, with words and no icons.

```html
<div class="c-build__tools">
  <div class="c-buildfind">
    <form class="c-buildfind__zone"><label class="c-input"><input type="search" aria-label="Find in Considering" placeholder="Find in Considering"></label></form>
    <form class="c-buildfind__deck"><label class="c-input"><input type="search" aria-label="Find in this deck" placeholder="Find in this deck"></label></form>
    <div class="c-seg" role="group" aria-label="View">
      <button type="button" aria-pressed="true">List</button>
      <button type="button" aria-pressed="false">Cards</button>
      <button type="button" aria-pressed="false">One card</button>
    </div>
  </div>
</div>
```

**States.**

- One view is pressed, filled `brand` as in every `ViewSwitch`.
- Offer only the views that are built. While there is one, draw no switch.
- A find that matches nothing: the zone says "No cards match “…”." in place of its rows or tiles.

**Phone and wide.**

- Under 992px of the page container the box searches the zone on screen and says so ("Find in Considering"); the tools scroll with the page, under the zone tabs.
- From 992px the box reads "Find in this deck", is 14rem wide and stands with the switch in the page head's row.
- Where the box and the switch don't fit one line, as with three views on a phone, the switch goes under the box, which is never narrower than 12rem where the line allows it.

**Accessible names and roles.** Each field is a search field named by its `aria-label`; the layout shows one, so only one is there for assistive technology. The switch is a `group` named "View", its buttons carrying `aria-pressed`.

**From the collectible.** Nothing.

**Script.** Choosing a view and finding are the building features'.

**Left to the building feature.** How the chosen view is kept and what the find matches (#350).

**Preview:** every build mode preview (`previews/BuildMode.html`, `previews/BuildCards.html` and their `…Phone` files).
