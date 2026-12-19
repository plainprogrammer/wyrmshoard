---
name: hold-worker-asks-before-maintainer-dialogs
description: As an Orca coordinator, reply to a worker's pending ask (a holding reply at least) before opening a question dialog with the maintainer; a long dialog lets Orca tell the worker to decide alone
metadata:
  type: feedback
---

While the coordinator waits on a maintainer question dialog, its turn is blocked, and Orca answers a worker's open `ask` for it: "Your coordinator stopped without answering your question … Decide it yourself." A reply sent later fails with `dispatch_inactive`.

Seen in run_5ab40ba89c65 (2026-12-18/19): a 44-minute dialog let the #515 worker execute before its Gate A ruling, and an 8-hour one let it PATCH spec 100 AC-2.3 itself, against the maintainer's later ruling (fixed afterwards by #525).

**Why:** the gates exist so the worker doesn't rule on scope; an unanswered ask silently hands the ruling back to it.

**How to apply:** before an AskUserQuestion that relays a worker's question, `orca orchestration reply --id <msg>` with a holding answer ("taking this to the maintainer; keep to what doesn't depend on it, don't decide it yourself"), then send the ruling with `orchestration send --to dispatch:<id>`. Keep relayed questions short so the maintainer can answer quickly.

Related: [[orca-coordinator-loop]], [[orca-supervised-stages]].
