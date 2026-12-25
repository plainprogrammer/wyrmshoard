# Verification: Feature 143, rename a household

Verified on 2026-12-25, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests (1-minute load averages from 8 to 16).

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `4e687120..8070ee7c`, run by reading only: 0 critical, 0 important, 3 minor. The two documentation errors were fixed in `948c51a5`, in one pass, not reviewed again; the third is deferred.

| Finding | Outcome |
|---|---|
| The tenancy area doc said a manager who has moved to another household renames nothing, though one who by then manages another household renames that one, as its accepted limits say | The sentence now says so |
| The specs index row for spec 130 began its "Superseded by" cell with a stray full stop | Removed |
| `String#strip` trims ASCII white space only, so a no-break space stays at a name's end and a name of one zero-width space passes "required" | Deferred to [#584](https://github.com/plainprogrammer/wyrmshoard/issues/584): spec 143 decision 4 takes the user name's rule |

## Commands

| Command | At | Result |
|---|---|---|
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`), with the spec committed and no code | `c6f79390` | exit 0: 6,682 examples, 0 failures, 1 pending |
| `bin/rspec` on the rename request spec and the model, helper, promotion, households and drawn-for specs, tests written and no code | `c6f79390` | 88 examples, 31 failures, each for the missing feature |
| `bin/rspec spec/requests/household_rename_spec.rb`, the page before it was given its value | before `f1cc0a99` | a name of spaces left the field holding them, not the empty name |
| `bin/ci checks` | `8070ee7c` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |
| `bin/rspec` on the eight system specs of households, roles, departures, the admin users households and the household's wording and scanner | `8070ee7c` | 69 examples, 0 failures |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `8070ee7c` | exit 0: 6,712 examples, 0 failures, 1 pending |
| `bin/ci checks`, after merging `origin/main` (`673aeb83`, spec 144; no conflicts) | `4312b0cb` | exit 0 |
| `bin/rspec` on the household model, request, helper and system specs, the admin request specs and the drawn-for specs, in one process | `4312b0cb` | 651 examples, 0 failures |

`948c51a5` and this record change documents only. The full `bin/ci`, with every system spec, runs in the pre-push hook; the pull request's body has its result. No migration or job changed, so `bin/upgrade-smoke` is left to CI's image job.

The household page and the Rename page were also read by eye, in screenshots at 390px and 1280px, light and dark, the wide Rename page with its "Enter a name." error.

## Acceptance criteria

`household_rename_spec.rb` is in `spec/requests/` unless "browser" says `spec/system/`.

| Criterion | Evidence |
|---|---|
| AC-1.1 to AC-1.3 | `household_rename_spec.rb`, the household page and Rename page examples; browser, the rename journey; `households_spec.rb`, the unchanged query count |
| AC-1.4 | `household_rename_spec.rb`, the save, and the new name to every member, over the household collection and to an admin; `spec/models/household_spec.rb`, `.rename_by` |
| AC-1.5 to AC-1.8 | `household_rename_spec.rb`, the unchanged name, the two refusals, the shared name and a manager alone |
| AC-2.1 | `household_rename_spec.rb`, "who may not"; `household_spec.rb`, a plain member |
| AC-2.2 | `household_spec.rb`, a manager who stepped down or moved since they were read, with the query cache on and a second connection writing |
| AC-2.3, AC-2.4 | `household_rename_spec.rb`, sign-in and the parameters |
| AC-3.1 | `household_promotion_spec.rb` and `spec/helpers/households_helper_spec.rb`, the whole sentence |
| AC-3.2 | `household_rename_spec.rb`, no switch and no kind; `drawn_for_forms_spec.rb` |
| AC-3.3 | browser, at 345px and 361px, and the line under the collection switch at 700px (spec 1.0.1: it is hidden below 640px) |

## For the maintainer

- P1 to P4 of the spec were ruled by the coordinator under the maintainer's delegation, and may be vetoed. P1 first: a person alone can't name the household from its page before the first invitation is used, though the address `/household/edit` works.
- The line under the collection switch, which names the household, is not drawn below 640px, so on a phone a member never sees the name there. That is `CollectionSwitch`'s rule, unchanged here.
- A name trims ASCII white space only and may be an invisible character, for a household as for a user ([#584](https://github.com/plainprogrammer/wyrmshoard/issues/584)).
- The spec supersedes in part specs 120 and 130: the household page now has "Rename", and the Make manager sentence names renaming again.

## Distillation

2026-12-25, before the pull request: the rules are in [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (scope, glossary, the invariant, the household page, renaming and where the old name still shows, the Make manager sentence, the accepted limits, sources and the distillation log) and in the design system (`HouseholdPage`, its previews and "What is live"). The specs index row is frozen by both, the area list names spec 143, and `CLAUDE.md` points to the area doc. No plan was written, and no decision needs an ADR.
