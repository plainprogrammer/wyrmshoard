---
date: 2026-12-25
spec: "143"
tags: [specs, design-system, system-specs]
---

# Lesson: read a component's narrow rules before writing a phone-width criterion

## Context

Spec 143 AC-3.3 asked that nothing scroll sideways at 345px and 361px, the line under the collection switch among the things drawn.

## What happened

`CollectionSwitch.md` hides that line below 640px, so it is never drawn at those widths and the browser example could not find it. The spec review had not noticed either. The criterion was corrected to 700px for that line (spec 1.0.1).

## What to do next time

Before naming an element in a criterion at a phone width, read its component doc for what the narrow layout hides or moves.

## Signals to watch for

A width criterion that lists elements from several components, one of them part of the app shell.
