---
date: 2026-12-26
spec: "164"
tags: [css, responsive, review, testing]
---

# Lesson: look for every action on both sides of each breakpoint

## Context

Spec 164 drew build mode's Add cards with two ways in: "Add cards" in the foot bar on a phone, and a search field at the end of each zone from 640px.

## What happened

- The foot bar's line was hidden from 640px, a media query. The zone's field was shown from a 992px container, a container query. Between a 640px viewport and about 1072px there was no way into Add cards at all.
- The plan wrote the gap, the plan review passed it, and the examples ran at 360 and 1280px, which each have one of the two controls. The implementation review found it by reading.
- A 992px container is a viewport of about 1072px in the app, so the two kinds of query do not meet where their numbers suggest.

## What to do next time

When a control is hidden at one width and its stand-in shown at another, write an example that counts the ways to the action at each side of every breakpoint involved (here 360, 640, 1071 and 1072px), not at one phone width and one desktop width.

## Signals to watch for

A `display:none` in a `@media` block whose replacement is inside an `@container` block, or the other way round.
