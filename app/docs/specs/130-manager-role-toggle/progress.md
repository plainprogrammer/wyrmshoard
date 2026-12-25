# SDD progress — spec: docs/specs/130-manager-role-toggle/
Phase: specify — started — 2026-12-25
Ruling: Routed architectural with no ADR and P1 to P3 built on the recommendations — the coordinator confirmed the routing and put P1 to P3 to the maintainer — a different ruling changes one plan task
Phase: specify — complete — 2026-12-25
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — the tasks run in sequence on one test database, in batches given to implementer subagents as the coordinator's brief says — a slower run if two tasks could have run apart
Phase: plan — complete — 2026-12-25
Ruling: Baseline is the targeted specs of the areas the plan touches, not the whole suite — the branch is main at eb36d0e5 plus documents, sibling runs hold the load near 35, and the whole suite needs a slot — a failure elsewhere would show first in the integration wave
Phase: execute — started — 2026-12-25
Ruling: P1 to P3 ruled by the maintainer as recommended, 2026-12-25, relayed by the coordinator — nothing in the plan changes and the push waits only on a slot — none
Task T0: complete — commits ba70cfbb..ba70cfbb — tests: roles_spec contract cases red then green
Task T1: complete — commits ff2808d4..ff2808d4 — tests: roles and membership specs, 20 examples, 0 failures
Task T2: complete — commits 895879c5..895879c5 — tests: user, roles, membership, leaving and admin request specs, 193 examples, 0 failures
Task T3: complete — commits ceb06bf1..ceb06bf1 — tests: invitation, households and privacy specs, 57 examples, 0 failures
Task T4: complete — commits 3c51550e..3c51550e — tests: promotion, helper and drawn-for specs, 62 examples, 0 failures
Task T5: complete — commits 0347acb4..0347acb4 — tests: demotion, promotion and drawn-for specs, 68 examples, 0 failures
Task T6: complete — commits 835ca48e..835ca48e — tests: roles page, removal, households, reads and demotion specs, 56 examples, 0 failures
Task T7: complete — commits a7fb838f..a7fb838f — tests: leaving, households, joining, roles page and reads specs, 77 examples, 0 failures
Ruling: The review runs before the integration wave and is recorded in verification.md, not evidence.md — test runs are on hold, and the project's rule names verification.md; no coverage command is declared, so the reviewer lists changed branches by hand — a fix from the integration runs would go unreviewed
Phase: review — started — 2026-12-25
Task T8: complete — commits 7873f17a..7873f17a — tests: household_roles system spec 8 examples; with the other household, design and floor system specs and user_spec 116 examples, 1 test-bug failure fixed and rerun green
Task T9: complete — commits 73bd9a3a..59db66c2 — tests: documents checked by reading; the design proof ran green
Fix: M1 — a committed example pins the delete's own role read (red under the mutation) — green
Fix: M2 — both directions of the supersessions in the specs index — checked by reading
Fix: M5 — the design proof's header comment — design proof green
Finding: M3, an admin's refused delete can raise if a promotion lands before the words for it; admin controller is spec 131's — deferred
Finding: M4, nothing asserts the design proof sample's separator — deferred
Handoff: execute — done: built, reviewed SPEC-ALIGNED, main merged at e92cf4e8 — next: integration, distill, a push slot, the draft PR — open: none
Phase: execute — complete — 2026-12-25
Phase: review — complete — 2026-12-25
