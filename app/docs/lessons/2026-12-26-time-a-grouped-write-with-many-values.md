---
date: 2026-12-26
spec: "140"
tags: [performance, sqlite, testing]
---

# Lesson: time a write that groups rows by a value with many different values

## Context

Spec 140's move of up to 5,000 lots into the other collection, inside the database's one write lock.

## What happened

The first build saved each gaining destination lot with its own `update_all`: 1,250 statements, about half the mover's
processor time under the lock. Grouping the lots by their new total into one statement for each total brought the
timing example from 1,278 statements to 30. The example seeded every merge target with the same quantity, so there was
only one total: the figure was the best case, and a real shared box, with many totals, would have run hundreds of
statements again. The implementation review found it. One `CASE` update for each 1,000 gaining lots does not depend on
the values, and the example now seeds 1 to 50 copies.

## What to do next time

When a write is made cheaper by grouping on a value, seed its timing and its statement-count example with many different
values, and prefer a statement whose count depends on the number of rows alone.

## Signals to watch for

A statement count that drops far more than expected; a factory or seed loop that gives every row the same quantity,
date or state while the code under test groups by it.
