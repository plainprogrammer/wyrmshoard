---
date: 2026-12-25
spec: "137"
tags: [sqlite, performance]
---

# Lesson: SQLite breaks a cost tie between indexes by the order they were created in

## Context

#570, choosing an index for the lookups of a card's printings.

## What happened

Without `ANALYZE`, which no instance runs, SQLite rates two indexes alike and takes one by creation order. A fresh
install creates the indexes in `db/schema.rb`'s order, an upgraded one in the migrations' order. A three-column candidate
served the type-filtered lookups on a fresh install and sent them to the index on the type on an upgraded one. Measuring
it also misled: each candidate dropped and recreated indexes in the development database, which left the card index the
newest, so a later "today" run showed one-card lookups as fast when no real instance has them so.

## What to do next time

Check a candidate index in both orders, and prefer one that wins by matching more columns over one that ties. After an
experiment that drops or recreates an index, rebuild the table's indexes in a real order before measuring "today".

## Signals to watch for

A plan that differs between two databases with the same schema and no statistics. A plan example that passes or fails
depending on which example ran before it.
