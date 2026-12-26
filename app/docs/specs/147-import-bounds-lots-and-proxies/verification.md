# Verification: 147 An import file can't stall or break the preview through a lot or a proxy

**Spec:** [spec.md](spec.md) v1.0.0. A bounded mini-spec, so there is no plan.

## Criteria and the examples that show them

Paths are under `spec/`. "Bounds" is `models/collection_import_bounds_spec.rb`, "rules" is `models/export_format/rules_spec.rb`, "round trip" is `models/collection_import/round_trip_spec.rb`. Each row names what the examples say; a file may hold more for the same criterion.

| Criterion | Examples |
|---|---|
| AC-1.1 | Bounds, "a source id that can match nothing": a lot's and a proxy's U+0000 id among enough others to fill a query, and no id over 1,000 characters in a query |
| AC-1.2 | Bounds, "what the schema is handed": nothing over 1,000 characters, a household's name included |
| AC-1.3 | Bounds, "how a long string is judged" (over its `maxLength` once; otherwise as a short one of its kind); "a borrower named in a version 4 file"; `models/collection_import_wishes_spec.rb` for a wish |
| AC-1.4 | Bounds, "a key no field names": cut to 60 characters, ten at most |
| AC-1.5 | Bounds, "a price of millions of digits": too large to record, and no conversion of a long string is called |
| AC-1.6 | Bounds, "the names of a row with a problem": no long string normalised, none over a name's 60 characters, each place cut |
| AC-1.7 | `helpers/import_previews_helper_spec.rb`, "long values of a row"; bounds, "gives a row's card name cut to 1,000 characters" |
| AC-1.8, AC-1.9 | Rules, "a long number literal": 1,001 characters refused and nothing converted; 1,000 read; digits inside strings and keys, past escaped quotes and backslashes |
| AC-1.10, AC-1.11 | Bounds, "a field its version doesn't define": previewed and applied; nothing under `decks` or `proxies` read |
| AC-1.12, AC-1.13 | Bounds, "lists over the limit": no name past the first 500; lists cut and rows checked apart when `lots` is missing or no list |
| AC-1.14 | Bounds, "finds the first of many problems outside the rows without looking each one up again" |
| AC-1.15 | Bounds, "makes a problem row, not a refusal, of a key with a line break" |
| AC-2.1 to AC-2.3 | Round trip, "a lot stored as changed before it was added": the export, the preview back into an own and a household collection, and a borrowed lot's file |
| AC-3.1 | `requests/collection_import_{deck,proxy,wish}_timing_spec.rb`; see Runs |

## Red before green

Each fault was seen failing on the code before the fix, 2026-12-26: the application folders were put back to `af2d8c0a`'s (the spec commit as it was then) and the new examples run, 27 of 161 failing, among them the four faults of #560 and the five found while specifying. The examples added after the review were run before their fixes too (4 of 25 failing). The examples that passed on the old code are guards against refusing too much. AC-1.5's example was red for its time bound (98 s) and now watches the calls instead; that the watch sees a conversion was checked in a runner.

## Runs

| Run | Result |
|---|---|
| `bin/ci checks` at `3b7f2fa1` | passed |
| The targeted runs below again, after the allocation change | 726 examples, 0 failures |
| `PARALLEL_TEST_PROCESSORS=4 bin/ci fast` at `c4a45026` | 7,191 examples, 0 failures, 1 pending |
| Targeted `bin/rspec`: import and export models, format examples and document, the preview helper, the import request specs | 685 examples, 0 failures |
| Targeted `bin/rspec`: the export and household request specs, before the review's fixes | 141 examples, 0 failures (with the other import request specs) |

The full suite (`bin/ci`, system specs included) runs in the pre-push hook; its result and GitHub's run are in the pull request's body.

**Timing, measured** 2026-12-26 on a quiet machine (1-minute load 1.8 before, 2.2 after), at `c4a45026`: `SCANNER_TIMING=1` on the three import timing specs, 3 examples, 0 failures. Every bar of AC-3.1 holds.

| 50,000 lots with | preview, empty | apply, empty | preview, changed | apply, changed | longest write transaction (bar 4 s) |
|---|---|---|---|---|---|
| 10,000 wishes | 11.84 s | 12.83 s | 12.46 s | 13.85 s | 2.86 s |
| 20,000 proxies, decks | 12.66 s | 14.29 s | 14.25 s | 16.69 s | 3.42 s |
| decks | 9.37 s | 10.45 s | 10.87 s | 12.12 s | 2.49 s |

Three earlier runs on a loaded machine (1-minute load 6 to 41) missed some bars and are no measurement.

**Memory.** The timing specs' memory report was compared on `main` and this branch, and the result was given to the maintainer.

**CPU**, on a 27 MB file of 50,000 lots: the number scan takes 0.41 s and the bounded copy 0.2 s of the format check's 6.6 s, both outside the write transaction (the copy was 0.6 s and 4 million allocations until it copied only what changes; now 400,000). The one change inside the transaction, a held lot's `changed_at`, takes 0.01 s for 50,000 lots.

## Not covered

- A proxy with an empty key still refuses the whole file, as it did before this change (review M1).
- The number of rows a file holds (Out of Scope).

## Implementation review

SPEC-ALIGNED after its one fix pass. The reviewer's own verdict, before the fixes, was NOT ALIGNED; there was no second review, only the narrow read below.

A read-only reviewer on `opus`, high effort, over the branch against `origin/main` at `59af6d2a`, 2026-12-26. One Critical and one Important finding, both fixed in `69bf180b`:

1. **C1.** A version 4 file whose lot named a borrower after ten other keys still made the preview pass the regexp timeout: the key was left out of the schema's copy, so the lot kept an identity, which normalised the whole value. This branch introduced it. The two keys of a borrowed location are now always among the keys the schema is handed, and a version before 5 reads no borrower.
2. **I1.** Names of 61 to 1,000 characters were still normalised for a row's label and the list of decks. Nothing over a name's 60 characters is now.

Ten Minor findings. Seven were corrections to this branch's own comments, area doc, index row and fault reproduction, made in `69bf180b` and `9dd84166`. Three are left as they are: M1 (above); M2, a lot in a 501st place is also reported `unknown_location` on a file already refused as over the limit; M8, the version 2 over-limit example passes without the change.

The reviewer compared the old and new rules over the format's examples and 6,000 random changes to them, found no fault in the number scan, and ran no suite.

**Narrow read**, by the same reviewer, of the commits made after that review (`69bf180b`, `9dd84166` and the allocation change `ea2fcc4c`): C1 and I1 are closed, and no behaviour or bound is broken. Over 8,000 mutated files the bounded copy was identical to `69bf180b`'s; the memo holds only what comes from a schema; nothing mutates an object returned as it is. Two Minor notes:

- **N1**, left as it is: a value that is long somewhere inside an object is bounded again for each level above it, up to eight times. The factor is fixed, so the cost stays linear, and a file with nothing long pays nothing.
- **N2**, corrected: the area doc said no name the schema failed is normalised; a failed name of a name's length is.

## Distillation

2026-12-26: into [data portability](../../architecture/data-portability.md) (the number limit, what a damaged or hostile file cannot do, the export of a lot's change time, the constants). The index row reads Frozen; there is no plan to retire.
