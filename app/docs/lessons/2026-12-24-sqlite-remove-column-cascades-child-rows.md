---
date: 2026-12-24
spec: "122"
tags: [sqlite, migrations, foreign-keys]
---

# Lesson: On SQLite, `remove_column` on a parent table can delete every child row

## Context

Spec 122 added one nullable column, `users.removed_from_household`, and its migration had to reverse safely.

## What happened

Rails removes a column on SQLite by copying the table: create a new one, copy the rows, drop the old one, rename. Inside a
migration's transaction `PRAGMA foreign_keys` can't be switched off, so dropping the old `users` table ran the
`ON DELETE CASCADE` of `memberships.user_id`, and every membership went with it. Nothing failed: the reverse step
succeeded and the rows were gone. Spec 049 met the same thing with `sessions`, whose dependants cascade.

## What to do next time

Reverse an added column with SQLite's own `execute "ALTER TABLE <table> DROP COLUMN <column>"`, not `remove_column`,
and prove it in a committed migration spec that migrates down with rows in every child table.

## Signals to watch for

A migration that removes or changes a column of a table that other tables reference with `ON DELETE CASCADE`
(`users`, `accounts`, `sessions`).
