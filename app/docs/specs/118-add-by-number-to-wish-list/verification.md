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
