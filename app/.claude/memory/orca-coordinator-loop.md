---
name: orca-coordinator-loop
description: Coordinating Orca workers — they block silently at Claude Code permission prompts (git push, rails runner), so read their terminals after each empty inbox wait; inbox batches can be heartbeats only; resume a released worker with `claude --continue` in its setup shell
metadata:
  type: reference
---

Seen while coordinating issues #38, #59 and #78 as supervised Orca workers on 2026-10-14.

- **Workers stall at permission prompts.** Rules such as `Bash(git push *)` and `Bash(bin/rails runner *)` ask for confirmation even with bypass permissions on. Nothing reaches the orchestration inbox while a worker waits, and `worker-list` shows it `stale` / `unverifiable`. Three workers sat for about an hour before I looked.
- **So:** keep inbox waits to 5–10 minutes (`check --wait --timeout-ms 600000`, `run_in_background`). After each wait that brings no question, read each worker's screen: `orca terminal read --terminal <agent handle> --json`, text in `result.terminal.tail`, and look for "Do you want to proceed?". Accept only an action the maintainer has approved, or when they've said I may answer prompts: `orca terminal send --terminal <handle> --text "1"` (option 1 is "Yes", not "always allow"). A push first runs the pre-push `bin/ci` hook (about 5 minutes), so its prompt appears late.
- **Some prompts only a person in the terminal can answer** (seen 2026-12-18/19 for edits under `.github/workflows/` and of `.claude/settings*.json`): Orca escalates "Worker is waiting for permission", then "Worker approval closed … a person must answer it in the worker's terminal". Before telling the maintainer which option to pick, read the screen (`result.terminal.tail`) and check the edit matches the approved diff; when the prompt says the diff "doesn't show all of what this edit changes", read the worktree's `git diff` of that file after it is answered. Tell the maintainer option 1 ("Yes"), never 2 ("always allow"), so the next edit of a guarded file still asks.
- **Inbox batches can hold only heartbeats and setup notices.** Acknowledge them (`check --ack <deliveryId>`) and wait again. Parse with `json.JSONDecoder().raw_decode`, since the output file holds keepalive lines and the result.
- **Approvals with findings:** send long findings with `orchestration send --to dispatch:<id> --body "$(cat <file>)"` and reply to the `ask` pointing at that message.
- **After `worker_done`:** `worker-release` closes the agent terminal (the worktree stays). A worker whose resource is user-owned reports `retained` instead.
- **A later task for a released worker** (a session wrap): its setup shell terminal is still open in the worktree. `orca terminal send --text "claude --continue --model claude-opus-5-5" --enter` resumes its session with full context, then paste the task.

- **The memory-file hook reads the main checkout.** After a Write to a memory file in another worktree, the PostToolUse hook checked `/home/james/orca/projects/Collector/.claude/memory/MEMORY.md`, not the edited worktree's. With the main checkout behind (2026-10-15), it reported "slug … not found in MEMORY.md" for an entry the branch's index had. Check the index in the worktree you edit (`grep -c <slug>.md <worktree>/.claude/memory/MEMORY.md`), and say a mismatch is a false positive rather than adding a duplicate line.

Related: [[orca-supervised-stages]], [[background-servers-via-task]], [[worktree-cleanup]].
