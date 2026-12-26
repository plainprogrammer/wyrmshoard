---
date: 2026-12-26
spec: "none (#544)"
tags: [testing, system-specs, firefox, waits]
---

# Lesson: test each half of a two-part wait

## Context

Making `open_in_narrow_frame` wait for its frame to settle: `readyState` is `complete` and, after a forced layout, `fonts.status`
is `loaded` (#544).

## What happened

Two new examples failed without the wait and passed with it, one for a late stylesheet and one for a font that never arrives. The
final review found that the font example still passed with the `fonts` half of the condition removed. Its page asked for the font
while it was loading, and Firefox holds the load event back for such a font, so the `readyState` half raised in its place. The
first sign had been one run that reported `readyState interactive` for the font page, which was read as a reason to loosen the
expected message.

The fix was to ask for the font in the page's `onload` handler and to expect `readyState complete, fonts loading` exactly.

No example yet isolates the forced layout before the status is read: it stayed green three times with that line removed.

## What to do next time

When a wait has more than one condition, remove each condition in turn and see its own example fail. "It fails without the wait"
says nothing about the halves. To hold only a font back, request it after the load event.

## Signals to watch for

A condition joined with `&&` proved by examples that each remove the whole of it; an expected message loosened to make a run
stable; a state in a failure message that the example was not meant to produce.
