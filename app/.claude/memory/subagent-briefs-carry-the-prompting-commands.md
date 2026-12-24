---
name: subagent-briefs-carry-the-prompting-commands
description: A subagent doesn't see the run's brief — put its list of commands that stop at a permission prompt into every dispatch that may run commands
metadata:
  type: feedback
---

A subagent gets only its dispatch. A worker's brief lists the commands that stop at a permission prompt, and a dispatch
that leaves the list out invites the implementer to run one and stall the session unseen.

**Why:** spec 112's first implementer dispatch listed the off-limits files and test runs but not the prompting commands.
It ran a `bin/rails runner` check in the production environment, which waited about 49 minutes at the prompt
(2026-12-24).

**How to apply:** copy the brief's list into each dispatch, with "don't rephrase one to get past it", and say how to prove
the same thing without it (a spec that boots a child process for a production boot).

Related: [[orca-coordinator-loop]].
