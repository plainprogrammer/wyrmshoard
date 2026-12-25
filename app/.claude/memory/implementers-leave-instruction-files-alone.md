---
name: implementers-leave-instruction-files-alone
description: An implementer subagent declines to edit CLAUDE.md or .claude/rules on a plan's say-so; the supervising session makes those edits itself
metadata:
  type: feedback
---

An implementer subagent may decline a planned edit to `app/CLAUDE.md` or `.claude/rules/`, treating it as needing the user. Keep those edits in the supervising session.

**Why:** in spec 130 (2026-12-25) the docs task came back with both edits undone and left as a patch file, so the task was only partly done.

**How to apply:** leave instruction files out of an implementer's task brief and make those edits in the supervising session, from the approved plan. See [[batch-plan-tasks-per-implementer]].
