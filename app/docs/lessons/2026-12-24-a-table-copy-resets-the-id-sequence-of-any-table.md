---
date: 2026-12-24
spec: "118"
tags: [migrations, sqlite, upgrade]
---

# Lesson: a SQLite table copy resets the id sequence, also of a table nothing references

## Context

Spec 118 (#494) added two columns, a foreign key and a check to `number_entry_lines`, a table of working state that no other table references.

## What happened

`add_reference` with a foreign key and `add_check_constraint` copy the table in SQLite. The migration's comment called the copy safe because nothing references the table, which holds for the rows but not for `sqlite_sequence`: it falls to the highest id still present. Number entry names a line by id in its Undo address, so a tab left open across the upgrade could take back a newer line that was given a deleted line's id. The spec review, the plan review and both implementers passed it; the final code review caught it, while the migration could still be edited.

[The earlier lesson on copying a referenced table](2026-11-13-a-table-copy-of-a-referenced-table.md) restores the sequence among other things, but its signals name only referenced tables.

## What to do next time

- When a migration copies a table whose ids leave the database (in a URL, a form, an export or a job argument), read `main.sqlite_sequence` before and restore it after, in both directions.
- Prove it in the migration's spec: delete the newest row, go down and up, and expect the next id above the deleted one; cover a table left empty.

## Signals to watch for

- A migration with `add_reference` with a foreign key, `add_foreign_key`, `add_check_constraint`, `change_column_null` or `remove_column` on any table.
- A migration comment that calls a table copy safe because nothing references the table.
