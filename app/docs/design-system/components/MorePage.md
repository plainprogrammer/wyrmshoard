# MorePage

The page behind the tab bar's "More" tab: who is signed in, the sections that don't fit the tab bar (Locations, Wishlist), account links, and sign out. Shown for an admin, with the signed-in collector's own name and email as samples.

**Markup** — a heading and a `c-list c-more`, one row per entry; the consumer adds the admin links (users, catalog, price refreshes, jobs) only for admins.

```html
<main class="c-main">
  <h1 class="c-pagehead__title">More</h1>
  <ul class="c-list c-more">
    <li><span>Signed in as <strong>Sam</strong></span><span class="c-list__meta">sam@example.com</span></li>
    <li><a href="/locations">Locations</a></li>
    <li><a href="/wishlist">Wishlist</a></li>
    <li><a href="/household">Household</a></li>
    <li><a href="/currency/edit">Currency</a></li>
    <li><a href="/collection/export" data-turbo="false" data-turbo-prefetch="false">Export collection</a></li>
    <li><a href="/collection/import_preview/new">Import collection</a></li>
    <li><a href="/collection/number_entry">Add by number</a></li>
    <li><a href="/admin/users">Users and sign-up</a></li>
    <li><a href="/admin/catalog">Catalog</a></li>
    <li><a href="/admin/price_refreshes">Price refreshes</a></li>
    <li><a href="/admin/jobs">Jobs</a></li>
    <li><form class="button_to" method="post" action="/session"><input type="hidden" name="_method" value="delete"><button class="c-btn c-btn--secondary" type="submit">Sign out</button></form></li>
  </ul>
</main>
```

- It holds what the header's account menu holds on wide screens, so phones reach everything from the tab bar, plus "Add by number", which wide screens reach from the collection page's head (spec 026).
- No section is marked current in the header or tab bar on this page.
- Locations comes right after "Signed in as" and opens the locations page (spec 029); it is a section, and it stays in More because the tab bar's fifth tab is More and its five tabs are full: Collection, Decks, Search, Scan, More (spec 057 decision 6).
- Wishlist follows Locations and opens the Wishlist (`WishlistPage`). It is a section that starts in More, as Locations did, because the five tabs are full (spec 057 decision 6; spec 094 decision 10; spec 105 decision 9); on wide screens it is the sixth link of the header (`AppHeader`). The row is live since spec 110 (#489; AC-5.3). On the Wishlist page no tab is current, as for Locations.
- Household follows Wishlist and opens the household page (`HouseholdPage`, built by #381; spec 113, which supersedes spec 105 decision 9's order in part). The row and the account menu's item are live since spec 120 (#381), for every collector. When households show, More carries the collection bar, because its links act on the collection, and "Export collection" carries the kind it was drawn for (`CollectionSwitch`, #384).
- Currency follows Household and opens the Currency page, where the collector chooses the currency their prices are shown in; the account menu holds it too, after Import collection (spec 038).
- The admin links come in the order Users and sign-up, Catalog, Price refreshes, Jobs, in More and in the account menu alike (spec 132 AC-1.1).
- Export collection is a plain download link, outside Turbo and never prefetched; it is for every collector, so it comes before the admin links.
- Import collection follows it and opens the import preview's upload page (spec 025).
- Add by number follows Import collection and opens number entry (spec 026); the account menu doesn't hold it.
- Sign out is a form (`button_to`, DELETE), never a link, and ends only this session.
- Rows may wrap on narrow screens (`flex-wrap`), so a long email address never forces sideways scrolling.

The preview is `previews/MorePage.html`: the page as an admin sees it, at phone width (open it in a 390px frame), with the six-link header, "Household" first in its account menu, and a five-tab tab bar, none current. At a 313px container (a 360px phone) every row reads without sideways scroll and a long email address wraps.
