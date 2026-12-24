# Verification: 118 Add by Number to the Wish List

Run by the controller on 2026-12-24 at `59e17f7d` (merge base with `origin/main`: `59894c69`), on the macOS development machine.

## Runs

| Command | Result |
|---|---|
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | exit 0; 2547 + 2968 = 5515 examples, 0 failures, 1 pending (`process_memory_spec`, Linux only) |
| `bin/ci checks` | exit 0; every step passed, the migration guard and the comment ratchet among them |
| `bin/rspec` on `number_entry_spec.rb`, `small_controls_touch_floor_spec.rb`, `select_touch_floor_spec.rb`, `select_label_gap_spec.rb` (`spec/system/`) | exit 0; 50 examples, 0 failures (seed 18565) |

Not run here: the rest of `spec/system/` (the full `bin/ci` runs at the push, under a slot) and `bin/upgrade-smoke` (a container engine job; CI runs it).

## Criteria

`model` is `spec/models/number_entry_wishlist_spec.rb`, `form` is `spec/models/number_entry/line_form_spec.rb`, `request` is `spec/requests/number_entry_wishlist_spec.rb`, `system` is `spec/system/number_entry_spec.rb`.

| Criterion | Proof |
|---|---|
| AC-1.1 | request (the control, Collection pressed, the set field's focus) |
| AC-1.2 | request (kept choices), system (`to=wishlist`, no Location field, the number field's focus) |
| AC-1.3 | request (choice buttons, line form, language form, Undo, "Change set", the set form's redirect) |
| AC-1.4 | request, system (the place comes back on Collection) |
| AC-1.5 | request (the page and a submission), model (`NumberEntry.destination`) |
| AC-1.6 | request (full page loads, form by form) |
| AC-1.7 | system (360px frame), `small_controls_touch_floor_spec.rb` (both number entry rows) |
| AC-1.8 | form, request |
| AC-2.1, AC-2.2 | request, model, system |
| AC-2.3 | model, request |
| AC-2.4, AC-2.5 | model |
| AC-2.6 | form, request |
| AC-2.7 | form, request |
| AC-2.8, AC-2.9 | model, request |
| AC-2.10 | form, request |
| AC-2.11 | request |
| AC-3.1 to AC-3.3 | model, request (3.1, 3.2) |
| AC-3.4 | model (each way a wish can change), request (the tag, the 422) |
| AC-3.5 | model |
| AC-3.6 | request (another account); a line cleared by Done is the same lookup, covered by `spec/requests/number_entries_spec.rb` (spec 026 AC-3.8) |
| AC-3.7, AC-3.8 | request |
| AC-3.9 | `spec/migrations/add_destination_to_number_entry_lines_spec.rb`; `script/upgrade/seeds/next.rb` gains a wish line |
| AC-3.10 | request |
| NFR Accessibility | request (the Undo's name, the named group) |
| NFR Performance | model and request (query counts for lists of 1 and 20) |
| NFR Security, Reliability | request (404 across accounts), model (cap: nothing written) |
| Documents that change | `collection-and-lots.md`, `NumberEntry.md`, `ViewSwitch.md`, the specs index row, `CLAUDE.md` (read against the diff) |

## Implementation review

SPEC-ALIGNED: 0 Critical, 0 Important, 5 Minor (all fixed).

A read-only review on Opus at high effort, of `59894c69..d8ba50d4`, by reading only: it ran no tests. Every criterion has a test.

| Finding | What | State |
|---|---|---|
| M1 | The migration's table copy reset `number_entry_lines`' id sequence, so an Undo from a tab left open across the upgrade could take back a newer line | Fixed (`ef10b51f`), failing first: 2 of the migration spec's 4 examples |
| M2 | `releasing.md`'s Upgrade notes didn't name the migration | Fixed (`c1fe575b`) |
| M3 | No test pinned that the wish rolls back when the line's insert fails | Fixed (`07750568`), failing with the transaction removed |
| M4 | The AC-2.7 request example checked only status and counts | Fixed (`07750568`), with the two untested branches the review named |
| M5 | A class comment broke mid-sentence | Fixed (`07750568`) |

The fixes were not reviewed again. After them, at `07750568`, `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` ran 2549 + 2972 = 5521 examples, 0 failures, 1 pending, and `bin/ci checks` passed. They change no view or stylesheet, so the system results above stand.

Declined by the review: truly concurrent requests (SQLite's IMMEDIATE transactions and the line key's unique index cover them, untested with two threads), the rendered look beyond the system specs, the import and export behaviour (#490), and `bin/upgrade-smoke` (CI's).

## Distillation

2026-12-24: the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (number entry, the wish list, named constants, decisions, sources and its distillation log, written with the implementation in T5 and read again here); the design system's `NumberEntry.md` and `ViewSwitch.md` changed with it. The specs index shows spec 118 frozen with its plan's retirement owed, and the supersessions on the rows of 026, 034, 065, 094 and 110. No ADR. `data-portability.md` and `docs/export-format/` are #490's.
