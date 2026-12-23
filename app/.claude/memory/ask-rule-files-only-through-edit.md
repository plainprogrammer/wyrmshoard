---
name: ask-rule-files-only-through-edit
description: A file behind an ask rule (Dockerfile, deploy*.yml, workflows, settings) is changed only with the Edit tool, never a script or Bash, so the maintainer's prompt shows
metadata:
  type: feedback
---

Change a file behind an `ask` rule only with the Edit tool, and only to the diff the coordinator approved; a Python or shell write skips the prompt.

**Why:** in #508 a review-fix script also reworded the approved `Dockerfile` comment; it was caught and restored with `git checkout`, and the coordinator ruled on 2026-12-23 that it must not recur.

**How to apply:** keep scripted edits to files with no `ask` rule; for the others use Edit, and re-run `git diff <file>` against the approved text before committing. See [[auto-mode-refusal-is-not-an-ask-rule]].
