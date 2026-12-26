# SDD progress — spec: docs/specs/147-import-bounds-lots-and-proxies/
Phase: specify — started — 2026-12-26
Phase: specify — complete — 2026-12-26
Phase: execute — started — 2026-12-26
Ruling: the baseline suite is not run before the first task — test runs are on the coordinator's HOLD and main at 05b26047 is taken as green — a red baseline would show only when tests resume
Phase: review — started — 2026-12-26
Ruling: the review is dispatched while bin/ci fast is held, with the targeted runs green — the hold is for sibling pushes — a finding only the wider suite shows is fixed after the review
Ruling: minors M3, M4, M5, M6, M7, M9 and M10 are corrected in the fix pass although the skill defers minors — they are this branch's own comments, area doc, index row and fault reproduction, which the project rules and the task require to be right — one extra commit
Fix: C1 — a version 4 file's borrowed_by is never normalised or given an identity — 3 examples red then green, 685 targeted examples pass
Fix: I1 — no name over Location::Name::MAX_LENGTH is normalised for a label or a list — 1 example red then green
Finding: M1 a proxy with an empty key refuses the whole file (predates the branch) — deferred
Finding: M2 a lot in a 501st place also reports unknown_location on a file already refused as over the limit — deferred
Finding: M8 the version 2 over-limit example passes without the change — deferred
Ruling: no coverage command is declared and the project records its review in verification.md — that file stands for the skill's evidence.md — a changed branch with no test would go unnoticed by the gate
Ruling: two wish rules read one example each of BORROWED_KEYS and version gating beyond the review's fix — the spec says a field is read only in a version that defines it — a version 4 lot with a borrower is a problem row either way
Phase: execute — complete — 2026-12-26
Phase: review — complete — 2026-12-26 — evidence FAIL
Ruling: the review line reads evidence FAIL only because the project declares no coverage command — the gate asks for a measured figure — the verdict and the test evidence are in verification.md
Handoff: review — done: built, reviewed, fixed, verified — next: merge origin/main, distill, push once with a slot, draft PR — open: a ruling owed by the maintainer
Ruling: the same reviewer read the post-review commits and its N1 is left as it is — the cost is a fixed factor on oversized values only and a change now would be unread code — a hostile file takes under a second longer
Ruling: spec MINOR v1.1.0: added AC-1.16 and AC-1.17 for the two row bounds on the maintainer ruling of 2026-12-26 — the number of rows was out of scope before — a file over either limit is refused whole where it was previewed row by row
Fix: D1 — superseded rules of specs 025, 068 and 116 recorded, comments corrected, three examples added — 32 examples pass
Handoff: review — done: both row bounds built and reviewed, main merged — next: one push, draft PR, CI green, ready, worker_done — open: nothing
Ruling: the object limit has its own sentence, from the draft, not the not-readable-JSON one — the file may be valid JSON and the person should be told why it is refused — a sentence to reword
