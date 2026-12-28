# SDD progress — spec: docs/specs/175-public-sign-up/
Phase: specify — started — 2026-12-27
Phase: specify — complete — 2026-12-27
Phase: plan — started — 2026-12-27
Ruling: spec MINOR v1.1.0: the per-address limit reads an address without its plus tag and sign-up takes only a plainly written one — from the plan review, the first ruled by the coordinator — a rework of T3 and T4b
Ruling: Execution mode Native — the waves are sequential and share files and one test database, with Sonnet implementers taking 2 to 4 tasks each as briefed — a slower run if wrong
Phase: plan — complete — 2026-12-27
Phase: execute — started — 2026-12-27
Ruling: spec MINOR v1.2.0: the plainly written address rule holds in every mode, with admin add and change of address and the operator command — the maintainer's ruling of 2026-12-27 — a rework of T4b
Task T0: complete — commits 2bb6382b..2e6091cb — tests: 126 examples, 0 failures (implementer's run)
Task T1: complete — commits 2e6091cb..0a4764ce — tests: 31 new and 360 related examples, 0 failures (implementer's run)
Task T2: complete — commits 0a4764ce..4d6f96eb — tests: 97 examples, 0 failures (implementer's run)
Task T4b: complete — commits 9d789cd8..d8cbcb1d — tests: 694 related examples, 0 failures (implementer's run)
Task T6: complete — commits d8cbcb1d..e4f271ee — tests: 94 examples, 0 failures (implementer's run)
Task T7: complete — commits e4f271ee..cdd70ef4 — tests: 17 examples after the fix, 0 failures (implementer's run)
Ruling: the sweep deletes with destroy! and rescues — a false from destroy inside its transaction would commit the callbacks' earlier writes — a logged skip behaves the same
Ruling: spec PATCH v1.2.1: the cap per client on the sign-up form, apart from this spec, holds in both modes — the coordinator's instruction of 2026-12-27 — wording only
Ruling: T3 starts on the merged limits branch, ahead of its merge into main, with nothing pushed until then — the coordinator's instruction — the branch is merged again if it changes
Task T3: complete — commits 7f354a5d..e4afe498 — tests: 16 new and 70 reset examples, 0 failures (implementer's run)
Task T4: complete — commits e4afe498..5bb12a1d — tests: 39 new and 692 related examples, 0 failures (implementer's run)
Ruling: the keyed digest is a shared KeyedDigest concern, in a refactor commit of its own — the coordinator's ruling of 2026-12-27 — one more file
Task T5: complete — commits 50ebb71b..346dec4e — tests: 178 related examples with the system spec, 0 failures (implementer's run)
Task T8: complete — commits 346dec4e..9f2062ab — tests: 190 upgrade-script examples and the logging spec, 0 failures (implementer's run)
Task T9: complete — commits 9f2062ab..be2771a7 — tests: old-name check passes, statements read against the code
Ruling: spec MINOR v1.3.0: an address made or changed is ASCII — from the implementation review, the maintainer's ruling of 2026-12-27 — existing accounts are untouched
Phase: review — started — 2026-12-27
Fix: I1 — a field that isn't text counts as blank — new example, failing before and passing after
Fix: M1 — a closed sign-up is answered alike — two examples, failing before and passing after
Fix: M2 — the area doc follows the code — read
Fix: M3 — the operator texts name sign-up — read
Fix: M4 — comments — read
Fix: M5 — a wider session guard — fast suite 7,918 examples, 0 failures
Fix: M6 — ASCII addresses, with a message saying what to type — 410 related examples, 0 failures
Phase: review — complete — 2026-12-27
Handoff: review — done: implementation, review fixes, verification, screenshots, distillation — next: merge the 174 commit the coordinator names, one full bin/ci with the slot, push, draft PR closing #396, CI, ready, worker_done — open: the coordinator's slot and commit
