---
date: 2026-12-25
spec: "139"
tags: [concurrency, forms, audit]
---

# Lesson: guard every shown value a new writer can change

## Context

Spec 139 added a write that takes copies out of a collection while other pages of that lot are open. Spec 141's review pointed at the edit and the removal; the coordinator asked for an audit of every write that reads a lot before its own transaction.

## What happened

Re-reading the lot inside the write was not enough for the edit, whose form posts the quantity it showed, so it also refused a stale quantity. The final review then found that a whole-lot Move copies keeps the row and its quantity and changes only the place, which the stale form posted back.

## What to do next time

When a new writer can change a row under an open page, list every write that read the row before its transaction. For a form that posts values back, list each value another writer can change and compare each one inside the write.

## Signals to watch for

A move that updates a row in place; a form with a hidden "shown" value for one column only; an edit form that always sends every field.
