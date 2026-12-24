# SDD progress — spec: docs/specs/119-price-history-level/
Phase: specify — started — 2026-12-24
Ruling: Gate A approved by the coordinator under the maintainer's delegation; decisions 1, 2 and 5's timing stay pending the maintainer — built on the recommendations, each isolated — a rework of the setting, the default or the timing part
Phase: specify — complete — 2026-12-24
Phase: plan — started — 2026-12-24
Ruling: Execution mode Native — tasks mostly depend in a chain and share this worktree's test databases, so sonnet implementers run one at a time in batches of consecutive tasks — a slower execution, no rework
Ruling: Plan review — one read-only Fable round: 0 blocking, 1 major and the minors fixed in the plan, not re-reviewed — a task that stalls on a wrong detail and is corrected during execution
Phase: plan — complete — 2026-12-24
Ruling: Spec 1.0.1 (PATCH) — AC-1.5 met by Compose, the README and an owed note; config/deploy.yml is not edited (coordinator, Gate B) — the maintainer adds two commented lines
Ruling: Gate B approved by the coordinator under the maintainer's delegation — execute all tasks, decisions 1, 2 and 5's timing built on the recommendations, no push before the rulings — a rework of T1, T6 or T7
Phase: execute — started — 2026-12-24
Ruling: Baseline is bin/ci fast (every spec outside spec/system), not the full suite — the full run needs a coordinator slot and is taken before the push — a system spec already failing on the base would show only then
Ruling: Implementers are sonnet general-purpose subagents, 2-4 consecutive tasks each, targeted specs only — the coordinator's brief; the packaged implementer agent runs the full suite — none
Ruling: Baseline narrowed to the specs of the touched areas (282 examples, 0 failures, 1 pending) — the machine's 1-minute load was 47 — a failure elsewhere on the base shows only at bin/ci fast in verification
Task T0: complete — commits 7e0b640f..7e0b640f — tests: contract tests red as intended (NotImplementedError)
Task T1: complete — commits e6278d87..e6278d87 — tests: 220 examples, 1 failure (T3's contract test), 1 pending
Task T2: complete — commits 5c7faafe..5c7faafe — tests: 220 examples, 1 failure (T3's contract test), 1 pending
Task T4: complete — commits a3dc5fca..a3dc5fca — tests: 258 examples, 0 failures, 1 pending; upgrade guard and yard doc clean
Task T3: complete — commits 702c6f86..702c6f86 — tests: 258 examples, 0 failures, 1 pending
Task T5: complete — commits 1954a27f..1954a27f — tests: 284 examples, 0 failures, 1 pending (run after T6)
Task T6: complete — commits 08675e84..08675e84 — tests: 284 examples, 0 failures, 1 pending
Ruling: T3's twin member lookup is fixed to read by the primary key before T7 — EXPLAIN shows it reads every printing of the type for each slice of 1,000 — a slower tracked run
Finding: spec 089's removal walk (Prices::Refresh#each_candidate_slice) reads every printing of the type for each slice, on main too; to report to the coordinator — deferred
Finding: a run closed as interrupted that is still alive can write a row for its earlier date, as spec 089's change writes already can — noted
Finding: T3 follow-up, the twin member lookup read the whole catalog per slice and is fixed in 3b0116e4 — noted
Task T7: complete — commits 95fdee35..95fdee35 — tests: 317 examples, 0 failures, 1 pending (targeted set after T9)
Task T8: complete — commits 736ce02b..736ce02b — tests: 317 examples, 0 failures, 1 pending; timing example run 3 times, 1 example, 0 failures
Task T9: complete — commits 38644b72..38644b72 — tests: yard doc and old-name check clean
Finding: the hosted_paid_allowed bullet of prices.md still says no setting for the kind of instance exists, stale since spec 102 — noted
Ruling: Verification runs bin/ci checks and bin/ci fast now; the full bin/ci waits for a coordinator slot at the push, which the maintainer's pending rulings hold — system specs unseen until then, and the feature changes no view — a late system-spec failure
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Ruling: The review is recorded in verification.md, with no evidence.md or coverage figure — the project's documentation rule and specs 111 and 112 do so, and no coverage command is declared — an untested branch the reviewer misses
Ruling: Spec 1.0.2 (PATCH), the owed config/deploy.yml lines quote the value — unquoted, YAML reads off as false and the boot fails — none
Fix: I1 — the README, the owed lines and release-and-deploy.md quote the value for Kamal — YAML.load gives false unquoted and off quoted
Fix: M6 — the comment of PriceChange says how a row is dated and that a gap says nothing, as the code-documentation rule requires — yard doc runs
Fix: M7 — verification.md names all five retagged examples and the write count — by reading
Fix: M1 — an example catches up two series — fails when only the first is passed, then passes
Fix: M2 — the cut-short example runs at tracked too — fails there with no change row, then passes
Fix: M3 — the guard reads erb too — fails for a view naming the set, then passes
Fix: M4 — three examples for the partway slice, the retry level and the busy primary — each fails for its break, then 248 examples, 0 failures, 1 pending
Finding: M5, the twin lookup loads many records when foreign members span many sets; accepted limit in prices.md — deferred
Finding: the removal walk of spec 089 reading the whole type per slice is filed as issue 551 — noted
Handoff: execute — done: spec 119 built, verified and reviewed, the minor findings handled, issue 551 filed — next: after the Q1 to Q3 rulings, apply any change, merge origin/main, run the full bin/ci under a slot, open the draft pull request with the owed config/deploy.yml lines and the M5 limit, then CI and ready — open: the maintainer's rulings on Q1 to Q3
Ruling: The maintainer ruled on 2026-12-24, all as recommended: the level is WYRMS_HOARD_PRICE_HISTORY, tracked is the self-hosted default, and tracked history starts at the next daily refresh (spec 1.0.3) — the pending marks are cleared and no code changes — none
