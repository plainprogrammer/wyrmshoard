---
date: 2026-12-26
spec: "159"
tags: [testing, concurrency, race]
---

# Lesson: a race example hooked on a helper moves when the helper moves

## Context

Spec 159 made Add to deck read the typed proxy number inside its write, after the check of what the page showed.

## What happened

The race examples of issue #590 run a deck's removal "just before the step that writes", and for Add to deck's proxy they found that step by hooking `Deck::Proxy.parse_quantity`, which then ran just before the transaction. Once the reading moved inside the write, the hook fired in the middle of the write and both examples failed. The behaviour they pin had not changed.

## What to do next time

Hook the call that opens the write (`Lot.transaction`, `Household::Crossing.write`, `Deck::Proxy.transaction`), never a helper that happens to run before it. After moving a hook, take the guard out and see the example fail.

## Signals to watch for

A race example that stubs a parser or a form object to choose its moment; a parse, lookup or judgement moving into or out of a transaction.
