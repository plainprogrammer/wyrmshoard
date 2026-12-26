# SDD progress — spec: docs/specs/148-names-of-white-space-only/
Phase: specify — started — 2026-12-26
Ruling: Routing bounded, confirmed by the coordinator — mini-spec, test-first execution, no plan, no ADR, no migration, Opus final review — a migration or a change past one page stops and goes back to the coordinator
Ruling: Spec review round 1, read-only Fable at high effort: 0 blocking, 2 major, 10 minor, all closed — no second round — a fix that introduced an error shows at the implementation review
Ruling: Name rule ruled by the maintainer, 2026-12-26 (option B and the direction controls), places and decks filed as #593 — the rule is a product choice — a different rule changes one definition and its specs
Phase: specify — complete — 2026-12-26
Ruling: Gate A approved by the coordinator under the maintainer's delegation — the gate is the coordinator's to give — the maintainer can veto before the merge
Ruling: Baseline is the four closest name specs, 80 examples green, not the suite — the coordinator holds bin/ci fast and wider while a sibling pushes — a failure already on the base would show only at the full run before the push
Phase: execute — started — 2026-12-26
Task 1: complete — commits 043b4934..61a85112 — tests: model, request and neighbouring household specs, 0 failures
Task 2: complete — commits 61a85112..3a8a2fcc — tests: 96 name examples, 0 failures
Task 3: complete — commits 3a8a2fcc..2e65cebd — tests: 163 name and neighbouring examples, 0 failures
