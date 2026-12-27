# AddCards

Adding a card without leaving build mode: where cards go, a search over the collector's free copies or the whole catalog, and each result with one first action. One component in two places: a page of its own under 992px of the page container, and from 992px a panel left of the zones. Drawn by spec 164; no view renders it yet (#353 is the first). The shell is `BuildMode`'s.

**Markup.** The screen is a `div.c-build.c-build--adding`, the section standing before `div.c-build__zones`. The app bar is build mode's on a sub-page: the heading "Add cards", the line "Atraxa counters · Building", no "Done", and a back arrow named for the deck. The bar at the foot holds the last action only.

```html
<section class="c-addcards" aria-labelledby="addcards-title">
  <div class="c-addcards__head">
    <h2 class="c-addcards__title" id="addcards-title">Add cards</h2>
    <button type="button" class="c-btn c-btn--ghost c-btn--sm c-addcards__close">Close</button>
  </div>
  <p class="c-addcards__dest">Adding to <b>Considering</b> <button type="button" class="c-btn c-btn--ghost c-btn--sm">Change<span class="c-sr">: where cards are added</span></button></p>
  <form class="c-addcards__search"><label class="c-input"><input type="search" aria-label="Search cards" placeholder="Search cards"></label></form>
  <div class="c-seg" role="group" aria-label="Search in">
    <button type="button" aria-pressed="false">My free copies</button><button type="button" aria-pressed="true">All cards</button>
  </div>
  <h3 class="c-addcards__group">Free in your collection <span>1</span></h3>
  <ul class="c-addcards__results">
    <li class="c-result">
      <span class="c-result__media" aria-hidden="true"></span>
      <div class="c-result__body">
        <a class="c-result__name" href="#">Evolution Sage</a>
        <p class="c-result__set">WAR · 159</p>
        <p class="c-result__has">1 free in Binder 2</p>
      </div>
      <span class="c-cost" role="img" aria-label="Mana cost: 2, G">…pips…</span>
      <div class="c-result__actions">
        <details class="c-menu" data-controller="menu">
          <summary class="c-btn c-btn--secondary" aria-label="More for Evolution Sage, WAR · 159"><span class="c-result__dots" aria-hidden="true">…</span><span class="c-result__more" aria-hidden="true">More</span></summary>
          <div class="c-menu__list"><button type="button" class="c-menu__item">Add a proxy</button><button type="button" class="c-menu__item">Add a new copy</button></div>
        </details>
        <button type="button" class="c-btn c-btn--primary">Add my copy<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
      </div>
    </li>
  </ul>
  <h3 class="c-addcards__group">Not free or not owned <span>1</span></h3>
  <ul class="c-addcards__results">…results whose first action is "Plan it"…</ul>
</section>
```

**States.**

- **A result with a free copy** says where it is ("1 free in Binder 2") and its first action is "Add my copy".
- **A result with no free copy** says "You own none." or where the copies are ("Your 1 copy is in Izzet Tempo › Considering."), and its first action is "Plan it". "Add my copy" is never offered where no copy is free.
- **A proxy** is never a first action: "Add a proxy" and "Add a new copy" are behind the menu.
- **A group with no result** is not drawn.
- **A search that finds nothing** says "No cards match “…”." in place of the groups; the field and the switch stay.
- **After an addition** the bar at the foot says it ("Added Karn's Bastion to Considering.") with "Undo". The panel has no line of its own.

**Phone and wide.**

- **Under 992px** a page of its own: the zones, the tabs, the find row, the count block and the pull list's line are not drawn, and the page head is for assistive technology, which keeps the page's `h1`.
- **Under 640px** the way out is the app bar's back arrow; the heading "Add cards" stays for assistive technology and "Close" is not displayed. The other actions' button reads "…".
- **From 640px** the section's heading has "Close", page or panel, and the button reads "More". The section has no "Done", which means leaving build mode; from 992px the page head keeps its own beside "Check deck".
- **From 992px** a 360px panel left of the zones. The shape panel is not drawn, and the count, split, average and other zones are one line above the columns, which stays in view as the page scrolls on a screen at least 560px high.
- A result's actions take a line of their own where they don't fit beside its name; a long name breaks anywhere and a long cost wraps.
- An opened menu is scrolled clear of the foot bar and the tab bar under 640px. While one is open there, the section makes room below itself, so the last result's list can come up above the bar.

**Accessible names and roles.** A `section` labelled by its `h2`. The field is "Search cards" and the switch a group, "Search in". The destination's button is "Change: where cards are added", because from 992px the page head's "Change: where cuts go" is on the same screen. The thumbnail is `aria-hidden`; the name beside it names the card. The first action is named for the card ("Plan it: Contagion Engine, SOM · 145"), and the menu's button "More for Contagion Engine, SOM · 145". The `…` and "More" are `aria-hidden`.

**Households.** In the household collection "Add my copy" reads "Add a household copy", "My free copies" reads "Free household copies", "Free in your collection" reads "Free in the household collection", "Your 1 copy is in …" reads "The household owns 1; it is in …", "You own none." reads "The household owns none.", and the last-action line names the collection (README, Households).

**From the collectible.** The cost. The thumbnail is blank; a card's image there is the building feature's.

**Script.** The menu's own (`menu`), which also scrolls an opened list clear. #353 owes the search, the switch, "Change" and the additions.

**Left to the building feature.** What the search matches and how results are ordered, offering a household copy to a member working in their own collection, the words for a copy that is lent out, and where "Change" and "Close" lead (#353).

**Preview:** `previews/AddCards.html` (the panel beside two columns) and `previews/AddCardsPhone.html` (the page, with the search that finds nothing captioned).
