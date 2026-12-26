---
date: 2026-12-25
spec: "141"
tags: [concurrency, sqlite, foreign-keys, planning]
---

# Lesson: a new way to remove rows trips every writer that read their ids first

## Context

Spec 141 (moving a whole deck into the other collection): the deck's rows are made again in the destination and the
source's are deleted, so a zone, its lots and its proxies can now vanish under another request.

## What happened

The spec and its two review rounds listed three writes that would answer 500 when their zone went between their read and
their write: adding a proxy, number entry's add and the scanner's Set. The plan review found a fourth nobody had listed:
`BulkSelection#mark!` inserted marks for lot ids read before its transaction. It didn't need a deck move at all: a plain
lot removal in that gap was already a 500 on `main`.

## What to do next time

When a feature removes rows, or removes them a new way, don't start from the spec's list of pages. Search for every
insert and update that writes a foreign key to those tables, and for each ask where the id was read: before the write's
own transaction, the row can be gone. Re-read inside the transaction, or answer the foreign key error.

## Signals to watch for

An `insert_all` of ids a controller or a caller handed over; a `transaction do` that starts after a `pluck`; a
`delete_all`, move or merge added to a table that other tables point at.
