# SDD progress — spec: docs/specs/120-join-household-with-code/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — the tasks run in sequence on one test database, in batches given to implementer subagents as the coordinator's brief says — a slower run if two tasks could have run apart
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Task T1: complete — commits f5899a8b..e281e5a8 — tests: 130 examples, 0 failures (targeted, implementer's run)
Task T2: complete — commits e281e5a8..2fcdc368 — tests: 613 examples, 0 failures (backup, script and backup guard specs, implementer's run)
Task T3: complete — commits 2fcdc368..905ebc65 — tests: 36 examples, 0 failures (household, membership and seeds specs, implementer's run)
Task T4: complete — commits 905ebc65..dadd4163 — tests: 72 examples, 0 failures (household page, routing and page guard specs, implementer's run)
Task T5: complete — commits dadd4163..04f37809 — tests: 45 examples, 0 failures (joining, household and sessions request specs, implementer's run)
Task T6: complete — commits 04f37809..9528966f — tests: 229 examples, 0 failures; 36 system examples, 0 failures (implementer's runs)
Task T7: complete — commits 4ebe0cb3..04350a3d — tests: 52 examples, 0 failures; 23 guard and model examples, 0 failures (implementer's run)
Task T8: complete — commits 04350a3d..15320fd0 — tests: 5 system examples, 0 failures (implementer's run)
Task T9: complete — commits 15320fd0..4f6f2d4b — tests: 45 examples, 0 failures; old-name check passed (implementer's run)
Phase: execute — complete — 2026-12-24
Ruling: spec MINOR v0.4.0: the confirmation's address answers a GET with a redirect (AC-2.15) — Back reached a routing error and a reload does not re-send the code — one route and one action if ruled otherwise
Ruling: distill-feature's index and frozen-line steps wait for P1 to P7 — a ruling can still change the spec, and a frozen spec is not edited — the steps run once, just before the first push
Handoff: execute — done: tasks T1 to T9, the implementation review and its fixes, session wrap; spec 0.4.0 accepted — next: apply P1 to P7 when ruled, then distill-feature's index steps, a slot, merge origin/main, one push, draft PR (name the releasing.md correction in its body) — open: P1 to P7
Ruling: spec PATCH v0.4.1: the maintainer's rulings on P1 to P7 recorded, all as recommended — nothing built changes — none
