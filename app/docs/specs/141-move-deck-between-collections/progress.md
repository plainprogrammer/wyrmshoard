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
Task T0: complete — commits a7d7f66..debade8 — tests: crossing and deck_core specs 19 examples, 0 failures (at T1's head)
Task T1: complete — commits debade8..e1d2913 — tests: crossing and deck_core specs 19 examples, 0 failures
Task T2: complete — commits e1d2913..fcb773c — tests: run list 220 examples, 0 failures; drawn_for_forms_spec passed twice in a row (implementer's runs)
Task T3: complete — commits fcb773c..23644c8 — tests: 195 examples, 0 failures at T4's head (implementer's run); bulk ticks reproduced as a 500 from a plain lot removal first, fixed in its own commit 6f59bbd
Task T4: complete — commits 23644c8..e5bb420 — tests: 195 examples, 0 failures (implementer's run)
Finding: Add to deck as a proxy racing a move answers 422 'isn't of the deck's collectible' (writes nothing, as for a removed deck today, AC-4.8 allows it) — noted
Finding: number entry's 422 may draw no Location field, so no sentence, when the only location has gone (pre-existing for a removed location) — noted
Phase: execute — complete — 2026-12-25
Ruling: The final review is recorded in verification.md under Implementation review, with no evidence.md or coverage gate, as spec 139's was — the project's rule and the brief name that place and no coverage command is declared — branch coverage is unmeasured
Phase: review — started — 2026-12-25
Ruling: The one fix pass takes review minors 3 to 8 (comments, index row, test gaps), against the skill's rule that minors are deferred, as spec 139 did — they change no behaviour and two are project-rule breaks — a small widening of the diff
Finding: Add to deck as a proxy racing a move answers 422 with a wrong fragment (review minor 2; deck/addition.rb; AC-4.8 allows it) — deferred
Fix: M3 — stale header comments, BATCH's value, the index row's plan column (901f43e) — 35 examples, 0 failures
Fix: M4 — test gaps: batching past one slice (seen to fail with the slicing broken), rich round trip, zone-filter Select all, Add a new copy race (901f43e) — 35 examples, 0 failures
Finding: number entry's 422 shows no sentence when the only location has gone, review minor 1 (the spec allows it, the same for a removed location; _line_form.html.erb:36), owed its own issue — deferred
Finding: Add to deck as a proxy racing a move answers 422 with a wrong fragment, review minor 2 (deck/addition.rb; AC-4.8 allows it) — deferred
Phase: review — complete — 2026-12-25 — evidence FAIL
Ruling: Spec 141 merges first; the slot is granted at main 4d06908b (coordinator, 2026-12-25) — spec 140 is stopped — spec 140 merges main after this branch
Handoff: execute — done: T0-T4, final review and fix pass, distill, wrap — next: merge-ready checks, one send to origin, draft PR, CI, ready, assign — open: two deferred review minors, to file as issues after the PR opens
