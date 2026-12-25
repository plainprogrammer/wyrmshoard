---
date: 2026-12-25
spec: "142"
tags: [migrations, testing, upgrade]
---

# Lesson: A migration that rebuilds `locations` has followers its own spec doesn't show

## Context

Spec 142's migration widens two checks of `locations`, which makes SQLite copy the table, and adds `loans`.

## What happened

Two things outside the new migration's own spec had to follow it: the older migration spec that reverses its way past it (`spec/migrations/add_decks_spec.rb` now reverses `AddLoans` first), and the upgrade proof's seed (`script/upgrade/seeds/next.rb` needed a row of the new table). And a migration spec that failed half way left the shared test database half reversed, which the next examples read as a broken schema.

## What to do next time

With a migration that rebuilds a table or adds one that points at it, look at the earlier migration specs and at the upgrade seed for the next release in the same task. When a migration spec fails half way, re-run the migration's `up` in the test database before reading any other failure.

## Signals to watch for

A `disable_ddl_transaction!` migration; a new table with a foreign key to `locations` or `lots`; failures in unrelated examples right after a migration spec failed.
