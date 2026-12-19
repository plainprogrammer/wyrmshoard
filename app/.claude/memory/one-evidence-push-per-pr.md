---
name: one-evidence-push-per-pr
description: Recording a PR's green CI run in verification.md is itself a push that costs a full bin/ci slot and another CI round; allow one, linking the previous head's run, and never chase the newest head
metadata:
  type: feedback
---

A worker that records "CI green on <head>" in `verification.md` makes a new head, and on a branch that isn't documentation-only the pre-push hook runs the full `bin/ci` again (a slot) and GitHub runs the whole pipeline again. Spec 099 (#514, PR #524) used three slots this way.

**Why:** each evidence push moves the head, so "green on the newest head" can never be written down; chasing it wastes slots and CI time.

**How to apply:** as coordinator, allow one evidence push that links the green run on the previous head (run ids) and says later heads change the spec folder only; then the worker marks the PR ready once CI is green on that last head, with no further evidence commit.

Related: [[orca-coordinator-loop]], [[draft-pr-on-first-push]].
