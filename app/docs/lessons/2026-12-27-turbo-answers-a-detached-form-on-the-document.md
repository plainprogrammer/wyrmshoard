---
date: 2026-12-27
spec: "none (issue #612)"
tags: [turbo, stimulus, scanner, failures]
---

# Lesson: Turbo answers a detached form on the document element

## Context

Wyrm's Hoard, a direct fix for #612: the scanner's Add, "Set" and Undo said nothing when the app's Turbo Stream didn't come back. The fix listened for `turbo:before-fetch-response` on an ancestor of each form, as the reading's fix (#609) had for a fetch of its own.

## What happened

The review found the fix still missed an add whose answer arrived late. "Scan again", a photo or "All printings" can take the add's form off the page while the request is out. Turbo's `dispatch` then sends the event to `document.documentElement`, so no listener below it runs, and Turbo's default follows: at 422 it reloads the page, at 500 it replaces it, and a lost connection says nothing. A sentence written where the tap was (a sheet closed since, say) was as silent. The first fix for that wrote on the line over the camera and left the line's Undo, another card's, beside it.

## What to do next time

- When a Turbo form can leave the page while its request is out, listen on `@document` and know the request by its address as well as by its form.
- Choose where a failure is said when it arrives, not when the button was tapped.
- When a sentence goes into a shared line, look at what else that line holds.
- Test a late failure by holding the POST (replace `window.fetch`), moving on, then releasing or dropping it.

## Signals to watch for

A `turbo:*` listener on a wrapper element; a form inside a frame, sheet or result that another control replaces; a status region chosen from `form.closest(...)`.
