# StatusAction

A `StatusMessage` that offers one follow-up action, such as the one-time Undo after a bulk removal.

**Markup** — the `shared/status_message` partial renders it inside the `#status` live region when given an `undo` (a bulk removal's id) or a `got_it` (a Got it record's id), each posting to its own Undo: the sentence in a `span`, then a `button_to` whose form carries `c-status__action`.

```html
<div id="status" class="c-status" role="status" aria-live="polite">
  <div class="c-status__message c-status__message--action">
    <span>Removed 312 items from your collection.</span>
    <form class="c-status__action" data-turbo-frame="_top" method="post" action="/collection/bulk_removals/7/undo"><button class="c-btn c-btn--secondary c-btn--sm" type="submit">Undo</button><input type="hidden" name="return_to" value="/collection?bulk=1&amp;sort=condition&amp;dir=asc"></form>
  </div>
</div>
```

- One sentence and one small secondary button, never more. The sentence says what happened with exact numbers; the button names the action in one word ("Undo").
- The action is a form button (`POST`), never a link, so a prefetch can't trigger it. It carries the page the message was shown on (`return_to`), and lands there afterwards.
- The message and the button wrap onto two lines on narrow screens, with the button kept at the end.
- Offer the action only where the spec says it has no other entry point; when it has expired, the button answers with an alert message ("This removal can no longer be undone.") rather than disappearing silently.
- The layout shows an alert in preference to a notice, and never offers an Undo beside an alert, so a refusal is never hidden behind an older confirmation.
- A removed member's alert (`StatusMessage`, spec 122 decision 7) is the one alert that can stand beside an Undo: it is a line of its own above the page's line, whose Undo stays and works. It is about the household, not the action, so it hides nothing.
- Got it's result with Undo is one sentence, as above (spec 105 decision 15): "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1." (`GotIt`). Its button posts to `/wishlist/acquisitions/:id/undo` with the Wishlist page as `return_to`, and once it can't be used answers "This can no longer be undone." (spec 117 decision 8, AC-3.5, AC-3.12).
- **Households (spec 113).** A move between collections is drawn with no Undo: #385 decides for one lot and #386 for many. If #385 adds it, the lot's result is one sentence, as `MoveBetweenCollections` writes it.

**In the household collection** (spec 127). The sentence names the collection: "Removed 312 items from the household collection.", and Got it's "Added 2 × Sol Ring (C21 · 263) to Blue binder in the household collection, and the household still wants 1." (decisions 2 and 3, AC-2.1).
