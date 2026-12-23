# SDD progress — spec: docs/specs/101-market-price-display/
Phase: specify — started — 2026-12-23
Phase: specify — complete — 2026-12-23
Phase: plan — started — 2026-12-23
Ruling: Execution mode Native — the tasks chain through one reader file and share one test database in this worktree, so no wave runs in parallel — a slower run, no wrong result
Phase: plan — complete — 2026-12-23
Phase: execute — started — 2026-12-23
Ruling: Tasks are implemented by sdd-superpowers:implementer subagents on sonnet, in this worktree, in batches of 2 to 4 consecutive tasks, one commit per task — the coordinator's brief for this run — a batch's diff is checked by this session
Task T0: complete — commits 3e0de2ac..22e2e226 — tests: 3 contract examples fail by design until T4
Task T1: complete — commits 22e2e226..0e12173b — tests: 159 examples, 0 failures
Task T2: complete — commits 0e12173b..e1ef254e — tests: 22 examples, 0 failures
Task T3: complete — commits e1ef254e..1b25f4de — tests: 85 migration examples, 0 failures; upgrade guard passes
Wave 1: complete — T1 to T3 (batch A, checked by this session: 213 targeted examples, only the 3 T0 contract failures)
Finding: docs/architecture/prices.md names the two new contract members only in T11, not in T1's file list — deferred
Task T4: complete — commits 1b25f4de..6a1e1f11 — tests: reader_spec 31 examples, 0 failures
Task T5: complete — commits 6a1e1f11..c12f2e0a — tests: reader_twin_spec 15 examples, 0 failures
Wave 3: complete — T4 and T5 (batch B, checked by this session: spec/models/prices, price_refresh_run and the core guard, 0 failures)
Task T6: complete — commits c63e3c93..f5dc8567 — tests: 12 helper examples and the design-system guards, 0 failures
Task T7: complete — commits f5dc8567..fc8a33d0 — tests: card_page_prices_spec 25 examples, 0 failures
Task T8: complete — commits fc8a33d0..ed87ad2c — tests: collection_prices_spec 19 examples, 0 failures; wider run 621 examples, the one header-list failure fixed
Wave 5: complete — T6 to T8 (batch C, checked by this session: 119 targeted examples, 0 failures)
Finding: AC-5.11's note when no row has a finish reads "No market price for the rows on this page." (copy the spec doesn't give; the reader has no source line then) — noted
Task T9: complete — commits 67519c50..ca6f7e8a — tests: price_display_guard 9 examples, query_counts and core guard, 37 examples with the neighbours, 0 failures; no defect found
Wave 6: complete — T9 (batch D, checked by this session)
Ruling: Hide the Market column and the table note for a container of 640 to 799px — the column's width pushed the table past its container in that band and 11 existing table-fit examples (#208, spec 048) failed; the #208 and 048 constants cannot give it room without changing a frozen rule — the price is missing from the table in that band (it shows in the phone line below 640px and in the column from 800px); spec 0.3.2
Task T10: complete — commits 6cc960c0..5589b5a5 — tests: market_price_spec 7 examples; four table-fit/card-page system files 46 examples; 19 and 33 neighbours, 0 failures; 8 screenshots looked at
Wave 7: complete — T10 (batch E, checked by this session; the 11 table-fit failures it found are fixed by the 640 to 799px ruling)
Ruling: T11's area docs are written by an implementer before the implementation review, and distill-feature then marks the index and frozen line after the review's verdict — the skill's state 2 needs the review first, the plan's wave order puts the docs before it — the docs get one more read after the review
Task T11: complete — commits f40f18ca..a7af32d4 — tests: bin/ci checks passed (YARD, ratchet, brakeman, bundler-audit, licences, old-name)
Wave 8: complete — T11 (batch F; the AC-2.8 numbering clash I made was fixed, the spec's AC-2.5 stays the bulk one)
Wave 9: complete — bin/ci checks, bin/ci fast (the whole suite outside spec/system, 0 failures) and the system files of T10 (slot) green on this branch; every AC mapped to evidence in verification.md
Phase: execute — complete — 2026-12-23
Finding: Opus implementation review round 1 returned NEEDS CHANGES (phone twin label blocking; tagged-price width at 800 to 840px; evidence table; stale preview), fixed in one batch before round 2 — noted
Ruling: A twin's price in the phone line is followed by its tag — review round 1 found that the cell carrying the tag is hidden on a phone, so the plan's no-tag-there clause let the English price read as the printing's own — one more word in a phone line that can wrap; spec 0.3.3, AC-4.9
Finding: review finding 5 (the twin statement loads the sets-by-numbers cross product as full entries) is kept as spec decision 5 prescribes; a row-value lookup would load fewer rows but no cost is measured — deferred
Task T8: complete — commits 685c0029..a1403162 — tests: review fix, the phone line labels a twin's price; collection_prices_spec and the table system files green
Task T10: complete — commits a1403162..31e18dc0 — tests: market_price_spec 10 examples, table and views group 49, design-system and prices request 33, 0 failures; a tagged price fits the table at 900px (8.4px under)
Finding: Opus implementation review round 2 returned NEEDS CHANGES with one major (a tagged or long row still overflows the table from 800px; the 800px bound is too low); two rounds used, asked the coordinator, recommending the band's bound at 899px — noted
Ruling: Hide the Market column and the table note for a container of 640 to 899px, not 799px — review round 2 computed that a row with a paid price, a three-digit market price or a 20 character name outgrows its container from 800px and the coordinator chose option A under the maintainer's delegation (spec 048 and #208 stay intact) — a table of 640 to 899px shows no market price, the card page does; spec 0.3.4
Task T10: complete — commits 31e18dc0..65af8fc9 — tests: market_price_spec 13 examples, table and views group 49, request/helper/guard group 79, 0 failures; the Market column hidden up to an 899px container, the worst row fits from 900px
Task T11: complete — commits 65af8fc9..bbdbc9c6 — tests: bin/ci checks passed; criterion evidence corrected after review round 2
Finding: the 800px frame overflow of a long-name, placed, paid row (45px, with the Market column hidden) predates spec 101 and is GitHub issue #536, not fixed here — deferred
Handoff: execute — done: T0 to T11, review rounds 1 and 2 fixed, verdict set as checked by the coordinator, issue 536 opened — next: distill-feature, push with a slot, draft PR Closes #369, CI, worker_done — open: review finding 5 (twin cross product, unmeasured), upgrade-smoke result from CI's image job
Fix: CI-1 — the 994px frame example sat on the band edge and failed on CI's Linux Firefox — market_price_spec 13 examples, 0 failures after moving it to 980px
