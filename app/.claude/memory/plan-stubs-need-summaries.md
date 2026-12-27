---
name: plan-stubs-need-summaries
description: a plan's code stub needs a summary line on every public method, or bin/ci checks fails on the comment ratchet at execution
metadata:
  type: feedback
---

Code a plan carries for Wave 0 (a stub class the contract tests run against) needs a summary line on every public class,
module and method, not only `@param` and `@return` tags.

**Why:** in spec 163 (2026-12-26) the plan's `Scanner::Languages` gave five methods tags alone. Tags are not a comment to
the ratchet (spec 056), so `bin/ci checks` failed at execution and the implementer added a fourth commit.

**How to apply:** when writing or reviewing a plan, read each stub's comments as `.claude/rules/code-documentation.md`'s
ratchet does: summary text first, then the tags.
