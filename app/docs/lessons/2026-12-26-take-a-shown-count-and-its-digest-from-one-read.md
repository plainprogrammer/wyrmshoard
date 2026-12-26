---
date: 2026-12-26
spec: "140"
tags: [sqlite, concurrency, forms]
---

# Lesson: a count a page shows and the digest it posts come from one read

## Context

Spec 140's move page shows how many copies will move and carries a digest of them, so that a send refuses a selection
that changed (decision 6).

## What happened

The page counted the lots and copies with `count` and `sum`, then plucked the rows for the digest. A GET holds no
transaction, so another member's add between the two reads gave a page that said 2 copies while its digest covered 5,
and the send would have moved all 5. The implementation review found it; an example that adds a lot between the reads
failed first.

## What to do next time

When a page states what an action will do and posts a token that the server checks, derive the statement and the token
from the same rows. A separate cheap count is fine only on the branch that offers no action.

## Signals to watch for

A form object that runs `count` or `sum` and then `pluck` on one relation; a "stale page" guard whose example changes
the data only between the GET and the send, never during the GET.
