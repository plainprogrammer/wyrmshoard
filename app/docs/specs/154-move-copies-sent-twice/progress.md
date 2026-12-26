# SDD progress — spec: docs/specs/154-move-copies-sent-twice/
Phase: specify — started — 2026-12-26
Ruling: Routing bounded, confirmed by the coordinator — mini-spec, test-first execution, no plan, all four pages of issue 594 — a schema or route change stops and goes back to the coordinator
Ruling: Sentence option A ruled by the maintainer, 2026-12-26: no new sentence, the Edit copy and Use my copy ones — the wording is a product choice — another choice changes the one place the pages take them from
Ruling: Spec review round 1, read-only Fable at high effort: 0 blocking, 4 major, 8 minor, all closed in the spec — no second round before Gate A — a fix that introduced an error shows at the implementation review
Phase: specify — complete — 2026-12-26
Ruling: Gate A approved by the coordinator under the maintainer's delegation, spec 154 v1.0.0 — the gate is the coordinator's to give — the maintainer can veto before the merge
Ruling: Baseline and test runs are targeted specs only, no suite — the coordinator holds wider runs while a sibling pushes — a failure already on the base would show only at bin/ci fast or the full run before the push
Phase: execute — started — 2026-12-26
Task 1: complete — commits bb4e14d0..b5004927 — tests: move model, request and neighbouring edit specs, 133 examples, 0 failures
Task 2: complete — commits b5004927..b9994f31 — tests: crossing and neighbouring specs, 233 examples, 0 failures
Task 3: complete — commits b9994f31..bbe50718 — tests: return and neighbouring specs, 201 examples, 0 failures
Phase: review — started — 2026-12-26
Ruling: Fix the review's minors 1 to 5 although the fix-pass rules defer minors — each is a gap in this branch's own tests or documents — a test-and-document commit to revert
