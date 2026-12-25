# SDD progress — spec: docs/specs/142-borrow-household-copies/
Phase: specify — started — 2026-12-25
Phase: specify — complete — 2026-12-25
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — tasks run one after another (one test database per worktree), each batch of 2–4 tasks by one Sonnet implementer as the run's brief says — slower wall clock if tasks could have run apart
Ruling: Spec 0.2.4 (PATCH) — Gate B accepted the drawn-with count for AC-8.7 and the no-match sentence — a wording veto changes one string
Phase: plan — complete — 2026-12-25
Phase: execute — started — 2026-12-25
Task T0: complete — commits 1ebca652..1ebca652 — tests: batch 1's bin/ci fast, 6839 examples, 0 failures, 1 pending (implementer's run)
Task T1: complete — commits 016cac0f..016cac0f — tests: same run; this commit alone fails the upgrade seeds spec, fixed in f195175d
Task T2: complete — commits f195175d..f195175d — tests: same run
Task T3: complete — commits 340bf122..340bf122 — tests: batch 2's bin/ci fast, 6895 examples, 0 failures, 1 pending (implementer's run)
Task T4: complete — commits 960c84a3..960c84a3 — tests: same run; a menu-label fix after it, 405 related specs green; bulk_mode, card_page_decks and design_system_deck_rules system specs still owed
Ruling: the grid draws its place line under the Borrowed filter too — spec 142 decision 15 asks 'what is out, and with whom' in one look, and spec 037 decision 3 hides the line only because a filter names one place, which this one does not — one condition to take out
