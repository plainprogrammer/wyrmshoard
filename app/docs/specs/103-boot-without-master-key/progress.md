# SDD progress — spec: docs/specs/103-boot-without-master-key/
Phase: specify — started — 2026-12-23
Phase: specify — complete — 2026-12-23
Phase: execute — started — 2026-12-23
Ruling: Gate A taken by the coordinator for v1.0.0 and v1.1.0, as a mini-spec with no ADR and no plan.md (round 1 fable found 3 major, fixed in v1.1.0) — the change drops a second unused secret path and no secret handling changes — an ADR or a plan would be asked for by a PATCH
Handoff: execute — done: spec v1.2.1 approved, code, docs and Opus review recorded (SPEC-ALIGNED WITH NOTES) — next: distill-feature, wait for a system-suite slot, push (opens the draft PR), CI green, then ready — open: the maintainer commits the .kamal/secrets edit (AC-3.2) and pastes the two grep counts into verification.md, and the smoke (AC-2.1) has not run until CI's image job
