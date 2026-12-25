# SDD progress — spec: docs/specs/126-reset-password-by-email/
Phase: specify — started — 2026-12-24
Ruling: per-client hourly limit of 20 beside the instance limit of 500 — review round 2 major, three clients could switch reset off — a distributed flood of 25 addresses still can
Phase: specify — complete — 2026-12-24
Ruling: IPv6 clients counted by /64, the set-password limit by client and token, lockouts renew and are accepted — plan review majors, spec 1.1.0 — a shared /64 or token key is coarser or finer than intended
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — the waves are a chain over one test database; one sonnet implementer at a time takes 2 to 4 consecutive tasks — slower than running wave 1 side by side
Ruling: Gate B approved by the coordinator under the maintainer's delegation (2026-12-24) after a third, narrow review found nothing blocking or major — coordinator msg_643c98af6437 — P1 to P4 stay pending, nothing is pushed before them
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Task T0: complete — commits 11e75bd8..11e75bd8 — tests: batch run 3173 examples, 0 failures, 1 pending
Task T1: complete — commits 6a0eb2cc..6a0eb2cc — tests: batch run 3173 examples, 0 failures, 1 pending
Task T2: complete — commits 9f4a4816..9f4a4816 — tests: batch run 3173 examples, 0 failures, 1 pending
Task T3: complete — commits e8c85791..e8c85791 — tests: batch run 4372 examples, 0 failures, 1 pending
Task T4: complete — commits 954543bf..954543bf — tests: batch run 4372 examples, 0 failures, 1 pending
Task T5: complete — commits 7c67d993..7c67d993 — tests: batch run 4405 examples, 0 failures, 1 pending
Task T6: complete — commits 3cd958f3..c42548b7 — tests: system and request files 21 examples, 0 failures
Task T7: complete — commits 6e034334..6e034334 — tests: batch run 4405 examples, 0 failures, 1 pending
Ruling: the set-password page asks Turbo to replace, not morph, and the two links on the auth pages are secondary buttons — a morphed 422 showed the link field again, a bare link was browser blue — recorded in the AuthPage doc
Task T8: complete — commits 413bb6a6..413bb6a6 — tests: design system and image publishing files 85 examples, 0 failures
Ruling: no separate full bin/ci before review — the pre-push hook runs it once, as the coordinator said (msg_6965fe44d656), and bin/ci fast with the new system spec covers the rest — a system spec elsewhere could fail only at push
Phase: execute — complete — 2026-12-24
Ruling: the implementation review goes in verification.md under '## Implementation review', with no evidence.md and no coverage figure — the project has no coverage tool and its documentation rules name verification.md — branch coverage is not measured
Ruling: the maintainer ruled P1 to P4 on 2026-12-25, all as recommended — the name WYRMS_HOARD_URL, 30 minutes, the token in the fragment with the paste field, 500 asks an hour for the instance and 20 for a client — nothing built changes
