---
date: 2026-12-25
spec: "134"
tags: [sqlite, performance]
---

# Lesson: A scope can take the query plan away from the id index

## Context

#551, the price refresh's removal walk, and the sweep for other lookups of catalog entries with the same shape.

## What happened

A lookup by a card's id reads by `index_catalog_entries_on_catalog_identity_id`. Through `Catalog::Entry.searchable`
it reads by the `(kind, retired_at)` index instead, even for one card, so it reads every searchable printing of the
catalog. Nothing in the call site names either column. The sweep was looking for the type filter's index and found this
only because it ran the plan on the scoped relation (#570, fixed by spec 137, which replaced the index on the card).

## What to do next time

Run `EXPLAIN QUERY PLAN` on the relation with the scopes its call site really uses, not on a bare `where`, and at more
than one list size: the plan can change with the number of ids.

## Signals to watch for

A lookup by a foreign key or by ids through a scope that compares other indexed columns for equality.
