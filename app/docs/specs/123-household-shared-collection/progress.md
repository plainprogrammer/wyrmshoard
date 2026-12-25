# SDD progress — spec: docs/specs/123-household-shared-collection/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — every wave's tasks share controllers, views and one test database, so sonnet implementers take consecutive tasks in turn — slower than parallel if a wave turns out disjoint
Ruling: Plan review — two read-only Fable rounds, round 1 1 blocking 6 major 14 minor, round 2 0 blocking 2 major 4 minor, all applied; round 2 fixes not re-reviewed — a task whose gate fails when its turn comes
Phase: plan — complete — 2026-12-24
Ruling: Gate B — approved by the coordinator under the maintainer's delegation (2026-12-24); T4, T6 and T11 run last among what their dependencies allow; no push before the rulings on Q2 to Q6; tell the coordinator if changed lines outside docs and specs pass 3,000 — a different ruling changes those three tasks
Ruling: Task order T0, T1, T2, T3, T5, T7, T8, T9, T10, T4, T6, T11, T12, T14, T13 — Gate B's condition; none of T5 to T10 consumes what T4, T6 or T11 produce — a task found to need one of them moves it earlier
Ruling: Implementer subagents on sonnet take consecutive tasks in turn, in this worktree — the coordinator's brief asks for them, and overrides the Native mode's own-session rule — one extra handoff per batch
Phase: execute — started — 2026-12-24
