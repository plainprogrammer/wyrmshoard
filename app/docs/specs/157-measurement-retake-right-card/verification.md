# Verification: Feature 157, a measured capture is filed under the card the page named

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine.

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `57827077..60d20937`, run by reading: 0 blocking, 1 major, 2 minor, 5 nits. The major one was taken in `13a6c9b3`, in one pass, not reviewed again. The rest are deferred.

| Finding | Outcome |
|---|---|
| F1 (major): a store answered by a page that isn't the app's stream could count as stored, or as a refusal | Half held. A redirect to sign-in ends at 406, which already failed, and its example is a characterisation. An HTML page at 422, what a CSRF failure answers, was taken for a refusal and the capture dropped without a word: only the app's Turbo Stream is an answer now (spec 1.0.1), with an example that failed first |
| F2 (minor): a late store failure opens the pane while the collector aims, and replaces the current result's sentences | Deferred |
| F3 (minor): after a redraw, "Store again" shows without its sentence or its file | Deferred |
| F4 (nit): `latest_row` raises on a hand-edited `captured_at` | Deferred |
| F5 (nit): `AbortSignal.timeout` is missing before Safari 16, where every store would fail | Deferred |
| F6 (nit): a Skip drops the choice even when its request fails | Deferred |
| F7 (nit): a picker `change` is taken without checking the input is enabled | Deferred |
| F8 (nit): focus is lost when a focused Retake is replaced | Deferred |

The repository has no coverage tool, so the review mapped the changed branches by reading. With no example: the 60 s store timeout, a Skip during a reading, a Retake tapped with no result showing or the camera stopped, Retake's row read from the markup in the browser after a reload, and `shutter`'s and the queue's guards.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the measurement run's model specs and measurement mode's request specs, before any code | `02f9c1f3` | 38 examples, 0 failures |
| `bin/rspec spec/system/scanner_measurement_spec.rb`, before any code | `02f9c1f3` | 7 examples, 0 failures |
| The new model, request and system examples, each before its code | `9c117d30`, `caa15a5b`, `2ec62e4d` | 6, 6 and 10 failures, each for the missing behaviour (the system ten count one existing example's new words) |
| The example for dropping the held capture, with `store()`'s `this.held = null` removed | `60d20937` | 1 example, 1 failure; the line restored |
| The error-page example, before the review fix | `60d20937` | 1 example, 1 failure |
| `bin/ci checks` | `13a6c9b3` | exit 0 |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `13a6c9b3` | exit 0: 3,564 and 3,819 examples in the two workers, 0 failures, 1 pending |
| `bin/rspec spec/system/scanner_measurement_spec.rb` | `13a6c9b3` | 21 examples, 0 failures |

The full `bin/ci`, with every system spec, runs in the pre-push hook. The pull request's body has that result.

Passed on arrival, so characterisations: AC-3.6's example, AC-1.5's (each failed against a temporary break), the request guard for AC-4.1, and the two named above.

## Nothing a collector sees changes (AC-4.1, AC-4.2)

- `/scanner` was rendered for a signed-in collector with measurement mode off and on, once with `scanners/_scanner.html.erb` as on `main` (`57827077`) and once as on the branch (`301015f2`). With the CSP nonce, the CSRF token and the asset digests masked, the two pages are identical both times.
- The only file of `app/javascript/` that differs from `57827077` is `controllers/measurement_controller.js`.
- The only stylesheet that differs is `wyrms_hoard/additions.css`, and its rules match only `.c-scan__run`, `.c-scan__run-next`, `.c-scan__run-rest`, `.c-scan__bottom--measure` and `.c-scan__retake`, which measurement mode's markup alone carries.

## Acceptance criteria

`scanner_measurement_spec.rb` is in `spec/system/`, `measurements_spec.rb` in `spec/requests/scanner/`, `measurement_run_spec.rb` in `spec/models/scanner/`.

| Criterion | Evidence |
|---|---|
| AC-1.1 | `measurements_spec.rb`, the button's words; `scanner_measurement_spec.rb`, the next row in the button and the select |
| AC-1.2 | `scanner_measurement_spec.rb`, a chosen row across a redraw, until a Skip |
| AC-1.3 | `scanner_measurement_spec.rb`, the next row named while a store is held |
| AC-1.4 | `measurements_spec.rb` and `scanner_measurement_spec.rb`, "All done" and "Choose a card" |
| AC-1.5 | `scanner_measurement_spec.rb`, the boxes at 360px with a 13-character file, the torch and the sitting open |
| AC-2.1 to AC-2.4 | `measurements_spec.rb`, Retake hidden, drawn and redrawn; `scanner_measurement_spec.rb`, Retake and the capture after it; `measurement_run_spec.rb`, the latest capture |
| AC-2.5 | `scanner_measurement_spec.rb`, Retake disabled while a reading is held |
| AC-3.1 | `scanner_measurement_spec.rb`, a row chosen during the reading, after a tap and after a photo pick |
| AC-3.2 | `scanner_measurement_spec.rb`, both ways a reading fails |
| AC-3.3 | `scanner_measurement_spec.rb`, no card chosen, with a pane and without |
| AC-3.4 | `scanner_measurement_spec.rb`, three held stores, the first failed |
| AC-3.5 | `scanner_measurement_spec.rb`, "Store again", the held capture dropped by a later store, a signed-out store and an error page |
| AC-3.6 | `scanner_measurement_spec.rb`, a refused strip |
| AC-4.1, AC-4.2 | the section above; `measurements_spec.rb`, the collector's page guard |

## Deviations

- Spec 157 is 1.0.1: only the app's Turbo Stream answers a store (implementation review).

## Not done

- `script/scanner/photo_run.rb` was not run (it needs a running server and a corpus of photos). The markup it reads is unchanged by reading, and the photo-pick example covers how a picked photo takes the target.
- No device was used. The fit at 360px was measured in headless Firefox with the bundled fonts.

## Distillation

2026-12-26: the current rules went into [`scanner.md`](../../architecture/scanner.md) (the glossary, measurement mode, the named constants, the accepted limits, Sources and the log) and the design system's [`Scanner.md`](../../design-system/components/Scanner.md). The index row reads Frozen with the plan's retirement owed. No ADR.
