---
date: 2026-12-25
spec: "139"
tags: [sqlite, concurrency, testing]
---

# Lesson: a SQLite lock test can be unable to fail

## Context

Spec 139: proving that `Household::Crossing.write` holds the write lock inside a caller's deferred transaction, with a second connection.

## What happened

The planned examples could not fail. Lazy `let`s created the household inside the outer deferred transaction, so its own inserts took the lock. The stale-snapshot example then had the second connection run `UPDATE households SET name = name`, which leaves the bytes the same, writes no page and leaves the first snapshot current. Plan review found both, the second only in its second round.

## What to do next time

Create every record before the outer transaction opens, let that transaction only read, and have the second connection change a value. Run the examples against the code without the lock and keep the failure messages.

## Signals to watch for

`transaction(joinable: false)` in a spec, `let` referenced inside it, a no-op UPDATE used to move a snapshot, a concurrency example that has never been seen red.
