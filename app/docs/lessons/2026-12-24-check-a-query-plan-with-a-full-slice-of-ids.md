---
date: 2026-12-24
spec: "119"
tags: [sqlite, performance, testing]
---

# Lesson: Check a query plan with a full slice of ids

## Context

Spec 119, the price history levels: lookups of catalog entries by slices of 1,000 ids within one collectible type.

## What happened

`Catalog::Entry.where(collectible_type:, id: ids)` reads as a lookup by primary key, and with a few ids SQLite does\nread it that way. With 1,000 ids it takes the index on `collectible_type` instead, so every slice reads the whole\ncatalog of the type. No small example shows it. The branch had the shape twice, and the removal walk of spec 089 has\nit on `main` (#551). `from("catalog_entries NOT INDEXED")` keeps the primary key.

## What to do next time

When a query filters by a broad column and a long list of ids, run `EXPLAIN QUERY PLAN` with a list as long as the\nreal slice, and pin the plan in an example built with that many ids.

## Signals to watch for

A batch lookup with `where(<type or account>: x, id: ids)`; a step whose time grows with the whole table though it\nasks for one slice of it.
