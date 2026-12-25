---
date: 2026-12-24
spec: "123"
tags: [multi-tenancy, merge, parallel-work, current-attributes]
---

# Lesson: re-read every reader of a global whose meaning changed, after each sibling merge

## Context

Spec 123 (a household's shared collection, #384) made `Current.account` the working collection instead of the signed-in
user's own account. Spec 122 (leaving and removal, #382) was built in parallel and merged first.

## What happened

The branch had gone through its own readers of `Current.account`. The merge then brought spec 122's leave page, which
read `Current.account.copies_count` to mean "your own copies". It now counted whichever collection the session worked in,
so a member working in the household collection was told they would keep the household's copies. It merged without a
conflict on that line and no test failed: every test of either branch ran with the two meanings being the same account.

## What to do next time

When a change alters what a global or a shared accessor means, after each merge of `main` grep the merged-in code for
that accessor and decide for each reader which meaning it wanted. Write an example in which the two meanings differ for
any reader that wanted the old one.

## Signals to watch for

A branch redefines `Current.*`, an association or a helper that other code calls; a sibling branch in the same area
merges; the merge is clean and the suite is green.
