# SDD progress — spec: docs/specs/140-bulk-move-between-collections/
Phase: specify — started — 2026-12-25
Ruling: draft v0.3.0 goes to Gate A with P1 to P3 pending — both review rounds are done and the coordinator said to follow the recommendations — a different ruling changes decisions 6, 8 or 9 only
Phase: specify — complete — 2026-12-25
Handoff: specify — done: spec 1.0.0 approved at Gate A — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139" against the code, and plan (Gate B) — open: P1 to P3 with the maintainer (the cap stays one named constant)
Handoff: specify — done: spec 1.0.0 approved at Gate A — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139", and plan (Gate B) — open: P1 to P3 with the maintainer; at the re-check, take the lots from BulkSelection#lots only and note in the spec that spec 142 adds the guard leaving borrowed (loan location) lots out (note from the spec 142 worker)
Handoff: specify — done: spec 1.0.1, P1 to P3 ruled — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139", and plan (Gate B) — open: at the re-check, take the lots from BulkSelection#lots only and note in the spec that spec 142 adds the guard leaving borrowed (loan location) lots out (relayed by the coordinator)
Ruling: spec PATCH v1.0.1: the maintainer ruled P1 no Undo with the added line, P2 at most 5,000 lots, P3 refuse a changed selection — ruled 2026-12-25 — the cap is one named constant
Handoff: specify — done: spec 1.0.1, P1 to P3 ruled — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139", and plan (Gate B) — open: take the lots from BulkSelection#lots only and note in the spec that spec 142 adds the borrowed-lot guard; spec 139 is at 0.3.5: Lot#revise!(attributes, shown_quantity:, shown_location:) refuses a stale page and re-reads through the account, lot removal and bulk-removal Undo re-read too, and Household::Crossing takes the write lock as its first statement (relayed by the coordinator)
Ruling: spec PATCH v1.0.2: re-checked against spec 139 as merged — AC-6.3 could not be met as written and the rest is naming — none beyond the spec text
Phase: plan — started — 2026-12-25
Ruling: Execution mode Native — the tasks are sequential (one mover, then its page, then its bar), run by Sonnet implementers two to four tasks each as the brief says — a slower build if a wave could have run apart
Phase: plan — complete — 2026-12-25
Ruling: baseline taken from main — the branch differs from origin/main in docs only and a full suite run needs a slot — a pre-existing failure would surface at the integration runs
Phase: execute — started — 2026-12-25
Ruling: spec MINOR v1.1.0: borrowed copies stay behind rather than refusing the whole move — no selection can hold one (spec 142 AC-4.4) and refusing whole would stop Select all while anything is lent — one sentence on the move page or a refusal to add if the coordinator wants it
Ruling: borrowed copies stay behind with no extra line on the move page — the coordinator ruled option A on 2026-12-26 — a sentence on the move page to add later
Task T0: complete — commits 4d78c26b..4e6773cb — tests: committed with T1
Task T1: complete — commits 4d78c26b..4e6773cb — tests: 65 examples, 0 failures over the four T2 files (implementer run)
Task T2: complete — commits 4e6773cb..52ae7bf7 — tests: 65 examples, 0 failures (implementer run); RED seen for insert_all, limit after load and no not_borrowed
Task T3: complete — commits a3ee5295..d0732006 — tests: standing specs 216 examples, 0 failures (implementer run)
Task T4: complete — commits d0732006..3202ccac — tests: bulk-bar specs and design-system files 172 examples, 0 failures (implementer run); system specs not run yet
Ruling: gaining lots with one total share an update — 1,250 updates were nearly half of the mover CPU under the lock, 6.2 s through request at load 23, 2.6 s after — a statement per lot again, a one-method change
Task T6: complete — commits d6e80e93..6667b98c — tests: timing over the 2 s bar at load above 17, to be re-measured on a quieter machine before verification.md
Ruling: the review is recorded in verification.md with no evidence.md and no coverage gate — the project declares no coverage command and its documentation rule names verification.md — a reviewer enumerates branches by hand, so an untested branch is still a finding
Phase: review — started — 2026-12-26
Fix: I1 — count, copies and digest from one read — RED (said 2, digest of 5) then 98 examples, 0 failures
Fix: I2 — one CASE update for each 1,000 gaining lots and a timing seeded with many totals — RED (2 updates for 3 totals) then 98 examples, 0 failures; 931 and 1,046 ms at load 8 to 9
Finding: the refusal naming order is tested under the default sort only (M5) — deferred
Finding: a send with no move field answers 400 before the stamp is judged, as the one-lot send does — deferred
Handoff: review — done: T0 to T6 built, Opus review SPEC-ALIGNED and its 2 important findings fixed, area docs distilled, bin/ci checks passed — next: at slot go run the 2 system spec files and commit T5, merge origin/main, push once, draft PR closing 386, CI, ready, worker_done — open: the 5,000-lot move is over 2 s at a load of 17 and more, the coordinator keeps the cap
Task T5: complete — commits 03af3f60..8c9f2858 — tests: bulk_crossing and touch floor system specs 26 examples, 0 failures; 8 other bulk bar system files 58 examples, 0 failures
Phase: execute — complete — 2026-12-26
Phase: review — complete — 2026-12-26
