---
date: 2026-12-24
spec: "113"
tags: [design-system, testing]
---

# Lesson: Look at the preview, because passing measures miss rules inherited from a container

## Context

Spec 113, new patterns in `additions.css` with a browser proof.

## What happened

A menu nested in a `c-list` took the list's link colour and underline, and two `c-section`s touched because a section has no spacing of its own. Every written measure passed; both showed at once in the preview.

## What to do next time

Open each new preview and look at it before trusting the proof, then add a failing example for what you saw.

## Signals to watch for

A component placed inside another component's container, or two sections in a row.
