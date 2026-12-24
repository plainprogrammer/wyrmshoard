---
date: 2026-12-24
spec: "117"
tags: [active-record, transactions, sqlite]
---

# Lesson: A write that can refuse needs its own savepoint

## Context

Spec 117 (Got it): an Undo that restores a wish, takes copies out of a lot and spends its record, all or nothing.

## What happened

The Undo used a plain `transaction do`. Inside a caller's transaction that joins the caller's, so when a later step refused
and the caller rescued the error, the earlier write (the wish's quantity) stayed. `transaction(requires_new: true)` makes it
a savepoint that rolls back on its own.

## What to do next time

A method that writes more than one row and can raise a refusal a caller may rescue opens `transaction(requires_new: true)`.
Give it an example that calls it inside a transaction, rescues, and checks that nothing changed.

## Signals to watch for

A `rescue` around a model write; a "nothing is written" promise on a method that might be called inside another transaction.
