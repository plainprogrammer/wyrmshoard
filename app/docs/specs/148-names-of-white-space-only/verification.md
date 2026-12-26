# Verification: Feature 148, a user's or household's name can be seen

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests (1-minute load averages from 9 to 21).

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `05b26047..a72a0546`, run by reading and two read-only checks: 0 blocking, 0 major, 3 minor, 4 nits. All seven were fixed in `8d216875`, in one pass, not reviewed again.

| Finding | Outcome |
|---|---|
| The command's refusal test could not fail without the transaction, and its exit status and an instance with users were untested | The setting starts open, so a lost rollback shows; an example with users and a rake example added |
| AC-2.3, AC-4.2 and AC-5.3 were judged in the module only, nothing wrote such a name | Sign-up, admin edit and rename write them and compare the stored name |
| The AC-6.8 sweep exported the member's own collection and deleted from an ordinary household | It exports the household collection and reads `household_name`; the deleted user's household has a refused name |
| `Household.name_for` still read as the whole naming of a household of one; `MAX_LENGTH` had no reason; a title and the spec's document list missed an entry | Fixed |

With the command's transaction removed and a second name cleaner added to `User`, the strengthened examples failed; both files were then restored.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the user, household, registration and leaving specs, before any code (the baseline; `bin/ci fast` was on hold) | `043b4934` | 80 examples, 0 failures |
| `bin/rspec spec/requests/names_spec.rb`, the tests written and no code | `043b4934` | 29 examples, 15 failures, each for the missing rule |
| The same with the paste leftovers' tests, then the direction controls' tests, each before its code | `61a85112`, `3a8a2fcc` | 4 and 7 failures, each for the missing part |
| `bin/rspec spec/system/household_rename_spec.rb` | `a72a0546` | 4 examples, 0 failures |
| `bin/rspec` on the name, user, household, registration, departure, admin, backfill and upgrade-check specs, with the rake task's | before `8d216875` | 489 examples, 0 failures; then `names_spec.rb`, after two lint changes: 43 examples, 0 failures |
| `bin/ci checks` | `8d216875` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |

`bin/ci fast` was not run on its own: it was on hold while sibling branches pushed, and the coordinator ruled that the pre-push hook's full `bin/ci`, with every spec, covers it. The pull request's body has that result.

No migration or job changed, so `bin/upgrade-smoke` is left to CI's image job. The household of one's naming rule, which the released backfill and the upgrade check repeat in SQL, is unchanged.

## Acceptance criteria

`names_spec.rb` is in `spec/requests/`, `display_name_spec.rb` in `spec/models/concerns/`.

| Criterion | Evidence |
|---|---|
| AC-1.1, AC-1.2 | `names_spec.rb`, sign-up, the admin's forms and the rename; `display_name_spec.rb`, the trimmed ends and the length after them |
| AC-2.1, AC-2.2 | `display_name_spec.rb`, every listed character; `names_spec.rb`, the 422s that write nothing |
| AC-2.3 | `display_name_spec.rb`; `names_spec.rb`, stored as typed through each form |
| AC-2.4, AC-2.5 | `names_spec.rb`, no `name` parameter and the operator's command; `spec/tasks/wyrms_hoard_rake_spec.rb`, exit 1 |
| AC-3.1, AC-3.2 | `display_name_spec.rb`; `names_spec.rb` |
| AC-4.1, AC-4.2 | `display_name_spec.rb`; `names_spec.rb`, sign-up and the as-typed writes |
| AC-5.1 to AC-5.3 | `display_name_spec.rb`, each control at each position and the three marks; `names_spec.rb`, the forms |
| AC-6.1 to AC-6.8 | `names_spec.rb`, names written to the row in SQL (`spec/support/name_helpers.rb`): `update_column` sends a value through `normalizes` and would not store an old one |

## Deviations

- Two examples of `spec/models/household/leaving_spec.rb` used a blank stored name to fail a departure halfway. A save that leaves the name alone no longer judges it (decision 8), so they use an invalid saved view instead.

## For the maintainer

- Ruled by the maintainer, 2026-12-26: what is blank and trimmed (R3) and the refusal of direction controls (R4). Ruled by the coordinator under delegation, open to veto (R5):
  - A departure builds the new household's name without control and direction characters, so a stored name never blocks it. A person whose name shows nothing gets a household that reads as "'s household", until it is renamed.
  - The admin's form sends the name, so saving a user whose stored name trims to nothing asks for a name first, even to change only a password.
  - A name pasted inside a pair of direction controls is refused, though they cannot be seen. The refusal reads "Name can't contain hidden text direction characters. Type it again rather than pasting." ("A name can't …" on the Rename page).
- A borrower's name read from an import file, and the household name kept for a removed member's alert, are copies the rule doesn't judge.
- Places and decks have a narrower form of the gap: [#593](https://github.com/plainprogrammer/wyrmshoard/issues/593).

## Distillation

2026-12-26, before the pull request: the rule is in [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (glossary, the invariant for names, the household of one, renaming, sign-up, the errors, the operator's command, named constants, sources and the distillation log) and the Rename errors in the design system's `HouseholdPage`. The specs index row is frozen, with what it supersedes in specs 004, 090 and 143. `CLAUDE.md` restates none of it. No plan was written, and no decision needs an ADR.
