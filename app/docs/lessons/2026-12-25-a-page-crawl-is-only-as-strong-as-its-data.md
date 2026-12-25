---
date: 2026-12-25
spec: "127"
tags: [testing, request-specs]
---

# Lesson: a check that crawls pages is only as strong as the data it draws

## Context

Spec 127 (the household collection's wording): a standing request spec opens every page of a collection and fails on
"you", "your", "yours" or "my" outside an allowed list.

## What happened

The sweep passed while its data drew no market price, no empty scanner sitting, no changed number-entry line or scanner
entry and no empty state, so a new sentence in any of them would have passed. The final review found it. A market price
needs a finished `PriceRefreshRun` beside the `CurrentPrice`, or the row reads "No market price".

## What to do next time

For each state a crawl claims to cover, assert that its sentence was drawn, or see the check fail on it once. Read the
templates' branches to list the states; the list of pages is not the list of states.

## Signals to watch for

A check over "every page" whose fixtures are one record of each kind; an allowed list that lacks a sentence the spec says
stays.
