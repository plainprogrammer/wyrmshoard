# AppHeader

The top bar on every page: logo, main navigation and the account menu; on phones, the logo mark, an add button and the account menu.

**Markup** — the consumer provides the nav links (with `aria-current="page"` on the current section), the collector's initial for the avatar, and the add link shown on phones.

```html
<header class="c-appbar" id="appbar" data-turbo-permanent>
  <a class="c-appbar__brand" href="/" aria-label="Wyrm's Hoard home">
    <span class="c-appbar__wordmark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""><span class="c-appbar__name">Wyrm's Hoard</span></span>
    <span class="c-appbar__mark"><img class="c-logo--light" src="wyrms-hoard-mark.svg" alt=""><img class="c-logo--dark" src="wyrms-hoard-mark-reversed.svg" alt=""></span>
  </a>
  <nav class="c-appbar__nav" aria-label="Main"><a href="/collection" aria-current="page">Collection</a>…</nav>
  <div class="c-appbar__actions">
    <a class="c-btn c-btn--primary c-btn--sm c-btn--icon c-appbar__add" href="/items/new" aria-label="Add items">…</a>
    <details class="c-menu"><summary class="c-avatar" aria-label="Account: James">J</summary>…</details>
  </div>
</header>
```

- Sections, in order for a collector: Collection, Decks, Search, Scan, Locations (spec 057 decision 6), then Wishlist (spec 105 decision 9; built by spec 110, #489). Collectors will be able to choose and reorder them later; whatever they pick appears in the same order in the `TabBar` on phones, so the app has one navigation model at every width.
- A collector's header links Collection, Decks, Search, Scan, Locations and Wishlist, in that order (spec 062 AC-4.1; Locations joined in spec 029 and Wishlist in spec 110). Wishlist is `link_to "Wishlist", wishes_path`, current on the Wishlist page only: the Edit and Remove pages mark no section (spec 110 AC-5.2). Decks is `link_to "Decks", decks_path`, current on the Decks, New deck, Rename and removal pages. At 640px, where the nav first appears, the six links share one line with the account menu (spec 110 AC-5.2). `spec/system/design_system_wish_list_spec.rb` measures them on the app's real header, and that a seventh link does not fit; `spec/system/design_system_deck_rules_spec.rb` measures the five-link rule, which stays in the CSS, by taking links away (spec 062 AC-4.2; spec 110 FR-4). A visitor's header on an open catalog has Search only, so no Decks link (spec 062 AC-4.9).
- The text wordmark (`TextWordmark`) needs more room than the old image: five links first fit beside it at a 737px viewport, and even four links don't fit at 640px. So the logo mark replaces it from 640px to 761px while the nav holds two or more links, and the text shows from 762px (spec 057 decision 19, changed by spec 092 decision 14, which supersedes spec 057 AC-1.6). The rule is `.c-appbar:has(.c-appbar__nav > :nth-child(2))`, so a header with two to five links shows the mark from 640px to 761px, and a visitor's one-link header keeps the text. A collector's header has six links, so the next rule carries the mark on to 794px.
- **Six links (spec 105 decision 10).** The wish list adds Wishlist after Locations as the header's sixth link, live since spec 110 (#489). A sixth link does not fit at 640px even beside the mark, so for a header whose nav holds six links (`.c-appbar:has(.c-appbar__nav > :nth-child(6))`, `additions.css`, "Header room for six links") the links' padding is `space-2` (8px) and not `space-3` (12px) from 640px, the width the nav first shows. Measured in headless Firefox, when the live header had five links, with a sixth cloned in, in a narrow frame whose width includes the scrollbar, which is what the media queries answer: six links first fit beside the text wordmark at 770px (*F*), so the logo mark stands in from 640px to 794px and the text returns from 795px (*W* = *F* + 25px, the room the five-link rule keeps). At 640px the nav ends 43px before the account menu, 19px more than the bar's 24px gap: that is the spare beside the mark, accepted as measured. This supersedes spec 092 decision 14 for a header with six links only: a five-link or visitor header is untouched (its links keep 12px, and the five-link swap still ends at 761px). `spec/system/design_system_wish_list_spec.rb` measures the live header's six links at 640, 700, 794, 795, 796 and 1280px, the padding of five and six links, and that a seventh link does not fit at 640px.
- The current section gets a 2px `brand` underline and `ink` text; the others are `ink-muted`.
- Profile, settings, import/export and sign-out live in the avatar menu, never in the main nav.
- The logo swaps light/dark with `data-theme`; the wordmark shows on wide screens, the mark alone on phones, and the mark also stands in from 640px to 761px while the nav holds two or more links, or to 794px with six (above).
- Below 640px (viewport) the nav hides, the mark replaces the wordmark and the icon-only `+` (`c-appbar__add`) appears; the page head's own buttons hide (except the Decks page's New deck, spec 060 decision 24).
- On a shared instance the avatar shows who is signed in. When households show, the menu under it starts "Working in: My collection" or "Working in: Household collection" (`CollectionSwitch`, #384), because the menu is on pages with no switch bar too.
- **Households (spec 113).** The account menu gains "Household" before "Export collection", for every collector, never a main-nav link (`HouseholdPage`, #381). The collection switch is a bar under the header, not part of it (`CollectionSwitch`, #384). "Household" is live in the account menu since spec 120 (#381); the switch and the menu's "Working in:" line are not until #384.
- It is sticky at the top, 56px tall; anything else sticky sits below it.
- On detail pages (`c-appbar--detail`) phones show a back arrow (`c-appbar__back`) instead of the logo, and the `+` is left out because the page has its own primary action.
- The preview (`previews/AppHeader.html`) draws the six-link header twice, Collection current and then Wishlist current (the 2px `brand` underline and `ink` text), as every signed-in preview draws it (spec 105 decision 9; spec 110 FR-4; spec 057 decision 17).
