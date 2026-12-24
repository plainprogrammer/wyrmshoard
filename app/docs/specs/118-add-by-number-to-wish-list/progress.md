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
Phase: review — started — 2026-12-24
Ruling: The review's five Minor findings are fixed in the one fix pass, not deferred — an unreleased migration can still be fixed and a released one cannot, the upgrade note is a project rule and spec 110 fixed its Minors too — a fix that no second review reads
Fix: M1 — the migration keeps the id sequence both ways — migration spec 4/0 after 2 failing
Fix: M2 — upgrade note added to releasing.md — read against the migration
Fix: M3 — the atomic wish line is pinned — bin/ci fast 5521 examples, 0 failures
Fix: M4 — each AC-2.7 refusal is asserted — bin/ci fast 5521 examples, 0 failures
Fix: M5 — class comment rewrapped — bin/ci checks green
Ruling: The review is recorded in verification.md with no evidence.md or coverage figure — the project rule names that file, earlier specs do the same and no coverage command is declared — an uncovered branch goes unmeasured
Phase: review — complete — 2026-12-24
Handoff: review — done: spec 118 built, reviewed, distilled — next: merge origin/main, push, draft PR — open: #490 to end the number entry list on an apply that writes or removes a wish
