# PullList

What a deck still needs from the shelves: the cards to pull, grouped by where the free copies are, then the cards to get, one column to walk down once. Drawn by spec 164; no view renders it yet (#354 is the first).

**Markup.** The page is under build mode's shell (`c-shell--build` on `<body>`). The app bar is build mode's on a sub-page: the heading "Pull list", the deck's name under it, no "Done", and a back arrow named for the deck. The bar at the foot, after `<main>`, holds one sentence and one button.

```html
<div class="c-pull">
  <h1 class="c-pull__title">Pull list</h1>
  <p class="c-pull__deck"><a href="#">Atraxa counters</a></p>
  <p class="c-pull__counts">5 <b>to pull</b> · 2 <b>to get</b></p>
  <p class="c-pull__note">Grouped by where your free copies are.</p>
  <h2 class="c-pull__place">Binder 2 <span>3</span></h2>
  <ul class="c-pull__rows">
    <li class="c-pull__row">
      <div class="c-pull__what"><span class="c-pull__name">Evolution Sage</span><span class="c-pull__meta">WAR · 159 · nonfoil · ×1</span></div>
      <button type="button" class="c-btn c-btn--secondary">In the deck<span class="c-sr">: Evolution Sage, WAR · 159</span></button>
    </li>
  </ul>
  <h2 class="c-pull__place">To get <span>2</span></h2>
  <ul class="c-pull__rows">
    <li class="c-pull__row">
      <div class="c-pull__what"><span class="c-pull__name">Doubling Season</span><span class="c-pull__meta">2XM · 168 · ×1</span><p class="c-pull__has">You own none.</p></div>
    </li>
  </ul>
</div>

<div class="c-buildbar">
  <div class="c-pull__foot"><p>Scanning a card into the deck clears its line too.</p><a class="c-btn c-btn--primary" href="#">Scan into deck</a></div>
</div>
```

**States.**

- **The counts** are copies: the head adds up each group's lines, and a group's heading gives its own total.
- **A "To pull" line** gives the name, set, number, finish and count, under the place its free copy is in, with "In the deck".
- **A "To get" line** gives the name, set, number and count, and what the collector has of it: "You own none." where no deck holds a copy, else where the copies are, as "Deck › Zone", naming each place when there are several: "Your 1 copy is in Izzet Tempo › Considering.", "Your 2 copies are in Izzet Tempo › Main and Atraxa counters › Considering." It takes no action: nothing on it can say the card is in the deck.
- **Nothing to pull** leaves out its groups and the note; **nothing to get** leaves out "To get".
- **Nothing planned:** the title and the deck, then "Nothing to pull or get.", with no counts, note or group.

**Phone and wide.**

- One column, at most 720px wide at any width.
- Under 640px the app bar says "Pull list" and the deck, and the heading stays for assistive technology. The deck's line is not displayed: its link would take focus unseen, and the back arrow, "Back to Atraxa counters", is the way back.
- From 640px the header has no back arrow, so the deck's name under the heading is a link to the deck.
- A long name or place breaks anywhere. The foot sentence wraps beside its button, and the bar floats above the tab bar.

**Accessible names and roles.** The page's `h1` is "Pull list", each place an `h2`, its lines a list. The deck's name is a link to the deck. "In the deck" is named for the card: "In the deck: Evolution Sage, WAR · 159".

**Households.** In the household collection "where your free copies are" reads "where the household's free copies are", "Your 1 copy is in …" reads "The household owns 1; it is in …", "You own none." reads "The household owns none.", and a last-action line names the collection (README, Households).

**From the collectible.** The finish's words. The rest names no collectible.

**Script.** None.

**Left to the building feature.** What "In the deck" does, how lines are ordered within a place, and where "Scan into deck" goes (#354).

**Preview:** `previews/PullList.html` (with a card held in two decks) and `previews/PullListPhone.html` (with the empty list captioned).
