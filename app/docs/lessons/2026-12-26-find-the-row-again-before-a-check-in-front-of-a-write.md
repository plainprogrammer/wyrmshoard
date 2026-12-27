---
date: 2026-12-26
spec: "165"
tags: [transactions, not-found, sent-twice]
---

# Lesson: Find the row again before a check in front of a write

## Context

Spec 165 (the deck page's Add proxy sent twice, #613): a check of how many proxies the zone holds was put in front of `Deck::Proxy.add!`, inside one transaction.

## What happened

A zone removed between the request's lookup and the write was already a 404, but only because the foreign key refused the write. A check placed before the write reads a removed zone's rows as a count of 0, so a send that showed a count above 0 would answer 422 "This proxy changed" for a page that no longer exists. The write now finds the zone again inside its transaction. The two examples that remove or move the deck failed when that line was taken out; the older mid-request examples send no count, so they pass either way.

## What to do next time

When a check goes in front of a write that relies on the database to refuse a vanished record, find the record again at the start of the same transaction, and write the 404 example with the value the check judges actually sent.

## Signals to watch for

A `rescue_from ActiveRecord::InvalidForeignKey` beside a write that is gaining a count, quantity or version check.
