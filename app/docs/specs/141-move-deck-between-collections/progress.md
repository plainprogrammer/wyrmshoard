# SDD progress — spec: docs/specs/141-move-deck-between-collections/
Phase: specify — started — 2026-12-25
Ruling: Routed architectural, specify without brainstorm — spec 113 already ruled the action, pages and words — a gap in them shows at Gate A
Ruling: Moved rows are made again (spec decision 8), not re-pointed — stale requests and stored ids find nothing through the existing foreign keys — old deck addresses 404
Ruling: Spec review, two read-only Fable rounds (1 blocking, 7 major; then 0 blocking, 2 major), all taken, round-two fixes and the spec 139 alignment unreviewed — the two-round cap — a mistake there surfaces at the plan review
Ruling: Gate A approved by the coordinator under the maintainer's delegation — new address, move-time rows, the two added sentences and any member taking a household deck stand, veto before merge — list them in the PR body
Ruling: Racing writes split at Gate A — the lot edit is spec 139's (a one-lot move exposes it); proxy add, number entry add and scanner Set stay here (only a deck move takes away a zone) — if 139 merges without its fix, ask
Phase: specify — complete — 2026-12-25
Handoff: none — done: spec 141 approved at Gate A, nothing pushed — next: wait for the coordinator to say spec 139 merged, then merge main, re-check Consumed from spec 139, sdd-plan (Gate B) — open: C7
Ruling: Spec 142's worker says (2026-12-25) its borrowing (ADR 0039) lets a member's own deck hold borrowed copies and a deck move must refuse such a deck; 141 is expected to merge first, so 142 adds that refusal — note it in spec 141 as what spec 142 adds, at the re-check after spec 139 merges — if 142 merges first, ask the coordinator
Ruling: The coordinator says (2026-12-25) spec 139 is at 0.3.5: `Lot#revise!(attributes, shown_quantity:, shown_location:)`, both optional, refuses an edit whose shown quantity or place is no longer true and re-reads the lot through the account inside its write (404 if gone); lot removal and bulk-removal Undo re-read too; the crossing takes the write lock as its first statement — re-check Consumed from spec 139 (C7 among them) against what merges — no change to spec 141 until then
Ruling: Spec 141 v1.0.1 (PATCH): checked against spec 139 as merged (#587, main 4d06908b) — C4 corrected, C7 met, what spec 142 adds noted — no criterion changed
Handoff: none — done: main merged, spec 141 v1.0.1, nothing pushed — next: sdd-plan, Fable plan review (at most 2 rounds), Gate B — open: none
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — the tasks run in order on shared specs and one test database; sonnet implementers take T0+T1, T2, T3+T4 — a slower build if wrong
Ruling: Every subagent dispatch carries the brief's prompt-command list, and never a command with hooksPath in it, even a read (coordinator, 2026-12-25) — read the hooks with the Read tool — a subagent stalls at a prompt nobody sees
Ruling: Plan review, two Fable rounds (round 1: 3 major, 7 minor; round 2: 1 blocking, 1 minor), all taken; the round-two fixes are unreviewed — the two-round cap — a mistake there surfaces in T2's crawl specs
Handoff: none — done: plan committed and reviewed, nothing pushed — next: wait for Gate B, then T0+T1, T2, T3+T4 on sonnet implementers — open: Gate B
Ruling: Gate B approved by the coordinator under the maintainer's delegation, 2026-12-25 — keep the BulkSelection#mark! fix in its own commit, test first from a lot removal; show drawn_for_forms_spec passing twice in a row in T2 — merge main after spec 140 (141 merges second)
Ruling: Implementers are sonnet subagents in this worktree, batches T0+T1, T2, T3+T4 (the brief over the skill's Native mode), each batch's diff checked here — one test database — a slower build if wrong
Phase: execute — started — 2026-12-25
Ruling: No baseline run — the branch differs from main 4d06908b in documents only, and main's App and Root workflows passed at that SHA — a broken baseline would show in the first batch's targeted runs
