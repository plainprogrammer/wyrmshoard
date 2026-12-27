# PlanTags

Two tags for a deck's slots that are not held yet: "To pull", for copies to fetch from where they are kept, and "To get", for copies the collector doesn't have. They stand beside `ProxyTag`. Drawn by spec 164; no view renders them yet (#348 is the first).

**Markup** — the words and the number, in one inline element.

```html
<span class="c-topull">To pull <b>1</b></span>
<span class="c-toget">To get <b>2</b></span>
```

**How the three read apart without colour** (spec 164 FR-2, decision 1).

| Tag | Words | Outline |
|---|---|---|
| `c-proxy` | Proxy | 1px dashed |
| `c-topull` | To pull | 1px solid |
| `c-toget` | To get | 2px dotted |

- The word carries the meaning; the outline is the second signal. "To get" is 2px because 1px dots read as a thin solid line.
- "To pull" has the same solid outline as the Borrowed tag (spec 142, `ProxyTag`'s document). The two words tell them apart.
- All are 22px high outside, with `radius-sm` corners and `ProxyTag`'s type: the words in the sans family at weight 600, the number in mono at weight 400, both 12px, in `ink`. The outline is `ink-muted`, at least 3:1 against `surface`, `surface-raised` and `surface-sunken` in both themes. A tag does not wrap.
- Never a fill and never a colour. A dashed outline still means a proxy among these tags; the market price's "English printing" tag (`MarketPrice`) keeps its own dashed outline, because it is not a plan tag (decision 2).

**States.**

- There is one state: a count of one or more. A tag is never shown with a count of zero; a slot with nothing to pull or get has no tag.
- Keep the words with the number; never show the number alone inside the outline.

**Layout.** The same on a phone and wide. A tag sits inline after `set · number`, in the line under a card's name, with the other tags, and wraps to the next line with them.

**Accessible names and roles.** Plain text in the reading order: "To pull 1", "To get 2". No role, no label.

**From the collectible.** Nothing. The words name no format and no collectible.

**Script.** None.

**Left to the building feature.** Where the counts come from, and which lines show a tag (#348).

**Preview:** `previews/PlanTags.html`, and every build mode preview.
