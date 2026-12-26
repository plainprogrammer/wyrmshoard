---
name: commit-in-its-own-call
description: Run `git commit -F <file>` alone — a chained command holding space-dash-n after it (grep -n) is stopped by a permission rule, and the commit with it
metadata:
  type: feedback
---

`git commit -F <file>` goes in its own shell call. When anything chained after it holds a space, a dash and an `n` (for
example `grep -n` or `head -n 5`), a permission rule stops the whole call, so the commit is not made either.

**Why:** the rule guards against `git commit -n`, which skips the hooks, and it reads the whole command text (spec 140,
2026-12-26).

**How to apply:** write the message to a file, commit in one call, and read the log or anything else in the next.

Related: [[precommit-hook-staging]], [[pre-push-hook-trigger-text]].
