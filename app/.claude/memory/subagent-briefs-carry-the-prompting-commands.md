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

**Add to every list:** never set or unset `core.hooksPath`, and to read it run `git config --get core.hooksPath` with no
other argument. Until 2026-12-27 any git command naming it asked, and two workers' subagents stalled (coordinator,
2026-12-25); now a set, an unset or more words after `hooksPath` asks (`git grep hooksPath -- docs` does). Outside auto
mode Claude Code itself also asks for `git config core.hooksPath` without `--get`. The hooks are in `.claude/hooks` and
the repository's hook scripts: read them with the Read tool.

**Add too:** never run `rm -rf`, even on a scratch folder that may not exist; a deny rule refuses it (spec 140).

**Then check on it:** after about 20 minutes, look at `git status` for a background implementer's files. Spec 140's first
implementer sat overnight, about 16 hours, with nothing written, most likely at a prompt (2026-12-25).

Related: [[orca-coordinator-loop]].
