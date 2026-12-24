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
