# SDD progress — spec: docs/specs/110-keep-a-wish-list/
Phase: specify — started — 2026-12-24
Phase: plan — started — 2026-12-24
Phase: specify — complete — 2026-12-24
Ruling: Execution mode Parallel — implementer subagents on sonnet as the brief requires, batches T0-T1, T2-T3, T4-T5, T6-T7, T8-T9 run one at a time because they share one test database — a slower run if a batch must be redone
Ruling: Spec 1.0.1 (PATCH) — the plan review found that the card page's menu can no longer be absent beside Add to deck, so spec 071 AC-1.5 is superseded there — a system example of spec 071 changes
Phase: plan — complete — 2026-12-24
Ruling: Held parts — the coordinator holds T1 Part Q1, T3 Part Q4, T6 and T9 until the maintainer rules, and no push before then — work waits on the rulings
Phase: execute — started — 2026-12-24
Ruling: Held parts narrowed — the coordinator ruled that Part Q4 is built now on exact match and the coverage row goes in now as Left out; held are only the release hold line, the decision-log entry, T6 and T9 — a later ruling changes one class or one row
Ruling: Baseline and batches — the baseline is bin/ci fast, not the full suite, which needs a slot; batches T0-T2, T3-T4, T5 and T7, T8 run in place one at a time — a system failure would show only at the full run
Wave 0: check — files disjoint: yes; deps earlier-wave: yes
Wave 0: complete — contract tests committed
Task T0: complete — commits 0d6bf578..0d6bf578 — tests: failing as intended until T1
Task T1: complete — commits fa862f9b..fa862f9b — tests: bin/ci fast 5248 examples, 0 failures; bin/ci checks green (implementer run at 7af80529); release hold line and decision-log entry held
Task T2: complete — commits 28411331..7af80529 — tests: bin/ci fast 5248 examples, 0 failures; bin/ci checks green
Ruling: the form accepts a finish a printing or card lists even when it is outside the vocabulary's finish_order — decision 7 offers it, so refusing it would contradict the field — a source's new finish is accepted before the vocabulary names it
Task T3: complete — commits a1c4c629..a1c4c629 — tests: bin/ci fast 5302 examples, 0 failures; bin/ci checks owed (test hold)
Task T4: complete — commits 9e05a9b2..9e05a9b2 — tests: bin/ci fast 5302 examples, 0 failures; three system files 63 examples, 0 failures; bin/ci checks owed (test hold)
Ruling: T8 starts early with the parts that do not depend on T5 to T7 — the coordinator holds all test runs and allows writing, so its guard runs are owed until go — a later task may change a sentence written now
Ruling: Test hold lifted — bin/ci checks fails only the comment ratchet on four Wish::List methods; batch 3 fixes it first — none
Ruling: Spec 1.0.2 (PATCH) — the maintainer ruled Q1 to Q4 as recommended on 2026-12-24; the held parts are released and go to batch 4 after batch 3 — none
Task T5: complete — commits 2eae0341..2eae0341 — tests: bin/ci fast 5342 examples, 0 failures; bin/ci checks green; card page system files 69 examples, 0 failures
Task T7: complete — commits fecf8c18..fecf8c18 — tests: bin/ci fast 5342 examples, 0 failures; bin/ci checks green
Task T6: complete — commits 89fe7ebb..89fe7ebb — tests: bin/ci fast 5408 examples, 0 failures; bin/ci checks green; new and changed system specs pass
Task T8: complete — commits 6c626b4e..e50ea0a4 — tests: bin/ci fast 5408 examples, 0 failures; bin/ci checks green
Ruling: the north star's market-prices line stays as it was — ruling 48 covers wishlists only and the document needs the maintainer's ruling for more — the line stays stale until they rule
Task T9: complete — commits 85c36127..85c36127 — tests: read; the documents agree on wishlists
Ruling: review finding M5 is deferred — FR-2 asks for the 404 — an edit left open across a refresh that retires the named printing loses what was typed
Handoff: finish — done: built, reviewed, distilled — next: push, draft PR, CI, ready — open: plan retirement after merge
