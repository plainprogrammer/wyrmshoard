# Verification: Feature 154, a move or return sent twice acts once

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests.

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `57827077..5e11d862`, run by reading only, with test runs on hold: 0 critical, 0 important, 7 minor. Five were fixed in `35bbeb2d`, in one pass, not reviewed again.

| Finding | Outcome |
|---|---|
| Three sections of the area doc did not point at the new rule | They point at "Sending a move or return twice" |
| What To holds on an "already there" refusal had changed with no example on it | `lot_moves_spec.rb` asserts it |
| Nothing showed the return sentence said once for several changed lots | An example with two changed lots |
| Three of the overlapping-send examples stub a request that has read nothing yet | The helper's comment says so: those three writes read the lot only inside themselves |
| The specs named the sentences' sources, not the one place the pages take them from | They assert `Lot::StaleSend`'s constants |
| The distillation log reads "spec 154's pull request" | Kept: the run's coordinator fills in the number after the merge |
| This file did not exist | Written |

The two new assertions failed against the code each pins (To without the chosen destination; the sentence appended for each lot) and passed with it restored.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the new examples and `move_spec.rb`, the tests written and no code | `bb4e14d0` | 30 examples; failed for the missing keywords and the second send that still moved |
| The crossing's examples before its code, then the two return pages' | `b5004927`, `b9994f31` | 6 of 7 and 7 of 13 failed; the others describe behaviour that already held |
| `bin/rspec` on the move, edit, racing-write and borrowed-lot specs | `b5004927` | 133 examples, 0 failures |
| `bin/rspec` on the crossing, bulk crossing, privacy, result line and drawn-for specs | `b9994f31` | 233 examples, 0 failures |
| `bin/rspec` on the return, departure, wording and deck core specs | `bbe50718` | 201 examples, 0 failures |
| `bin/rspec` on the new examples and the move and deck return specs, after the review's fixes | `35bbeb2d` | 100 examples, 0 failures |
| `bin/rspec` on `spec/system/`'s lot moves, deck zone pickers, lot crossings, select touch floor, household wording on a phone, household design and deck crossings files, a few at a time | `e9c2b591` | 53 examples, 0 failures |
| `bin/ci checks` | `35bbeb2d` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |

`bin/ci fast` was not run on its own: the run's coordinator ruled on 2026-12-26 that the pre-push hook's full `bin/ci`, with every spec, covers it. The pull request's body has that result.

No migration, job, route or export format changed.

## Acceptance criteria

`moves_sent_twice_spec.rb` is in `spec/requests/`; it sends each form as its page drew it.

| Criterion | Evidence |
|---|---|
| AC-1.1 to AC-1.7 | `moves_sent_twice_spec.rb`, "Move copies"; `spec/models/lot/move_spec.rb`, "what the page showed"; `lot_moves_spec.rb` for a destination that is gone |
| AC-1.8 | `moves_sent_twice_spec.rb`, one "as the write reads it" example for each of the four pages |
| AC-2.1 to AC-2.4 | `moves_sent_twice_spec.rb`, "Move to the other collection", both directions |
| AC-3.1 to AC-3.4 | `moves_sent_twice_spec.rb`, "Mark returned" |
| AC-4.1 to AC-4.6 | `moves_sent_twice_spec.rb`, "Return to the household" |

## Found beside it

Add to deck sent twice takes the free copies twice: reproduced with a request example on `57827077`'s code, filed as [#604](https://github.com/plainprogrammer/wyrmshoard/issues/604), and left out of this work (the run's coordinator, 2026-12-26).

## Distillation

2026-12-26, before the pull request: the rules are in [collection and lots](../../architecture/collection-and-lots.md) ("Sending a move or return twice", the re-read invariant, moving copies, moving to the other collection, returning, the named constants, sources and the distillation log) and the two design-system pages `MoveBetweenCollections` and `BorrowedCopies`. The specs index row is frozen, with what it supersedes in specs 032, 139 and 142. `CLAUDE.md` restates none of it. No plan was written, and no decision needs an ADR.
