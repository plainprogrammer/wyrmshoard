---
date: 2026-12-24
spec: "124"
tags: [performance, prices]
---

# Lesson: Seed the fan-out when timing a limit on rows

## Context

Spec 124's Market price sort, which reads the price of every kept wish and is limited to 1,200 wishes.

## What happened

At the limit the order took 3.3 s against 0.33 s for the Name order. An any-printing wish reads a price for every printing of
its card, so 1,200 wishes of cards with 50 printings each read 60,000 printings. At 120 wishes it took 0.36 s, which showed
none of it.

## What to do next time

When a limit bounds rows that each fan out, time it at the limit with the fan-out seeded, and say which case the figure is.

## Signals to watch for

A limit counted in one unit and a read that grows in another.
