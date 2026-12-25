# SDD progress — spec: docs/specs/125-tracked-history-covers-wishes/
Phase: specify — started — 2026-12-24
Ruling: Routing bounded, confirmed by the coordinator — one new part with no schema, ADR or UI, on condition the basic-land any-printing cost is measured for Gate A — a design change found later upgrades it to architectural
Ruling: Spec review, one read-only Fable round: 0 blocking, 1 major (three shipped texts AC-4.2 did not name) and the minors fixed, not re-reviewed — the fixes are wording and test detail — a missed stale text found at the implementation review
Ruling: Gate A approved by the coordinator with one change, no forced index and no AC-3.2 — a forced index breaks the query if the index is renamed — a 15 ms linear read a run, more on an all-languages catalog
Phase: specify — complete — 2026-12-24
Ruling: Baseline is bin/ci fast with two workers (5913 examples, 0 failures, 1 pending), not the full suite — the full run needs a coordinator slot and is taken before the push — a system spec already failing on the base would show only then
Phase: execute — started — 2026-12-24
Task AC-1..AC-3: complete — commits eba1d9d2..eba1d9d2 — tests: spec/models/prices and the two guard specs, 262 examples, 0 failures, 1 pending (11 new examples seen failing first)
Task AC-4: complete — commits 80074ff0..7d9e9466 — tests: timing example 1 example, 0 failures; bin/ci checks exit 0
Ruling: Execution complete with one failing example, spec 116's price timeout (collection_import_wishes_spec.rb:118), not this branch's — it is red on main on slow machines, passes alone and in the baseline, and is being fixed on its own branch — the push waits for that fix to be merged in
Phase: execute — complete — 2026-12-24
Phase: review — started — 2026-12-24
Ruling: The implementation review is the brief's read-only Opus review recorded in verification.md, with no evidence.md and no coverage percentage — the project declares no coverage command and earlier specs record the verdict there — a coverage gap goes unmeasured, though the new code has no branch
Fix: I1 — verification.md written — no code change
Fix: M1 — timing figures re-taken at a load near 40 — 1 example, 0 failures
Fix: M2 — prices.md says taken whole by Got it — docs only
Fix: M3 — area map's Tenancy row and the timing example named — docs only
Fix: M4 — AC-1.1 and AC-1.8 tested with two price series — 318 examples, 0 failures, 1 pending
Fix: M5 — upgrade note rewrapped — docs only
Phase: review — complete — 2026-12-24 — evidence PASS
Handoff: review — done: spec 125 built, Opus review SPEC-ALIGNED — next: merge main once the spec 116 fix is there, take a slot, push, draft PR — open: none
