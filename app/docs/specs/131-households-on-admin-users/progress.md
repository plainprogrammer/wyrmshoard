# SDD progress — spec: docs/specs/131-households-on-admin-users/
Phase: specify — started — 2026-12-25
Ruling: Routing bounded, confirmed by the coordinator — one page and one sentence, no migration and no ADR — more than about 400 changed lines outside docs and specs, or a migration, stops and goes back to the coordinator
Ruling: Spec review, one read-only Fable round: 0 blocking, 2 major (same-named households, incomplete Supersedes) and the minors fixed, not re-reviewed — the fixes are a muted mark, a list and criteria detail — a missed supersession found at the implementation review
Ruling: Gate A approved by the coordinator under the maintainer's delegation, P1 to P3 as recommended — the maintainer may veto before the merge — a veto is a change to one page
Phase: specify — complete — 2026-12-25
Ruling: Native mode, each acceptance criterion a task — bounded mini-spec with no plan, as the coordinator confirmed — the brief's implementer subagents are not used for one page's change
Ruling: Baseline is bin/ci fast with two workers, not the full suite — the full run needs a coordinator slot and is taken before the push — a system spec already failing on the base would show only then
Phase: execute — started — 2026-12-25
Task 1: households on the users page (AC-1.1 to AC-1.8) — complete — c30f48e7
Task 2: long names on both admin pages (AC-1.9) — complete — 4cf0cd2d
Task 3: the household's sentence on the delete confirmation (AC-2.1 to AC-2.3) — complete — c30f48e7
Ruling: Between 640 and 899px of container both admin tables keep the narrow layout — five columns broke "Admin" and an email address mid-word at 820px, seen in screenshots — the maintainer may want the columns at that width
Phase: execute — complete — 2026-12-25
Handoff: none — done: built, verified and reviewed, wrap saved — next: distill-feature, the slot, merge main, one push, draft PR — open: slot queued after PR 571
