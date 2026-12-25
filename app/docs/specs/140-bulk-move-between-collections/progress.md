# SDD progress — spec: docs/specs/140-bulk-move-between-collections/
Phase: specify — started — 2026-12-25
Ruling: draft v0.3.0 goes to Gate A with P1 to P3 pending — both review rounds are done and the coordinator said to follow the recommendations — a different ruling changes decisions 6, 8 or 9 only
Phase: specify — complete — 2026-12-25
Handoff: specify — done: spec 1.0.0 approved at Gate A — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139" against the code, and plan (Gate B) — open: P1 to P3 with the maintainer (the cap stays one named constant)
Handoff: specify — done: spec 1.0.0 approved at Gate A — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139", and plan (Gate B) — open: P1 to P3 with the maintainer; at the re-check, take the lots from BulkSelection#lots only and note in the spec that spec 142 adds the guard leaving borrowed (loan location) lots out (note from the spec 142 worker)
Handoff: specify — done: spec 1.0.1, P1 to P3 ruled — next: wait for the coordinator to say spec 139 has merged, then merge main, re-check "Consumed from spec 139", and plan (Gate B) — open: at the re-check, take the lots from BulkSelection#lots only and note in the spec that spec 142 adds the guard leaving borrowed (loan location) lots out (relayed by the coordinator)
Ruling: spec PATCH v1.0.1: the maintainer ruled P1 no Undo with the added line, P2 at most 5,000 lots, P3 refuse a changed selection — ruled 2026-12-25 — the cap is one named constant
