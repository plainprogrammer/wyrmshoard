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
Ruling: before the push, merge origin/main and add the deck-move guard test first (a deck holding borrowed copies is refused with 'Return the borrowed copies first.') — spec 141 merged first as PR #588, main 1a65fbee (coordinator msg_d9829d7e959b) — a missed guard would strand a loan across households
Task T5: complete — commits 411cc8da..411cc8da — tests: batch 3's bin/ci fast, 6943 examples, 0 failures, 1 pending (implementer's run)
Task T6: complete — commits d280bcf9..c0cb38ee — tests: same run; the grid line under Borrowed is 5edb13d2; bulk_mode, card_page_decks and design_system_deck_rules system specs passed against T4, 45 examples
Task T7: complete — commits f1ab7ee5..f1ab7ee5 — tests: batch 4's bin/ci fast at c8484a2e, 7002 examples, 0 failures, 1 pending (implementer's run)
Task T8: complete — commits c8484a2e..c8484a2e — tests: same run; system specs of the changed pages, 182 examples, 0 failures
Task T9: complete — commits 824acb5b..824acb5b — tests: batch 5's bin/ci fast, 7052 examples, 0 failures, 1 pending (implementer's run)
Task T10: complete — commits 05f7ef2c..05f7ef2c — tests: same run; system specs of the changed pages, 216 examples, 0 failures
Ruling: spec PATCH v0.2.5: AC-7.7 refuses a household file whose borrowed copies of one identity pass 9,999 — decision 16 is what Repoint and Returning rely on — a veto changes one sentence
Task T11: complete — commits 3505e011..3505e011 — tests: batch 6's bin/ci fast, 7097 examples, 0 failures, 1 pending (implementer's run)
Task T12: complete — commits 4dbc28eb..e7aae431 — tests: bin/ci fast at e7aae431, 7102 examples, 0 failures, 1 pending (implementer's run)
Ruling: spec PATCH v0.2.6: AC-6.6 refuses moving a deck that holds borrowed copies, and the bulk move's guard is left to spec 140 — spec 141 merged first and 140 is not built (coordinator msg_4701dbedfb4d) — a missed guard would strand a loan across households
Phase: execute — complete — 2026-12-25
Handoff: execute — done: T0 to T12, the guard for spec 141, the final review, the distillation — next: push once, draft PR for #388, CI, ready, assign; after the merge retire plan.md and name the PR in the three distillation logs — open: spec 140 owes the bulk-move guard
