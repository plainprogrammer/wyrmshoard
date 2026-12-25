# SDD progress — spec: docs/specs/122-leave-or-be-removed/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — the tasks run in sequence on one test database, in batches given to implementer subagents as the coordinator's brief says — a slower run if two tasks could have run apart
Ruling: Plan reviewed twice and approved, its findings fixed, no third round — round 1 had 2 major and 12 minor, round 2 had 1 minor and 2 nits — a defect both rounds missed shows at execution
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Ruling: Leaving asks for itself whether the actor is alone, not Household::Joining.open_to? — who may join is a separate rule that spec 122 O3 can tighten — one more line that asks about the same memberships
Task T1: complete — commits c478cc86..965f91d3 — tests: targeted 346 examples, 0 failures (implementer, T1 and T2 together)
Task T2: complete — commits 965f91d3..db0aa192 — tests: household models and joining requests 72 examples, 0 failures
Task T3: complete — commits db0aa192..8d3052de — tests: targeted 87 request and helper examples, 40 system examples, 0 failures (implementer, T3 and T4 together)
Task T4: complete — commits 8d3052de..78915599 — tests: in T3's line
Ruling: T6 also adds the household page to spec/system/small_controls_touch_floor_spec.rb — the design system README asks it of a page with a new small control and the plan missed it — one more page measured in a system spec
Ruling: One push only, no records-only second push; verification.md says the full bin/ci runs in the pre-push hook and the image and upgrade checks in CI, figures go in the PR body and worker_done — coordinator msg_6e77a05ba0bb — a figure missing from the repository's record
Task T5: complete — commits 78915599..613d9ab0 — tests: in T7's line
Task T6: complete — commits 65e7294e..6b978be0 — tests: system departures and households 16, design system households 32, touch floor 24, 0 failures (implementer)
Task T7: complete — commits 1931ce98..cd659766 — tests: household request, model, helper and document specs 284 examples, 0 failures (implementer)
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Ruling: The review is recorded in verification.md with no evidence.md, coverage figure or chat sign-off — the coordinator's brief and the project's convention (documentation.md) say so, the project declares no coverage command, and a worker cannot ask in chat — an untested branch is found by the reviewer's reading alone
Ruling: The review's cheap Minor findings are fixed in the one pass (M-1, M-3, M-4) with I-1, though the skill defers Minors — spec 120's record fixed all of its findings in one pass, and each is a line or two — a change no second reviewer reads
Fix: I-1 — the specs index records spec 122's supersessions in both directions — read
Fix: M-1 — the needless association reset dropped — leaving and removal specs green
Fix: M-3 — the frame case says turbo-rails' layout is what protects it — comment only
Fix: M-4 — an admin who is a plain member is asserted to see no row menu — removal specs 7 examples, 0 failures
Finding: M-2 a discarded or restored page can use up or repeat the alert, recorded as accepted limits in tenancy-and-accounts.md — noted
Handoff: review — done: implementation review complete and fixed, area docs distilled — next: push, draft PR, CI, then the coordinator merges and the plan is retired — open: O3 ruling; O1 to O6 to the second of 122 and 123 to merge; docs/roadmap.md row for #382
