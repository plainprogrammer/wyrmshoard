# SDD progress — spec: docs/specs/118-add-by-number-to-wish-list/
Phase: specify — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Parallel — implementer subagents on sonnet as the brief requires, batches T0-T2 and T3-T5 one at a time because they share one test database — a slower run if a batch must be redone
Phase: plan — complete — 2026-12-24
Phase: execute — started — 2026-12-24
Ruling: Baseline is bin/ci fast — the full suite needs a slot from the coordinator — a system failure would show only at the full run
Wave 0: check — files disjoint: yes; deps earlier-wave: yes
Wave 1: check — files disjoint: yes; deps earlier-wave: yes
Task T0: complete — commits ee0afd46..ee0afd46 — tests: failing as intended until T1
Task T1: complete — commits 41b6d44c..41b6d44c — tests: bin/ci fast 5486 examples, 0 failures; bin/ci checks green (implementer run at 5ff47aa6)
Task T2: complete — commits 5ff47aa6..5ff47aa6 — tests: bin/ci fast 5486 examples, 0 failures; bin/ci checks green
Wave 0: complete — contract tests committed
Wave 1: complete — model and form tests pass
Wave 2: check — files disjoint: yes; deps earlier-wave: yes
Wave 3: check — files disjoint: yes; deps earlier-wave: yes
Ruling: ViewSwitch.md says c-seg also serves the Add by number destination, edited by the controller — the approved spec uses c-seg and the component doc said views only — a doc line to revert
Task T3: complete — commits b0c64687..b0c64687 — tests: bin/ci fast 5515 examples, 0 failures; bin/ci checks green (controller run at 59e17f7d)
Task T4: complete — commits 9a423e58..9a423e58 — tests: 4 number entry and touch floor system files, 50 examples, 0 failures
Task T5: complete — commits 4d5d97ea..4d5d97ea — tests: documents, read against the diff
Wave 2: complete — requests and views pass
Wave 3: complete — area doc and CLAUDE.md updated
Phase: execute — complete — 2026-12-24 — evidence PASS
