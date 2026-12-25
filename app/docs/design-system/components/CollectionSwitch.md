# CollectionSwitch

The bar under the header that says which collection a page reads and writes, and changes it: "My collection" or "Household collection". Drawn by spec 113 and built by spec 123 (#384: `layouts/_collection_switch`, `WorkingCollectionsController`, `CollectionLanding`, `DrawnForCollection`). Every name in this document is a sample (Ada's household; Magic: The Gathering cards), and the URLs in the markup and the preview are not contracts. The words are the README's Households section.

**Markup** — `div.c-scope`, after the app header and before the status line (`div#status`) and `main`, holding one form with a two-way control (`c-seg`), a `role="group"` named "Collection". The pressed button is the collection shown. The two submit buttons post the kind, `personal` or `shared`, never an account id, with a hidden `return_to`.

In your own collection:

```html
<div class="c-scope">
  <form class="c-scope__form" action="#" method="post">
    <input type="hidden" name="return_to" value="/collection?view=table">
    <div class="c-seg" role="group" aria-label="Collection">
      <button type="submit" name="kind" value="personal" aria-pressed="true">My collection</button>
      <button type="submit" name="kind" value="shared" aria-pressed="false"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/></svg>Household collection</button>
    </div>
  </form>
</div>
```

In the household collection the bar takes `c-scope--household`, the other button is pressed, and the household's name and a sentence follow the control:

```html
<div class="c-scope c-scope--household">
  <form class="c-scope__form" action="#" method="post">
    <input type="hidden" name="return_to" value="/collection?view=table">
    <div class="c-seg" role="group" aria-label="Collection">
      <button type="submit" name="kind" value="personal" aria-pressed="false">My collection</button>
      <button type="submit" name="kind" value="shared" aria-pressed="true"><svg viewBox="0 0 24 24" …house, as above… aria-hidden="true">…</svg>Household collection</button>
    </div>
  </form>
  <p class="c-scope__note">Ada's household. Changes here are seen by everyone in it.</p>
</div>
```

**The bar (spec 113 decisions 1, 12 and 13).**

- The household button carries the house icon in both states (README, Iconography). The icon is in the bar only.
- From 640px of the viewport the control is compact and left-aligned, starting under the logo, and in the household collection the household's name and "Changes here are seen by everyone in it." follow it. A long name with no space breaks inside the word within the bar.
- Below 640px the control is full width, the two buttons sized by their content and stretching to fill it, each on one line, and the name and note are hidden. The bar answers the viewport, because it is part of the shell.
- The ground is `surface-raised` in your own collection and `brand-tint` in the household's; the pressed button is `brand` with `on-brand` text; the name and note are `ink`. The words and the pressed state say which collection it is too, so colour is never the only signal.
- Each button takes the `focus` ring, and on a coarse pointer the 44px floor, from the `c-seg` rules; the bar adds no rule for either.
- The bar is not sticky and is not part of the permanent header. A button in the header was drawn and rejected: with the six-link header it overflows by 112px at 640px and by 105px at 795px.

## Which pages carry the bar

Every signed-in page that reads or writes the working collection (decision 2), when households show:

- the collection and its bulk mode, the card page and printings, search, Decks and a deck, Locations, number entry, import and its preview, Currency, the Wishlist;
- the More page, because its links act on the collection;
- every form and confirmation reached from these.

Not the household page, admin pages, sign-in, sign-up, licences, or a visitor's pages.

**A focused page** (README, Mobile and Hotwire) has no header and so no bar: it names the collection in its own top bar. On the scanner (`Scanner`) the "Adding to" value starts with the collection, so that the ellipsis cuts the place and condition last:

```html
<button type="button" class="c-scan__dest"><span class="c-scan__dest-label">Adding to</span> <span class="c-scan__dest-value"><span class="c-scan__dest-text">Household · Atraxa › Main · NM</span><svg …chevron…></svg></span></button>
```

In your own collection the value reads, for example, "My collection · Blue binder · NM". The scanner's destination sheet has a read-only Collection line. The scanner shows the drawn-for alert (below) in its own alert line.

**The account menu.** When households show, the menu's first line reads "Working in: My collection" or "Working in: Household collection", because the menu is on pages with no bar too. It is text, not a link:

```html
<div class="c-menu__list"><span class="c-menu__note">Working in: My collection</span><a class="c-menu__item" href="#">Household</a><a class="c-menu__item" href="#">Export collection</a>…</div>
```

**Export** is a download, not a page: its link carries the kind as a form does (the drawn-for rule, below), and a mismatch gives the alert and no file.

```html
<a class="c-menu__item" href="/collection/export?kind=shared" data-turbo="false" data-turbo-prefetch="false">Export collection</a>
```

## When households show

Households show when the household has a household collection and either the household has two or more members or that collection holds something: a copy, a deck (with or without proxies), a place or a wish (decision 3).

- They also keep showing while the session works in the household collection, so a write that empties it takes nothing from under the collector: its result line and its Undo work as usual, and the switch goes once they have switched to their own, or in a new session.
- Otherwise nothing tells the two collections apart: no bar, no move action, no household name, no role and no changed wording. The household page also names a household of two or more, whether or not households show (`HouseholdPage`).
- A collector whose households don't show still has one "Household" item, first in the account menu (before "Export collection") and in More after Wishlist, before Currency. Its page offers only creating an invitation code and entering one (`HouseholdPage`).

## Switching

- The choice is the session's and never a parameter naming an account. A new session starts in your own collection.
- The form posts the kind and a hidden `return_to`, read through `url_from` (as `CardContext#safe_return_to` does), from which the server applies the table below. It never redirects to a bare parameter.
- Like the view switch's saved preference and the bulk selection, the choice is page state that isn't in the URL (README, Mobile and Hotwire).

Where the switch lands (decision 4):

| From | Lands on | Carries |
|---|---|---|
| The collection (grid, table, bulk) | The collection, same view; bulk mode ends | `q`, `sort`, `dir`, `view`; drops `location`, `page`, the selection |
| Decks, a deck, a deck's forms | Decks | nothing |
| Locations and its forms | Locations | nothing |
| The Wishlist and its forms | The Wishlist | the name filter and sort; drops `page` |
| Search, a card page, printings | The same page | its own params; `from` kept |
| A lot's edit, move and removal forms; Add a copy, Add to deck, Add to wishlist; the move page | That card's page, when the card can be found through the collection being left; else the collection (spec 123 decision 7) | `from` |
| The bulk pages (Set condition, Move to…, Remove, the bulk move page) | The collection table | `q`, `sort`, `dir` |
| Check deck, the deck move confirmation | Decks | nothing |
| Number entry, Currency, import and its preview | Number entry, Currency, the import upload page, each empty | nothing |
| More | More | nothing |
| The Join refusal's "Show the household collection" | The collection | nothing |
| Any other page | The collection | nothing |

## A form drawn for one collection

Every form that writes on a page that carries the bar, and every confirmation's button there, carries the kind it was drawn for, never an account id (decision 5). The household page's own forms, Rename and its confirmations act on the household and carry neither bar nor kind:

```html
<input type="hidden" name="kind" value="shared">
```

If the session works in the other collection when the form is sent, nothing is written, the collector lands on the form's page of the table above (the scanner shows the sentence in its own alert line), and the alert says which way round it was:

- "Nothing was changed. This page was for the household collection, and you're now in your collection."
- "Nothing was changed. This page was for your collection, and you're now in the household collection."

The export link and the scanner's reading of a card and its "All printings" requests carry the kind too. A request that names no kind is taken as your own collection's while households don't show; once they do, a write that names none is refused in either collection with "Nothing was changed. Reload the page and try again." (spec 123 decision 7).

```html
<div id="status" class="c-status" role="status" aria-live="polite">
  <p class="c-status__message c-status__message--alert">Nothing was changed. This page was for the household collection, and you're now in your collection.</p>
</div>
```

## The other collection's records

A record of the household collection opened from your own collection, by a link or a bookmark, is the plain 404 of [ADR 0017](../../adr/0017-row-level-tenancy-one-user-per-account.md), and so is a record of your own collection opened from the household's.

A result line lands on the page of the collection you are in and sits under the bar, as any `StatusMessage` does.

The preview is `previews/CollectionSwitch.html` (open it in a 390px frame for the phone): the bar in both states, a result line under it, a household of one's page with no bar, the account menu's working line and the scanner's destination.
