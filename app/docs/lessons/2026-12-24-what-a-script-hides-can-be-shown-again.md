---
date: 2026-12-24
spec: "126"
tags: [hotwire, css, forms]
---

# Lesson: what a script hides can be shown again, by CSS or by a morph

## Context

Spec 126 (password reset by email): the "Reset link" field is rendered visible, so that it works without scripting, and
a Stimulus controller hides it when it holds a token.

## What happened

Two things would have shown it again. `.c-field` sets `display: flex`, which beats the `hidden` attribute, so hiding the
`c-field` itself does nothing; the plan review caught that before it was built. Then a refused submission (422) was
morphed over the page: the server never sends the field hidden, the morph removed the attribute, and the controller,
still connected, did not run `connect` again.

## What to do next time

Hide a wrapper that has no class of its own, not a component element with a `display` rule. On a page whose script-made
state the server's HTML doesn't carry, have Turbo replace it (`content_for :turbo_refresh_method, "replace"`) or make the
controller react to the morph, and write a system example for the refused submission.

## Signals to watch for

A form that progressively hides or fills something with JavaScript and can answer 422; `element.hidden = true` on any
`c-*` element.
