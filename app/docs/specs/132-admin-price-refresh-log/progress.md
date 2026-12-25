# SDD progress — spec: docs/specs/132-admin-price-refresh-log/
Phase: specify — started — 2026-12-25
Ruling: Gate A approved by the coordinator under the maintainer's delegation (2026-12-25): full path, no ADR, a page of its own at /admin/price_refreshes; decisions 1, 2, 5 and 6 are the coordinator's and the maintainer may veto before merge — list them in the PR body — a rework of the page's address, source choice, figures or wording
Phase: specify — complete — 2026-12-25
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — tasks mostly depend in a chain and share this worktree's test databases, so sonnet implementers run one at a time in batches of 2 to 4 consecutive tasks (the run brief) — a slower execution, no rework
Ruling: Plan review — two read-only Fable rounds: round 1 one blocking and six major, all closed in round 2, minors applied — a task that stalls on a wrong detail and is corrected during execution
