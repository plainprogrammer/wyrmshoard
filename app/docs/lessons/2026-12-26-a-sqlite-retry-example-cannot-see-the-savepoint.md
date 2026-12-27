---
date: 2026-12-26
spec: "165"
tags: [sqlite, savepoint, testing]
---

# Lesson: A retry example on SQLite can't see the savepoint

## Context

Spec 165 put `Deck::Proxy.add!`, which retries once after `ActiveRecord::RecordNotUnique`, inside the form's own transaction.

## What happened

An example that makes the first read miss the row, so the insert hits the unique index, passed inside the outer transaction and was first described as showing that `add!`'s `requires_new: true` savepoint takes the failed insert. It can't show that: on SQLite a failed unique insert undoes only its own statement, so the retry merges with or without the savepoint. The implementation review caught the claim.

## What to do next time

Say such an example shows that the retry works inside the transaction, and nothing about the savepoint. To hold the savepoint itself, assert it directly, or use a failure that leaves earlier statements of the block to be undone.

## Signals to watch for

A test comment or a review claiming an example proves a savepoint, on a path whose only failing statement is a single insert.
