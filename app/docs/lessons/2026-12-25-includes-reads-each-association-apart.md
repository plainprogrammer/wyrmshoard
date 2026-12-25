---
date: 2026-12-25
spec: "131"
tags: [sqlite, active-record, concurrency]
---

# Lesson: `includes` reads each association apart, so a page that needs the record can lose it

## Context

Spec 131 put each user's household on the admin users page, read with `User.includes(membership: :household)`.

## What happened

The implementation review pointed out that `includes` preloads with three SELECTs (users, memberships, households), each
with its own SQLite snapshot. A join or a user's delete that commits between two of them leaves a user with no membership
or household, and the page answers 500. The foreign keys don't help: each read was correct when it ran.

## What to do next time

When a page reads rows that other people's requests delete, and it can't draw a row without its association, read them
joined (`eager_load`), one statement and one snapshot, or draw the missing case.

## Signals to watch for

A list of every user or household; `includes` followed by `record.association.name` with no nil branch; a model that
deletes a parent row when its last child leaves.
