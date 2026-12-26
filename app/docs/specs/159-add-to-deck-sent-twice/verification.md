# Verification: Feature 159, Add to deck sent twice acts once

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests.

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `712dc380..57ded088`, run by reading only, with test runs on hold: 0 critical, 1 important (a false statement in the documents), 3 minor. All four were fixed in `e638465a`, in one pass, not reviewed again.

| Finding | Outcome |
|---|---|
| The area doc and the spec's Out of Scope said number entry and the scanner add again when sent again; both add once for each line or reading key | Both say so now (spec 1.0.1) |
| The specs index row named the wrong area doc section | It names "Sending Add to deck twice" |
| Nothing held the hidden fields to plain digits | An example with 1,000 free copies, and one for a proxy at the cap; a delimited field fails both |
| The two shared sentences didn't say Add to deck uses them | Their comments do |

The review also named two branches with no example, a choice's field left out and the proxy cap reached from Add to deck; both have one now.

It did not judge a browser's own behaviour (Back, Turbo's cached page, a double click without scripting) or two requests on separate connections: the examples send the form as the page drew it, and the overlapping send is made on one connection just before the write opens. The guard rests there on SQLite's immediate transactions.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the Add to deck, borrow and neighbouring specs, before any code | `698fa705` | 275 examples, 0 failures |
| The new examples before each story's code | `698fa705`, `b237eee6`, `12701a3b` | 6 of 10, 4 of 18 and 6 of 26 failed, the second send still acting; the others describe behaviour that already held |
| `bin/rspec` on the sent-twice, Add to deck, deck model, borrow, household and catalog specs, with Story 3's code | before `992793d4` | 580 examples, 2 failures: #590's race examples hooked the step before the proxy's write, which the number's reading no longer is |
| The same hook moved to the write's opening call | `992793d4` | 40 examples of its file and the new one, 0 failures; without the zone's second lookup both proxy rows fail |
| `bin/rspec spec/system/deck_additions_spec.rb spec/system/card_page_decks_spec.rb` | `57ded088` | 35 examples, 0 failures |
| `bin/rspec` on the sent-twice, Add to deck, deck model and mid-request specs, after the review's fixes | `e638465a` | 288 examples, 0 failures |
| `bin/ci checks` | `e638465a` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |

`bin/ci fast` was not run on its own: test runs were on hold for another worktree's push, and the run's coordinator ruled on 2026-12-26 that the pre-push hook's full `bin/ci`, with every spec, covers it. The pull request's body has that result.

No migration, job, route or export format changed.

## Acceptance criteria

`deck_additions_sent_twice_spec.rb` is in `spec/requests/`; it sends each form as its page drew it.

| Criterion | Evidence |
|---|---|
| AC-1.1, AC-1.2, AC-1.4 to AC-1.9 | `deck_additions_sent_twice_spec.rb`, "My copies"; another account's zone is also `deck_additions_spec.rb`'s |
| AC-1.3 | `deck_additions_sent_twice_spec.rb`, "Household copies, in the household collection" |
| AC-1.8 | one "as the write reads it" example for each of the three choices |
| AC-2.1 to AC-2.5 | `deck_additions_sent_twice_spec.rb`, "Borrow from the household collection" |
| AC-3.1 to AC-3.6 | `deck_additions_sent_twice_spec.rb`, "A proxy" |

## Found beside it

The deck page's own Add proxy records again when sent twice: reproduced with a request example, filed as [#613](https://github.com/plainprogrammer/wyrmshoard/issues/613), and left out of this work (the run's coordinator, 2026-12-26).

A refused page can check a lone proxy radio with the number kept, after the first send took every free copy, so one more press records proxies. It predates this work (spec 071 decision 9) and is an accepted limit in the spec; the run's coordinator is putting it to the maintainer.

## Distillation

2026-12-26, before the pull request: the rules are in [collection and lots](../../architecture/collection-and-lots.md) ("Sending Add to deck twice", the re-read invariant, the card page's Add to deck and borrowing paragraphs, sources and the distillation log) and the design system's `AddToDeck`, written with the build. The specs index row is frozen, with what it supersedes in specs 071 and 142 in both directions. `CLAUDE.md` restates none of it. No plan was written, and no decision needs an ADR.
