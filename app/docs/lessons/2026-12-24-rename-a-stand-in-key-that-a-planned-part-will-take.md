---
date: 2026-12-24
spec: "125"
tags: [testing, extension-points]
---

# Lesson: A test stand-in named after a planned part replaces it once it lands

## Context

Adding the `wished` part to `Prices::TrackedPrintings::PARTS` (spec 125).

## What happened

Spec 119 proved the list open to a second part with two examples that stubbed `PARTS.merge(wished: ...)`, `wished` being
the part it expected next. Once the real part exists, that merge replaces it. Both examples would still have passed
while no longer showing that a further part can be added. The spec review found it.

## What to do next time

When adding an entry to a named set, search the specs for its key first, and give any stand-in a key that no planned
feature will take.

## Signals to watch for

A spec that stubs a registry or a list of parts with the name of a feature still to be built.
