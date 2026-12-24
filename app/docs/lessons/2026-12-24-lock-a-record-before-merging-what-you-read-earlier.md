---
date: 2026-12-24
spec: "110"
tags: [concurrency, sqlite, models]
---

# Lesson: lock a record before merging what you read earlier

## Context

Spec 110, the wish list. `Wish#revise!` saves an edit and merges the wish into a matching one.

## What happened

The controller loaded the wish, then `revise!` opened a transaction and worked on that copy. SQLite's write lock serialises the
transactions, not the reads before them, so a second save of the same edit added the quantity again, and `destroy!` of the
already removed row raised nothing. No example caught it: every one ran one request at a time. The final review found it by
reading.

## What to do next time

When a method merges, sums or removes a record it did not read inside its own transaction, make `lock!` the first line in the
transaction, before any attribute is assigned. Prove it with an example that loads the record twice and revises both copies.

## Signals to watch for

A `revise!`, `merge` or `combine` method that takes `self` from a controller's `before_action`, and a `quantity +=`.
