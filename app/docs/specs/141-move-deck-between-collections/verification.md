# Verification: spec 141

2026-12-25, branch `141-move-deck-between-collections`. What ran before the push; the pre-push hook's `bin/ci` and
GitHub CI's run are recorded in the pull request.

## Test-first

Each task's examples were run before its code and seen to fail for the planned reason, with these exceptions.

- T2: the privacy, result-line and deck-file-count edits were made after the code, so they were not seen to fail. An
  unscoped deck lookup in `new`, tried and restored, failed 6 tenancy examples.
- T3: the four pins of `spec/requests/deck_crossing_racing_writes_spec.rb` passed before the change and were not mutated.
  The three controller cases failed first with `ActiveRecord::InvalidForeignKey`.
- T4: every case passed at once, since it pins what already holds. Each was seen to fail under a temporary change (the
  source's rows kept; prices and wishes altered; a 900px block on the confirmation).

The bulk ticks' error was reproduced first as it happens without a deck move: after a plain lot removal,
`bin/rspec spec/models/bulk_selection_spec.rb spec/requests/bulk_mode_spec.rb` gave 58 examples, 3 failures, each
`ActiveRecord::InvalidForeignKey` at `BulkSelection#mark!`. The fix is its own commit, `6f59bbd2`.

## Runs

| Run | At | Result |
|---|---|---|
| `bin/ci checks` | `e5bb420e` | passed |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `e5bb420e` | 6,836 examples (3,520 and 3,316), 0 failures, 1 pending (no process status file on macOS) |
| `spec/system/deck_crossings_spec.rb`, `spec/system/lot_crossings_spec.rb` | `e5bb420e` | 2 examples, 0 failures |
| `spec/requests/drawn_for_forms_spec.rb`, twice in a row (Gate B's condition) | `e5bb420e` | 12 examples, 0 failures, both times |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, after the review fixes | `901f43e1` | 6,837 examples (3,520 and 3,317), 0 failures, 1 pending |
| `bin/ci checks`, after the area docs | `ee2025cc` | passed |

## Acceptance criteria

`model` is `spec/models/deck/crossing_spec.rb`, `page` is `spec/requests/deck_crossings_spec.rb`, `race` is
`spec/requests/deck_crossing_racing_writes_spec.rb`, `state` is `spec/requests/deck_crossing_working_state_spec.rb`,
`system` is `spec/system/deck_crossings_spec.rb`.

| Criterion | Examples |
|---|---|
| AC-1.1, 2.1 | page "offers the move in the deck's menu" |
| AC-1.2, 3.8 | page "offers nothing where households don't show" |
| AC-1.3, 2.2 | page "draws the confirmation"; system |
| AC-1.4 | page "words the contents" |
| AC-1.5 | model "keeps everything a deck is made of", "moves a deck larger than a batch whole" |
| AC-1.6 | page "moves and says so"; system |
| AC-1.7 | model "moves a deck no save would accept", "moves an empty deck" |
| AC-1.8 | model "changes nothing else" |
| AC-1.9 | page "leaves the deck's old addresses answering 404" |
| AC-1.10 | page "the other member uses the moved deck" |
| AC-2.3, 2.4 | model "moves a deck to the member's own collection and back"; page "moves and says so" |
| AC-2.5 | page "lets a household of one take its deck" |
| AC-3.1, 3.2, 3.5 | page "shows the refusal"; model "refuses a taken name and writes nothing", "refuses a full destination" |
| AC-3.3, 3.4 | model "refuses a full destination", "takes a name a zone has" |
| AC-3.6, 3.8a | page "lands a stale page"; model "is refused without the household's stamp" |
| AC-3.7, 3.10 | page "404 for a deck that isn't the working collection's"; model "is 404 for what isn't the source's deck"; `household_privacy_spec.rb` |
| AC-3.9 | page "404 for a wrong direction" |
| AC-3.11 | model "rolls everything back when removing the source fails" |
| AC-3.12 | page "sends a visitor to sign in" |
| AC-4.1 to 4.3, 4.5 | state "another member's sitting, list and selection let go" |
| AC-4.4 | state "Got it's Undo is refused" |
| AC-4.6 | state "a bulk removal's Undo brings the copies back in no location" |
| AC-4.7 | race "the addresses that name the zone behave as for a removed location", "the other writes of a lot and a zone answer as for one that is gone" |
| AC-4.8 | race, all; `spec/models/bulk_selection_spec.rb`; `spec/requests/bulk_mode_spec.rb`. Add to deck as a proxy racing a move is not pinned (review minor 2) |
| AC-4.9 | state "an import preview made before the move…" |
| AC-5.1, 5.3 to 5.5 | state |
| AC-5.2 | page "names the currency when prices paid change meaning" |
| FR-3 | `household_wording_spec.rb`, `household_result_lines_spec.rb`, `deck_core_spec.rb` |

## Read, not run

- The confirmation and the name-taken refusal were rendered in Firefox at 1280px and 390px, light and dark, from the own
  collection to the household's, beside the lot's move page and the design preview: they match, nothing scrolls sideways
  and a 60-character name wraps. The other direction and the 500-limit refusal, which use the same templates, were not
  rendered.
- Races are simulated in one process by running the move inside the other request; no two processes were raced, and no
  timing of a very large deck's write lock was taken against the busy timeout.

## Implementation review

**SPEC-ALIGNED** (spec 1.0.2). 2026-12-25, a read-only review on Opus, high effort, of `4d06908b..e5bb420e`: 0
critical, 1 important, 8 minor. It ran no tests and measured no coverage, since no coverage command is declared. By hand
it named three changed branches no test reaches: number entry's re-raise for a foreign key that failed for another
reason, `BulkSelection#mark!` when every ticked lot has gone, and a second slice of the mover's batches.

- **Important, done (`33b91ee8`):** the area docs and `CLAUDE.md`'s status line, which the plan left to distillation.
- **Minors 3 to 8, fixed (`901f43e1`):** two stale header comments; why `BATCH` is 500; the index row's plan column;
  examples for a move past one batch (seen to fail with the slicing broken, so the third branch above is now reached),
  a rich deck's round trip, "Select all" under a zone's filter and Add a new copy racing a move.
- **Minor 1, deferred, owed its own issue:** when the deck held the collection's only location, number entry's 422 draws
  no Location field, so it shows no sentence; pressing Add again adds the copies with no location. The same happens
  today when the only location is removed (`app/views/collections/number_entries/_line_form.html.erb`).
- **Minor 2, deferred:** Add to deck as a proxy, racing a move, answers 422 "isn't of the deck's collectible". Nothing
  is written, which AC-4.8 allows, but the sentence is wrong for the cause.

## Distilled

2026-12-25: into [collection and lots](../../architecture/collection-and-lots.md) (the deck's move, what lets go, the
racing writes) and [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the crossing's second caller),
the design system's `MoveBetweenCollections` and households section, the spec index and `CLAUDE.md`'s status line. No
ADR: the decisions of lasting weight are ADR 0038's. Plans owed by other merged specs were not retired here: this branch
changes only its own index row.
