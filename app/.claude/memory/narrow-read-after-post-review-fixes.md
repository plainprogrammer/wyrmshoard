---
name: narrow-read-after-post-review-fixes
description: when the fix pass after the final review adds behaviour, the same reviewer reads only those commits, and the answer is recorded (spec 139)
metadata:
  type: feedback
---

The final review of spec 139 led the fix pass to add behaviour (a second refusal on the lot edit). The coordinator asked for the same Opus reviewer to read only that commit and the minor fixes, not a new round, and to record its answer under `## Implementation review`.

**Why:** code added after the final review is otherwise merged unread.

**How to apply:** resume the reviewer with the fix commits' SHAs, ask whether each finding is closed and whether anything broke, and record the verdict. See [[rereview-changed-data-loss-steps]] for the same rule on plans.
