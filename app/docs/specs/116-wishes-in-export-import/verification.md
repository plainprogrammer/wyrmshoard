# Spec 116 verification

## Documents and the release hold (T11), verified by reading, 2026-12-24

- **AC-4.2:** `docs/releasing.md` holds no hold on a release for #490: the paragraph under "Cutting a release" is gone. Its Unreleased notes say an export is format version 5 and carries the wish list, and that an instance on an older release can't read a version 5 file.
- **Area docs:** the new statements of `docs/architecture/data-portability.md` and `docs/architecture/collection-and-lots.md` cite their spec criterion, decision or ADR 0035, and were written against the code, not the plan.
- **`bin/ci checks`:** passed (`Continuous Integration passed`, exit 0).

## Performance (NFR)

`spec/requests/collection_import_wish_timing_spec.rb` (T10), measured 2026-12-24 at the full size on the dev machine while other sessions were running: 50,000 lots over 300 places, 100 decks and their 300 zones, 10,000 wishes, a 28.6 MB file (export 28.7 MB). To repeat it, from `app/`:

```sh
SCANNER_TIMING=1 bin/rspec spec/requests/collection_import_wish_timing_spec.rb
```

**Every bar met** in the run at 1-minute load 33 falling to 22 (1 example, 0 failures). Memory is peak growth of the test process.

| Step | Time (bar) | Write transaction (bar) | Memory (bar) |
| --- | --- | --- | --- |
| Preview into an empty account | 17.3 s (30 s) | 0.06 s | +484 MB (500 MB) |
| Apply into an empty account | 20.3 s (30 s) | 1.45 s (4 s) | +101 MB (500 MB) |
| Export | 1.2 s (10 s) | | +74 MB (300 MB) |
| Preview of everything changed | 13.0 s (30 s) | 0.12 s | +87 MB (500 MB) |
| Apply of everything changed | 15.3 s (30 s) | 3.55 s (4 s) | +271 MB (500 MB) |

**Two margins are thin.** The first preview's memory (484 MB of 500) and the changed apply's write transaction (3.55 s of 4 s), the same two specs 062 and 068 recorded as close without wishes (496 MB; 3.45 s).

**Missed under load.** The same scenario, and a copy of it with no wishes (the baseline), in other runs that day. The write transaction is that of the apply of everything changed.

| Run | Load at start (1 min) | Wishes | Changed apply: time, write transaction | Bars missed |
| --- | --- | --- | --- | --- |
| 1 | 8 | 10,000 | 17.0 s, 4.38 s | that write transaction |
| 2 | 9 | 0 | 51.0 s, 9.53 s | preview and apply times, that write transaction |
| 3 | 31 | 10,000 | 47.2 s, 12.23 s | preview and apply times, both write transactions |
| 4 | 63 | 0 | 31.2 s, 6.78 s | preview and apply times, that write transaction |

The baseline without wishes misses the same bars under load, so these misses don't show what the wishes cost. No run pairs a quiet baseline with a quiet run of 10,000 wishes, so that cost isn't separated out.

## Implementation review

SPEC-ALIGNED, with 2 major findings, both fixed in the one fix pass. Read-only review on Opus at high effort, 2026-12-24, of the branch at bc2607c5 against the spec, the plan and the project's rules: no blocking finding, 2 major, 3 minor, 5 nits. The reviewer ran no test. It traced no data loss, cross-account access or summed quantity in the apply, and no gap between the code and the spec's fields, rule names and reasons.

| Finding | Fix |
| --- | --- |
| Major: a wish's `source_id` holding U+0000, among 999 or more others, made the preview raise | e686e1a9 |
| Major: a wish note of millions of characters raised `Regexp::TimeoutError` in the schema check | 8f1b2339 |
| Major: an account's own export was refused when a wish's stored change time was before its added time | 470db327 |
| Minor, against AC-2.5: a malformed or missing `entry` was shown as "Any printing" | 7878b702 |
| Found while fixing: a price of millions of digits held the preview for about a minute | 8f1b2339 |

**Deferred minors and nits** (not fixed):

- A note reaches the SQL log at debug level, through the apply's multi-row statement, as a wish saved by hand does. Production's default level logs no SQL. The spec's Security requirement says a note is never logged.
- No end-to-end test exports a wish whose printing moved card and previews it on the same account; the reviewer traced it as correct.
- A file with many different unknown finishes lists one count line for each, as lots and proxies do.

**The same faults for lots and proxies, on `main` before this branch, not changed here:** a `source_id` holding U+0000 among 999 or more others; an over-long location name in the schema check; a `price_paid` of millions of digits; a lot's stored change time before its added time.

**Coverage:** not measured. The project declares no coverage command.

## Distillation

Spec 116's rules are in [`data-portability.md`](../../architecture/data-portability.md) (export format version 5: the export, the wish rows, the plan, fingerprint, preview, apply, constants, limits) and [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (the wish list is in the export; the apply ends the number-entry list), with a Distillation log row in each. The distillation also corrected the three stale statements the review found: the decks' and proxies' version wording in `plan.rb`'s comment, and in `data-portability.md` the `maxItems` versions, a constant that no longer exists and the order in which the apply clears the working state. No new ADR beyond 0035.

## Got it's Undo (T12), with spec 117 on `main`

Spec 117 merged first (PR #554), so this pull request adds the line spec 117 AC-3.13 owes: `CollectionImport::WorkingState.clear_wish_lists!` calls `Wish::Acquisition.end_for!`, so an apply that only writes or removes wishes ends a Got it's Undo. `spec/models/collection_import/apply_wishes_spec.rb` failed first with the record still usable ("ends the Got it Undo for an applied change of wishes", and the wishes-alone example), then passed; 349 examples over the apply, Got it and import request specs, 0 failures.

## Open

- No open question. The maintainer ruled Open Questions 1, 2, 3 and 5 on 2026-12-24, each as recommended and built, so ADR 0035 is Accepted and no code changed.

## Fix after the merge (2026-12-24)

On `main`, "refuses a price of millions of digits without converting it" raised `Regexp::TimeoutError` on a slow runner (runs 51677959841 and 51679382900): only the note was cut before the schema check, so `max_price`'s pattern read all 30,000,000 digits. Every string of a wish is now bounded before the validator sees it, with the same problems as before; the rule is in [`data-portability.md`](../../architecture/data-portability.md). Lots and proxies are still #560.
