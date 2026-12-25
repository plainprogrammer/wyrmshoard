---
date: 2026-12-25
spec: "132"
tags: [css, touch-targets, design-system]
---

# Lesson: The touch floor audit measures no plain link

## Context

Implementation review of spec 132. A run's row in a `c-list` dropped the list's floor (`min-height:0`) to hold several
blocks, and put the link "Failed jobs" alone on a line.

## What happened

The link was one line high on a phone. The touch floor audit passed: it measures small controls, buttons, form fields,
summaries and `.c-btn`, not plain links, and its fixture had no failed run, so the link was never drawn.

## What to do next time

When a row drops the `c-list` floor, give each standalone link in it the floor in a coarse rule
(`.c-locations__lots a` is the model), and measure it in the page's own spec, with a fixture that draws it.

## Signals to watch for

`min-height:0` on a list row. A link that is the only thing on its line. A state-dependent link that no audit fixture
has.
