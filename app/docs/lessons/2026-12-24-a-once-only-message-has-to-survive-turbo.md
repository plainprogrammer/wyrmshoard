---
date: 2026-12-24
spec: "122"
tags: [turbo, hotwire, one-time-messages, system-specs]
---

# Lesson: A message shown once, by clearing it at render, has to survive Turbo

## Context

Spec 122 tells a removed member once: the request that draws the page clears the stored name and shows it.

## What happened

Three things could use the message up unseen or show it again. A hover prefetch's response is reused on the click, so a
claim made while answering a prefetch is shown only if the click follows. The page cache restores the line on Back
unless it is `data-turbo-temporary`, and a newline left beside the removed element stops an empty status line matching
`.c-status:empty`. A spec helper that loads a page twice (`open_in_viewport_frame`) uses the message up on the first
load, so the page it measures no longer has it.

## What to do next time

Never claim on a prefetch, and have a prefetched page drawn for a person who is owed the message turn link prefetch
off. Mark the line `data-turbo-temporary` with no whitespace beside it. In a spec, set the message up again after any
load that isn't the one under test.

## Signals to watch for

Anything read and cleared while a `GET` is answered: a one-time notice, a "new since you last looked" mark, an
onboarding step.
