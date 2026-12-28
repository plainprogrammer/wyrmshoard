# BuildMode

The mode of the deck page in which a deck is changed, entered with "Build" and left with "Done": the app bar or page head, the count against the target, one zone at a time or zones in columns, and the bar at the foot with the last action and the cuts line. Drawn by spec 164; spec 173 (#260) builds it for the List view, at `/decks/:id/build` (the rules are in [collection and lots](../../architecture/collection-and-lots.md), "Build mode"). The rows are `BuildRow`'s, the tiles `DeckCardTile`'s.

**As built (spec 173), where it differs from the drawing below.**

- "Done" is a form (`button_to`, DELETE), in the app bar on a phone and in the page head from 640px: no fetch of a link changes state (FR-1). "Change" is a link to the cuts place page (a select of the places and "No location", Save and Cancel), so both work without script.
- Every button that writes is a form of its own, in `c-buildform` (`display:contents`), so the bar, row and head lay the button out as drawn. "Undo" is one, in the last-action line.
- A refused write answers the build page with its sentence in the page's alert region (`StatusMessage`), above `main`; the last-action line still shows the last action that was made, with its "Undo".
- The move group of a Considering row is `c-buildrow__moves` (`BuildRow`).
- Not built: the find row and view switch (`c-build__tools`), "Add cards" and its zone fields, "Still needed" and `c-build__pull`, planned cards, and the Cards and One card views (`c-build--one`, `c-build--adding`, `c-buildbar__card`, `c-buildsum--compact`).

**Markup.** The building feature puts `c-shell--build` on `<body>`, as `c-shell--focused` is put there. The bar at the foot is a child of the body between `<main>` and the footer. Indentation is nesting; the app bar, the count block, a tab, a zone and the bar are shown below.

```html
<body class="c-shell c-shell--build">
<header class="c-appbar c-appbar--detail c-appbar--build">
  …back link, brand…
  <div class="c-appbar__title" aria-hidden="true"><span class="c-appbar__heading">Atraxa counters</span><span class="c-appbar__sub">Building · Commander</span></div>
  …nav…
  <div class="c-appbar__actions">…add link, account menu…<a class="c-btn c-btn--ghost c-appbar__done" href="#">Done</a></div>
</header>
<main class="c-main c-page">
  <div class="c-build">
    <div class="c-build__head">
      <h1 class="c-build__title">Atraxa counters</h1>
      <p class="c-build__sub">Building · Commander<span class="c-cuts c-build__headcuts"> · cuts go to <b>Bulk box 2</b> <button type="button" class="c-btn c-btn--ghost c-btn--sm">Change<span class="c-sr">: where cuts go</span></button></span></p>
    </div>
    <div class="c-build__actions"><a class="c-btn c-btn--secondary" href="#">Check deck</a><a class="c-btn c-btn--primary" href="#">Done</a></div>
    <div class="c-build__side">
      <div class="c-buildsum">
        <p class="c-buildsum__count"><b>Main</b> 62 <b>of</b> 99</p>
        <div class="c-buildsum__more">
          <div class="c-buildsum__text">
            <p class="c-buildsum__split">51 owned · 4 proxy · 7 planned</p>
            <p class="c-buildsum__facts">avg 3.1 · 37 to go</p>
            <p class="c-buildsum__other">Commander 1 of 1</p>
          </div>
          <div class="c-curve c-curve--mini">
            <div role="img" aria-label="Mana curve of Main: mana value 0, 2 cards; 1, 9 cards (8 owned, 1 not held); … Hatched means not held: proxies and planned cards.">
              <div class="c-curve__cols" aria-hidden="true">…seven columns as DeckShape draws them, each with its count…</div>
              <div class="c-curve__labels" aria-hidden="true"><span>0</span>…<span>6+</span></div>
            </div>
            <p class="c-curve__avg">solid owned, hatched not yet</p>
          </div>
        </div>
      </div>
      <aside class="c-build__shape">…DeckShape with no title, its last part "Still needed" holding
        <a class="c-build__needed" href="#">Pull list: 3 to pull, 1 to get</a>…</aside>
    </div>
    <nav class="c-zonetabs" aria-label="Zones"><a href="#" aria-current="true"><span>Considering</span> <span class="c-zonetabs__count">48</span></a><a href="#"><span>Main</span> <span class="c-zonetabs__count">62</span></a></nav>
    <div class="c-build__zones">
      <section class="c-buildzone is-current" aria-labelledby="zone-considering-title">
        <div class="c-buildzone__head"><h2 class="c-buildzone__title" id="zone-considering-title">Considering</h2><span class="c-buildzone__count">48 cards</span></div>
        …rows, tiles, one card, or <p class="c-zone__empty">No cards in Considering yet.</p>…
        <form class="c-buildzone__add"><label class="c-input"><input type="search" aria-label="Add a card to Considering" placeholder="Add a card to Considering"></label><button class="c-btn c-btn--primary">Search</button></form>
      </section>
    </div>
    <a class="c-build__pull" href="#">Pull list: 3 to pull, 1 to get</a>
  </div>
</main>
<div class="c-buildbar">
  <div class="c-lastaction" role="status"><p class="c-lastaction__text">Cut Evolution Sage to Bulk box 2.</p><button type="button" class="c-btn c-btn--ghost c-btn--sm">Undo</button></div>
  <div class="c-buildbar__card">…One card's buttons, only in that view…</div>
  <div class="c-buildbar__cuts"><p class="c-cuts">Cuts go to <b>Bulk box 2</b></p><button type="button" class="c-btn c-btn--ghost c-btn--sm">Change<span class="c-sr">: where cuts go</span></button><a class="c-btn c-btn--secondary" href="#">Add cards</a></div>
</div>
…footer, tab bar…
</body>
```

The find box and view switch (`c-build__tools`, `BuildTools`) stand after the tabs.

**Modifiers of `c-build`.**

- `c-build--one`: one zone at every width, under its tabs, in a centred column of at most 480px beside the panel. The One card view uses it.
- `c-build--bare`: a collectible with no shape panel. From 992px the count still heads the second column, and the pull list's line stays under the columns.
- `c-build--adding`: Add cards is open (`AddCards`). It goes with either of the others; from 992px it draws no zone tabs, its zones take the width beside the panel whatever `c-build--one` says, and the pull list's line of `c-build--bare` stands after them.

**The count block.**

- The count is the deck's main count against the format's target, whichever zone is on screen: "Main 62 of 99". Under an exact or a minimum target `c-buildsum__facts` adds "37 to go"; at the target nothing; above an exact or a maximum target "4 over"; above a minimum nothing. With no target the count is "Main 62" alone.
- The split is given in text: owned, proxy and planned. A deck that holds borrowed copies names them after "owned" ("2 borrowed"). Planned cards are never counted as owned.
- Another zone's target ("Sideboard 11 of 15") is `c-buildsum__other`, shown from 992px of the page container and not in the phone strip. Each column's head also gives its own zone's count.
- `c-buildsum--compact` is the form of the Cards and One card views: under 992px one line, the count and the facts. From 992px both forms are the same.
- The count itself is one line, cut with an ellipsis, so its height is known.

**The small curve** (`c-curve c-curve--mini`) is `DeckShape`'s curve, small: a count over every column, a caption naming the two fills and a text alternative that reads every mana value. The hatched part is every slot not held, proxies and planned cards together. Where a deck holds borrowed copies a column that has one gets a third part, outlined and with no fill (`c-curve__borrowed`, as `DeckShape` draws it), between the owned part and the hatched one; the caption reads "solid owned, outlined borrowed, hatched not yet", and the text alternative names borrowed copies in each value's split ("1, 9 cards (7 owned, 1 borrowed, 1 not held)") and says "Outlined means borrowed." It is shown under 992px only; from 992px the panel's curve is beside the zones, its text alternative reading every mana value too.

**States.**

- A zone holds no card: `c-zone__empty` in place of its rows or tiles, "No cards in Considering yet."; its tab shows 0.
- No cuts place is set: "Cuts go to no location" with "Change".
- No last action: `c-lastaction` stays, empty, and takes no room, so what is written into it is announced. Empty means it holds no element, so the sentence is always in its `p`, never bare text in the region; whitespace in the region is harmless.
- Nothing to pull or get: no `c-build__pull` and no "Still needed" part.

**Phone and wide.** The layout answers to the page container, the chrome to the viewport.

- **Under 992px** one block after another and one zone on screen, the one with `is-current`. The tabs are links; the current one carries `aria-current="true"` and is marked by a tint, a heavier weight and an underline bar. Tabs that don't fit one line wrap, and a tab keeps its name and count together.
- **From 992px** every zone is a column at least 300px wide, one that doesn't fit going on the next row, and a 320px column beside them holds the count block with the panel under it. The tabs, the compact curve and the pull list's line are not shown.
- **Under 640px** "Done" is in the app bar, which shows the deck's name on one line in place of the "+" and the account menu; the cuts line and "Add cards" are in the bar at the foot; the heading stays for assistive technology.
- **From 640px** "Done", "Check deck" and the cuts line are in the page head, and each zone ends with a search field, "Add a card to Considering", which takes the place of the foot bar's "Add cards" whether the zones are columns or one at a time.

**What stays in view.** The app bar, the count block and the bar at the foot. From 992px only the count block of the second column sticks, so a tall panel scrolls under it and everything in it can be reached; with Add cards open the whole column sticks, the count in one line. The tabs and the find row scroll with the page. On a viewport under 560px high the count block scrolls too; the bar at the foot always stays. At the end of a page the bar sits above the footer and covers nothing; while scrolling under 640px it floats above the tab bar.

**44px.** Under 640px at any pointer, and on a coarse pointer at any width, every button, field, switch choice, menu item and the back arrow is at least 44px high, and every button at least 44px wide. The zone tabs are 44px high at every width. A card's name stays a text link. "Change", "Undo" and "Close" are small ghost buttons.

**Focus.** A focused control is never under a stuck part. This is done with `scroll-margin` on the controls of `main` and the footer, never a root `scroll-padding`, which would add to a menu list's own margin. Each margin is what is stuck plus a 44px control's own height, because Firefox leaves a control where it is while a line of it shows inside the margins.

| Controls | Top | Foot |
|---|---|---|
| Any control | 108px; 268px from 560px of height, under the stuck count block | 154px; 278px under 640px |
| A card's name link (row, tile, result), which can wrap to four lines | 152px; 312px from 560px of height | as above |
| Under 640px and under 360px of height | names take 108px | 217px |

Under 640px every foot margin adds `env(safe-area-inset-bottom)`, as the bar's own place above the tab bar does; so do an opened menu's margin there and the height One card leaves for what stands around its card.

**A phone under 360px high** (on its side) has no room for a focused control between the app bar and three lines over the tab bar, so there the cuts line with "Add cards" gives way while the bar holds both a last action and One card's buttons (spec 164 decision 5). Every other screen keeps its lines. The suite walks every screen's controls by keyboard at 360 × 640, 640 × 360, 639 × 360 and 568 × 320; nothing shorter than 320px is promised.

**Accessible names and roles.**

- The page's `h1` is the deck's name; the name in the phone app bar is `aria-hidden`.
- The tabs are a `nav` labelled "Zones". A zone is a `section` labelled by its `h2`, which is visually hidden under 992px, where the tabs name the zone.
- The last action is a `role="status"` region with "Undo".
- Each line of the bar is one line of text, cut with an ellipsis and whole to assistive technology.
- The reading order follows the visual order, with two exceptions from 992px: the count and its panel are read before the zones beside them, and "Check deck", "Done", the count and its panel are read before the find and switch row drawn beside the title.

**Households.** In the household collection every last-action line names it: "Cut Evolution Sage to Bulk box 2 in the household collection." (README, Households).

**From the collectible.** The shape panel, the small curve, the average and the type groups of a zone's rows. A collectible with none of them leaves them out (`c-build--bare`, no `c-curve`) and the layout holds. The count, its split, the zones, the cuts line and the bar name no collectible.

**Script.** None for the tabs: they are links, which replace history where script runs (spec 173 AC-1.4). Each write redirects back and Turbo morphs the page, keeping the scroll position, so the count, rows and status line are current. The `build-rows` controller puts focus back on the pressed button, or the next row's (AC-6.2), holds back a pointer or touch press on another row just after the rows moved (AC-2.16), lets a held Enter or Space act once (AC-2.17), and brings a refusal into view. Without script every button, tab, "Change", "Undo" and "Done" still works (AC-6.1).

**What spec 173 keeps.** The zone on screen is in the address (`?zone=`, by its key). The cuts place and the last action are kept per member, collection and deck until "Done". "Change" opens a page of its own.

**Preview:** `previews/BuildMode.html` (a format that allows several copies, two zones, the panel) and `previews/BuildModePhone.html` (one copy of each card, with the other states captioned).
