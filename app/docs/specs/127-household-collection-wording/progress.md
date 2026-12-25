# SDD progress — spec: docs/specs/127-household-collection-wording/
Phase: specify — started — 2026-12-25
Ruling: Gate A approved by the coordinator under delegation (2026-12-25, msg_0b700bac7cac): the scanner keeps its two running lines, the import and currency lines are worded their own way, the price labels stay — recorded in the spec's Gate A rulings — the maintainer may veto before the merge
Phase: specify — complete — 2026-12-25
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — the tasks share one test database and several files, so sonnet implementers take consecutive tasks one batch at a time — a slower build than parallel waves
Phase: plan — complete — 2026-12-25
Ruling: Gate B approved by the coordinator under delegation (2026-12-25, msg_6b3b392bb3f1), the round-2 plan fixes read by the coordinator — build with one sonnet implementer at a time — the maintainer may veto before the merge
Phase: execute — started — 2026-12-25
Task T0: complete — commits f41a1118..8c216d83 — tests: helper, standing checks and drawn-for specs 52 examples, 0 failures
Task T1: complete — commits 8c216d83..f7bdf422 — tests: request and helper specs 578 examples, 0 failures; system specs 48, 0
Task T2: complete — commits f7bdf422..f53261a0 — tests: request, model and helper specs 566 examples, 0 failures; system specs 63, 0
Task T3: complete — commits f53261a0..904db359 — tests: request, model, helper and core specs 625 examples, 1 failure fixed and rerun 37, 0; system specs 39, 0
Task T4: complete — commits 904db359..7153b3c7 — tests: import, currency and standing-check specs 498 examples, 0 failures
Task T5: complete — commits 7153b3c7..786aebee — tests: bin/ci fast 6524 examples, 0 failures, 1 pending; bin/ci checks exit 0
Task T6: complete — commits 786aebee..6075a6cb — tests: none (documents, read)
Task T7: complete — commits 6075a6cb..5fd586f4 — tests: phone spec 1 example, 0 failures; bin/ci fast 6524 examples, 0 failures, 1 pending; bin/ci checks exit 0
Phase: execute — complete — 2026-12-25
Phase: review — complete — 2026-12-25
Finding: final review on opus SPEC-ALIGNED, 0 blocking, 1 major and 5 minor, all fixed in d1a5a5d0 and aaec7267 — noted
Phase: review — complete — 2026-12-25
Handoff: review — done: built, reviewed and fixed, lessons saved, all local — next: distil, merge origin/main, one push, draft PR, CI, ready; after the merge retire spec 127's plan and fill its pull request number into the area docs' distillation logs — open: Gate A rulings 1 to 3 for the maintainer
