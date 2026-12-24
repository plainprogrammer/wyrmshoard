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
