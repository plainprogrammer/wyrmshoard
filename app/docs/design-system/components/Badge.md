# Badge

Small status markers on tiles and rows: foil/special, and success, warning or danger states.

**Markup** — the consumer provides a 12px icon and a one- or two-word label; both are required, because colour alone never carries meaning. The icon's stroke is 2.5, set by `additions.css` for `c-badge svg` (spec 063), not by its `stroke-width` attribute, which stays 1.5.

```html
<span class="c-badge c-badge--foil"><svg …/>Foil</span>
<span class="c-badge c-badge--warning"><svg …/>Price changed</span>
```

- `c-badge--foil` is the only badge with a solid fill: gold is for things that are special. At most one per tile.
- Status badges are outlined in their colour on `surface-raised`, so they stay readable over images.
- Don't invent new badge colours; add a word instead.
- One exception to the short label (spec 105 decision 5): a status that needs a clause may use a longer one. The wish row's tag "At or under your price" is `c-badge c-badge--success` with the check icon and no class of its own, about 165px wide; its label is never cut or wrapped inside, so a narrow row gives it a line of its own (`WishRow`). `Badge.html` already carries the three-word "Listed for trade".
