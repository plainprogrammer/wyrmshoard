# SDD progress — spec: docs/specs/116-wishes-in-export-import/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — tasks run in sequence on one shared test database, given to sonnet implementer subagents in batches of 2-4 as the maintainer's brief rules — cost if wrong: slower than parallel worktrees for T1 and T3 only
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Ruling: Execution follows the maintainer's brief — sonnet implementer subagents in this worktree, batches of 2-4 tasks, one at a time, the controller checking each batch's diff; this outranks the skill's Native mode — cost if wrong: none, the plan's order is unchanged
Ruling: Baseline is the export and import spec files, not the full suite — the branch is main plus documents, a full run needs a system slot and load is over 60 — cost if wrong: a pre-existing failure elsewhere shows only at the final bin/ci
Task T0: complete — commits aecf56c7..926cf229 — tests: contract fails as expected until T6
Task T1: complete — commits 926cf229..26d43472 — tests: 425 examples, 0 failures (implementer's run)
Task T1b: complete — commits 26d43472..8d684dfe — tests: 52 format specs, 0 failures (implementer's run)
Task T3: complete — commits 8d684dfe..4628acf4 — tests: in the 571-example set (implementer's run)
Task T2: complete — commits 4628acf4..5d38380e — tests: in the 571-example set (implementer's run)
Task T4: complete — commits 5d38380e..29abdce0 — tests: 571 examples, 2 expected failures (T0's contract)
Task T4b: complete — commits 29abdce0..2dfcf3e1 — tests: in the 610-example set (implementer's run)
Task T5: complete — commits 2dfcf3e1..b8877cb6 — tests: in the 610-example set (implementer's run)
Task T6: complete — commits b8877cb6..e89217bc — tests: 610 examples, 0 failures, the T0 contract included (implementer's run)
Task T7: complete — commits e89217bc..73b3ec79 — tests: in the 634-example set (implementer's run)
Task T8: complete — commits 73b3ec79..7dcfcd3e — tests: in the 634-example set (implementer's run)
Task T9: complete — commits 7dcfcd3e..b7356045 — tests: 634 examples, 0 failures; 169 more with the import system specs, 0 failures (implementer's run)
Finding: reverting T8 alone conflicts with T9 so a price ruled out means reverting both and re-applying T9 by hand — noted
Task T10: complete — commits b7356045..4e835e94 — tests: 1 example at small scale, 0 failures; full-size measurement owed (load)
Task T11: complete — commits 4e835e94..bc2607c5 — tests: bin/ci checks passed (implementer's run)
Ruling: T12 skipped — #492 is not on origin/main, so its pull request adds the end_for! line — cost if wrong: an applied import leaves its Undo, found when the two merge
Ruling: the implementation review is recorded in verification.md with no evidence.md or coverage figure — the maintainer's brief names that document and the project declares no coverage command — cost if wrong: an evidence file to write
Ruling: the debug-level SQL log of an imported note is left — production logs no SQL and a saved wish logs it the same way — cost if wrong: a note in a debug log an operator turned on
Finding: version 4 wording and a stale constant in comments and data-portability.md — deferred
Handoff: none — done: T0-T11, review, fixes, main with spec 118 merged, full bin/ci at 547c2138, distillation — next: merge origin/main, push once, draft PR closing #490, CI, ready, assign, worker_done — open: maintainer rulings on Q1 Q2 Q3 Q5 and a push slot
Task T12: complete — commits 42b7a2eb..f882e5c2 — tests: 349 examples, 0 failures, after spec 117 merged
Ruling: Q1 Q2 Q3 Q5 ruled by the maintainer as recommended and recorded in spec 1.0.1 and ADR 0035 — maintainer's answer relayed by the coordinator — cost if wrong: none, the code was already built on them
