---
date: 2026-12-26
spec: "162"
tags: [migrations, testing]
---

# Lesson: A column added to an old table breaks the older migration spec that rebuilds it

## Context

Spec 162 added `households.plan_key` with a plain `add_column`, with its own migration spec.

## What happened

`spec/migrations/create_households_and_memberships_spec.rb` takes the household migrations down and up again. It would have
dropped `households` and re-made it from the 2026-11 migration, without the new column, while the new version stayed
recorded as applied, so the Migrator would not add it back. Its column list would also have failed. The test database would
have stayed without the column for every later example in that process. The plan review found it; the plan had missed it.

## What to do next time

When adding a column, grep `spec/migrations` for a spec that goes down past the table's create migration. Add the new
version to its `versions` list, the column to any column list it states, and `reset_column_information` to its `around`.
Run all of `spec/migrations` in the same task, not only the new spec.

## Signals to watch for

A new migration on `households`, `memberships`, `accounts` or `users`; a migration spec with a hand-kept `versions` list;
"no such column" in unrelated examples after a migration spec ran.
