# SDD progress — spec: docs/specs/116-wishes-in-export-import/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — tasks run in sequence on one shared test database, given to sonnet implementer subagents in batches of 2-4 as the maintainer's brief rules — cost if wrong: slower than parallel worktrees for T1 and T3 only
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Ruling: Execution follows the maintainer's brief — sonnet implementer subagents in this worktree, batches of 2-4 tasks, one at a time, the controller checking each batch's diff; this outranks the skill's Native mode — cost if wrong: none, the plan's order is unchanged
Ruling: Baseline is the export and import spec files, not the full suite — the branch is main plus documents, a full run needs a system slot and load is over 60 — cost if wrong: a pre-existing failure elsewhere shows only at the final bin/ci
