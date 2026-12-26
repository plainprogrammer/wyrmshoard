# SDD progress — spec: docs/specs/159-add-to-deck-sent-twice/
Phase: specify — started — 2026-12-26
Ruling: Routing bounded, confirmed by the coordinator — mini-spec, test-first execution, no plan, all three choices of the form — a schema or route change stops and goes back to the coordinator
Ruling: Proxy guard A and the two existing sentences, ruled by the maintainer on 2026-12-26 — options put by the coordinator, all recommended — another choice changes one hidden field and two constants
Ruling: Spec review round 1, read-only Fable at high effort: 0 blocking, 2 major, 8 minor, all closed in the spec — no second round before Gate A — a fix that introduced an error shows at the implementation review
Phase: specify — complete — 2026-12-26
Ruling: Gate A approved by the coordinator under the maintainer's delegation, spec 159 v1.0.0 — the gate is the coordinator's to give — the maintainer can veto before the merge
Ruling: Baseline and test runs are targeted specs only, no suite — a suite run needs a slot — a failure already on the base would show only at bin/ci fast or the hook's full run
Phase: execute — started — 2026-12-26
Task 1: complete — commits 698fa705..b237eee6 — tests: the new request spec, Add to deck and borrow specs, 86 examples, 0 failures
Task 2: complete — commits b237eee6..12701a3b — tests: sent-twice, Add to deck, borrow and borrowed-lot specs, 116 examples, 0 failures
Task 3: complete — commits 12701a3b..992793d4 — tests: sent-twice, Add to deck, deck models, household and catalog specs, 580 examples, 2 failures from the #590 race hook, moved and mutation-checked, then 40 examples of the two files, 0 failures
Task 4: complete — commits 992793d4..57ded088 — tests: documents, verified by reading; spec/system deck_additions and card_page_decks, 35 examples, 0 failures
Ruling: The implementation review is recorded in verification.md, the project's convention and the run's brief, in place of the skill's evidence.md; no coverage tool is configured, so the reviewer maps branches to tests by hand — spec 154 did the same — no percentage is on record
Phase: review — started — 2026-12-26
Fix: important-1 — the area doc and the spec's Out of Scope no longer say number entry and the scanner add again (spec 1.0.1) — read against NumberEntry.add! and Scanner::Sitting.add!
Fix: minor-1 — the index row names the section written — a document, read
Fix: minor-2 — plain digits, an absent field and the proxy cap have examples — 288 related examples green; a delimited field fails two of them
Fix: minor-3 — both shared sentences say Add to deck uses them — comments, RuboCop clean
Phase: execute — complete — 2026-12-26
Ruling: Phases close on targeted specs, two system files and bin/ci checks — test runs were on hold for a sibling's push, and the push hook runs the full bin/ci — a failure there reopens the work before the pull request
Phase: review — complete — 2026-12-26
Handoff: review — done: spec 159 built, reviewed SPEC-ALIGNED, distilled and frozen, #613 filed, lessons written — next: wait for slot: go and the ruling on the lone proxy radio, merge origin/main, push once, draft PR, CI, ready, worker_done — open: the hook's full bin/ci and GitHub CI are not run yet
