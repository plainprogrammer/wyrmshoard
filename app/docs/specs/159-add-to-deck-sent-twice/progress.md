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
