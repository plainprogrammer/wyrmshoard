# StatusMessage

A one-line message under the header that confirms what just happened ("Added 1 × Lightning Bolt (M10 · 146) to your collection.") or explains why it didn't, announced by screen readers.

**Markup** — the layout renders the live region on every page, directly after the app header; the consumer provides only the message, through the `shared/status_message` partial (from a flash, or from a Turbo Stream that updates `#status`).

```html
<div id="status" class="c-status" role="status" aria-live="polite">
  <p class="c-status__message">Added 1 × Lightning Bolt (M10 · 146) to your collection.</p>
</div>
```

**Modifiers**: `c-status__message--alert` marks a message about something that didn't happen or needs attention ("You already have the most copies one lot can hold (9,999)."). It keeps the text colour and swaps the brand tint for `surface-raised` with a `warning` border, so the words carry the meaning, not the colour.

**Inline notice**: the same message classes, used outside the live region, state a lasting condition of the page itself. They are rendered with the page, not announced, and sit where they apply:

```html
<p class="c-status__message c-status__message--alert">This printing is no longer present in the upstream source.</p>
<p class="c-status__message c-status__message--alert">The card catalog hasn't been loaded yet. Ask an admin to load it.</p>
<p class="c-status__message c-status__message--alert">The card catalog hasn't been loaded yet. <a href="/admin/catalog">Go to the catalog page</a> to load it.</p>
```

**The plan banner** (spec 174 decision 4). In hosted mode a household past its plan's printing limit is told so by an inline notice in its own `c-status` wrapper, under the app header and under the collection switch where it is drawn, above `#status`, on every page of a collection but the focused scanner pages. It is the one inline notice the layout draws, and it names two sentences at most, ending with what to do; its words are `EntryLimitHelper`'s:

```html
<div class="c-status"><p id="entry_limit" class="c-status__message c-status__message--alert">You have 501 different printings. The Free plan includes 500 and takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan.</p></div>
```

- There is one live region per page (`#status`), always present so screen readers register it before it changes; `c-status:empty` hides it when there is no message.
- Messages are one plain sentence that says exactly what happened, with exact numbers: "Removed 3 × Opt (XLN · 65) from your collection.", "Saved.", never "Success!". An inline notice may add one more short sentence saying what to do about the state it describes.
- A message breaks inside a word on every page (`.c-status__message { overflow-wrap:anywhere; }`, spec 113), so a card's, a deck's or a household's name with no space stays in its box. A page adds no rule of its own for it.
- A redirect carries the message in the flash (`notice` or `alert`); an answer that leaves the page as it was updates `#status` with a Turbo Stream (`turbo_stream.update("status", …)`).
- **More than one line, when a departure is told** (spec 122 decision 7; spec 123 decision 15). A member removed from their household is told once with the alert "You're no longer in Ada's household." (`shared/household_removal`), and a session that was working in the household collection and no longer can is told once "You're now in your collection." (`shared/_working_collection_notice`), also an alert. Neither comes from the flash. The layout writes them in that order above the page's own result line or alert, `space-2` apart (`.c-status__message + .c-status__message`), and none replaces another. Each carries `data-turbo-temporary`, so Back doesn't show it again, and no whitespace may stand beside them in `#status`, or the page Turbo keeps would draw an empty strip. A page that refreshes itself takes them away with its next refresh, as it does any result line.
- A link inside a message is a brand link: `brand` colour, semibold, underlined on hover, with the `focus` ring. The catalog notice (spec 015) gives admins the link and tells everyone else who to ask.
- Use the inline notice only for a state the page is in; never put action results outside the live region, or they won't be announced.
- Padding follows the page gutter: `space-8` on wide screens, `space-4` below 640px.

**In the household collection** (spec 127). Every result line of a write names the collection, such as "Added 1 × Lightning Bolt (M10 · 146) to the household collection.", "Removed 3 × Opt (XLN · 65) from the household collection." and "Saved in the household collection."; the full lot's alert is "The household collection already holds the most copies one lot can hold (9,999)." (decision 3, AC-2.1, AC-2.2).
