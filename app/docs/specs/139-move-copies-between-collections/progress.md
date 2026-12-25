# SDD progress — spec: docs/specs/139-move-copies-between-collections/
Phase: specify — started — 2026-12-25
Ruling: Routed architectural with ADR 0038 — the first write of two accounts, and three sibling specs build on it — a lighter path would leave them without a contract
Ruling: A crossing page pins its household with a signed stamp compared inside the write (mine, to confirm at Gate A) — a stale page could otherwise send private cards into a household it never named — refusing costs a reload
Ruling: Review round 2 (0 blocking, 2 major, 5 minor) all taken in v0.3.0, unreviewed since the two-round cap is used — both majors were precision fixes to criteria and the spec-support contract — a mistake in them shows as a failing standing check
Phase: specify — complete — 2026-12-25
Phase: plan — started — 2026-12-25
Ruling: Spec 0.3.2 adds decision 10 and Story 6 (from spec 141's review, coordinator's instruction, no review round) — a move races an edit and a removal that read the lot first — copies would be in both collections
Ruling: The edit also refuses a stale shown quantity, past spec 141's re-read fix (mine, to confirm at Gate B) — the form always sends its quantity, so a re-read alone would still put moved copies back — a reload after a real change
Ruling: Execution mode Native — the waves are a chain (contract, crossing, move, page, checks) run by sequential sonnet implementers in batches as the brief asks — a slower run if two waves could have run at once
Ruling: Gate B approved by the coordinator under delegation, 2026-12-25; both decision 10 calls confirmed; the lock test must be seen failing against a crossing without the lock — the round-2 test fix is unreviewed — the lock would go unproved
Phase: plan — complete — 2026-12-25
Phase: execute — started — 2026-12-25
Ruling: Implementers are sonnet general-purpose agents in this worktree, one batch at a time (T0-T2, T3-T4, T5-T6) — the brief asks for batches and the packaged implementer runs the full suite, which needs a slot — a slower build
Ruling: No full-suite baseline before building — origin/main 27cc0a8d is merged and green in CI and this branch holds documents only — a failure already on main would surface at bin/ci fast or the push hook
Task T0: complete — commits a6637b13..a6637b13 — tests: stubs, failing as planned
Task T1: complete — commits 02134452..02134452 — tests: in the 25 examples, 0 failures run; both lock cases seen red without the lock write
Task T2: complete — commits 96062dbb..96062dbb — tests: 25 examples, 0 failures (crossing, lot crossing, core spec)
Task T3: complete — commits 9c5fed33..9c5fed33 — tests: 52 examples, 0 failures (bulk removal and racing specs)
Task T4: complete — commits f3ecac2e..f3ecac2e — tests: 732 examples, 0 failures (request, standing, lot and household specs); 85 helper and proxy examples, 0 failures; yard clean
Task T5: complete — commits 09eb2fc1..09eb2fc1 — tests: 141 examples, 0 failures (crossings and standing request specs)
Task T6: complete — commits d12e250d..d12e250d — tests: spec/system/lot_crossings_spec.rb 1 example, 0 failures
Ruling: households_reads_spec now expects the move on a card page in a household of two — spec 123's guard said the move was still to come and spec 139 AC-1.1 puts it there — a stray move link elsewhere would still fail
Phase: execute — complete — 2026-12-25
Ruling: The final review is recorded in verification.md under Implementation review, with no evidence.md or coverage gate — the project's rule and the brief name that place and no coverage command is declared — branch coverage is unmeasured
Ruling: Review I1 is fixed by also refusing an edit whose shown place is no longer the lot's (spec 0.3.5, pending the coordinator) — a whole-lot move keeps the quantity, so decision 10 claimed more than it did — one more reload after a real move
Ruling: All seven minor findings are taken in the one fix pass — each is small — none
Finding: the edit page shows no sentence for a stale place when no place is left to choose, found by the narrow read after the one fix pass — deferred
Handoff: execute — done: T0-T6, final review and fix pass — next: distill, merge origin/main, push, draft PR, CI, ready — open: #586
