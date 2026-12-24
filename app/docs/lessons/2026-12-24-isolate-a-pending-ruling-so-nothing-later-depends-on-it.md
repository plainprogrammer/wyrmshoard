---
date: 2026-12-24
spec: "110"
tags: [process, planning]
---

# Lesson: isolate a pending ruling so nothing later depends on it

## Context

Spec 110's plan was approved and executed while four questions waited on the maintainer, each answer isolated in one task or
task part.

## What happened

The first split put the "You own" rule and the export's coverage row inside held parts. Later tasks needed both: the list
reads the owned counts, and the suite fails a new table with no coverage row. The coordinator then released them one by one.

## What to do next time

When a part waits on a ruling, check that no later task consumes what it produces and that no guard spec goes red without it.
Build the recommended answer behind one class where it can change alone, and hold only what can be added last.

## Signals to watch for

A held part that owns an interface, a table's coverage or a rule that a guard spec reads.
