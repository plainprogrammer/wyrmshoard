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
