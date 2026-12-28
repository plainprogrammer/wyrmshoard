---
date: 2026-12-27
spec: "173"
tags: [undo, forms, stale-pages]
---

# Lesson: a count that restarts is not an identity

## Context

Spec 173, build mode: the "Undo" of a deck's last action. The page's form has to say which action it means, so that a
second send or an older page does no harm.

## What happened

The first Undo sent the sitting's action number and compared it. "Done" removes the sitting, and the next sitting counts
from the start again, so an Undo left on an older page named a newer action and undid it. The request specs covered a
second send and an older action of the same sitting, and both passed. The implementation review found it.

## What to do next time

When a form names "the latest thing" by a count, send the id of the record holding the count with it (Rails' SQLite ids
are not used twice), as `Deck::BuildSitting#undo_mark` does.

## Signals to watch for

A counter column on a row that some button destroys, and a stale-form check that compares only that counter. Test a send
drawn before the record was removed and made again.
