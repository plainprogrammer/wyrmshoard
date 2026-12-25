# SDD progress — spec: docs/specs/143-rename-a-household/
Phase: specify — started — 2026-12-25
Ruling: Spec review round 1, read-only Fable at high effort: 0 blocking, 0 major, 7 minor and 7 nits, all fixed — no second round, since nothing blocking or major was found — a fix that introduced an error shows at the implementation review
Ruling: Routing bounded, confirmed by the coordinator — mini-spec, Native execution test-first, the criteria as tasks, no plan, no Gate B, no implementer subagents — a migration or a change past one page stops and goes back to the coordinator
Ruling: Gate A approved by the coordinator under the maintainer's delegation, P1 to P4 as recommended — the maintainer may veto before the merge, P1 above all (a person alone can't name the household from its page before the first invitation is used) — a veto is a change to one page
Phase: specify — complete — 2026-12-25
Ruling: Baseline is bin/ci fast with two workers, not the full suite — the full run needs a coordinator slot and is taken before the push — a system spec already failing on the base would show only then
Phase: execute — started — 2026-12-25
Ruling: Spec 1.0.1, AC-3.3 checks the line under the collection switch at 700px instead of 345 and 361px — the design system hides it below 640px — the maintainer may want that line on phones, which is CollectionSwitch's to change
Task 1: complete — commits c6f79390..31b4a8df — tests: 141 model, migration and upgrade-check examples, 0 failures
Task 2: complete — commits 31b4a8df..f1cc0a9f — tests: rename request spec 24 and browser spec 4, 0 failures
Task 3: complete — commits f1cc0a99..d347ecd6 — tests: 23 sentence, promotion and household page examples, 0 failures
Finding: Task 2's line names commit f1cc0a9f, which is a typo for f1cc0a99 — noted
Ruling: Fix the review's two documentation minors although the fix-pass rules defer minors — both are errors in text this branch wrote, and a false rule in an area doc is acted on — a docs-only commit to revert
Finding: a household's and a user's name trim only ASCII white space, and a name of only a zero-width space is accepted (review minor 3; matches spec 143 decision 4) — deferred
Phase: execute — complete — 2026-12-25
Ruling: The review is recorded in verification.md, not in the skill's evidence.md, and no coverage figure is given — the brief and the documentation rule name verification.md, and the project has no coverage tool — a missing evidence file is a file to add
Phase: review — complete — 2026-12-25 — evidence PASS
Handoff: review — done: built, verified, reviewed and distilled — next: the slot after PR for #577 merges, merge main, one push, draft PR — open: #584, and P1 to P4 open to the maintainer's veto
