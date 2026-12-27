# Verification: Feature 165, Add proxy sent twice acts once

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests.

## Implementation review

SPEC-ALIGNED with its one important finding fixed. A read-only review on Opus of `18f91915..69d4328f`, run by reading only: 0 critical, 1 important, 6 minor, no code defect and no new branch without an example. All seven were fixed in `a9a05f67`, in one pass, not reviewed again. The reviewer's own words were "not SPEC-ALIGNED yet" because of the important finding, and "SPEC-ALIGNED" once it was fixed.

| Finding | Outcome |
|---|---|
| The supersession was recorded on spec 165's index row alone, not on spec 068's | Both rows say it now |
| Two documents narrowed the supersession's condition to a second send | Both add "or a send whose row changed since its page was drawn" |
| The controller's comment on the foreign key rescue was stale | It says the rescue is a backstop |
| `#save`'s comment gave the savepoint as the reason no write can come between | It names the immediate transaction, and the sentence a stale send gets |
| `CHANGED`'s comment and its constants row left this form out | Both name it |
| The retry example's comment said it tested the savepoint, which SQLite wouldn't show | It says what it tests |
| AC-1.9 didn't assert whose page the refusal returned | It does |

It did not run anything, and did not judge a browser's own behaviour or two requests on separate connections.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the proxy, mid-request, racing, tenancy and Add to deck sent-twice specs, before any code | `18f91915` | 84 examples, 0 failures |
| The issue's request example, one form sent twice, before any code | `18f91915` | failed: 303 for the second send, the zone holding 4 |
| Story 1's examples before its code | `6170d33d` | 8 of 11 failed, the second send still acting; the other three describe behaviour that already held |
| The same, with the code, beside the specs above | before `0419e74a` | 95 examples, 0 failures |
| The two AC-1.7 examples without the zone's second lookup | before `0419e74a` | both fail |
| Story 2's examples with the count taken over every finish | before `c29fed79` | AC-2.1 and AC-2.2 fail; with the finish's count, 18 examples, 0 failures |
| `bin/rspec` on `spec/system/deck_proxies_spec.rb`, `deck_page_spec.rb` and `deck_proxy_replacements_spec.rb` | `69d4328f` | 64 examples, 0 failures |
| `bin/rspec` on every `spec/requests/deck*_spec.rb`, `spec/models/deck`, `spec/deck_core_spec.rb` and the borrowed-lot spec | `69d4328f`, and again at `a9a05f67` | 664 examples, 0 failures both times |
| `bin/ci checks` | `a9a05f67` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |

The whole suite was not run here: the pre-push hook's full `bin/ci` covers it, and the pull request's body has that result.

No migration, job, route, export format or user-facing sentence changed.

## Acceptance criteria

`deck_proxies_sent_twice_spec.rb` is in `spec/requests/`; it sends each form as its page drew it.

| Criterion | Evidence |
|---|---|
| AC-1.1 to AC-1.6, AC-1.8 | `deck_proxies_sent_twice_spec.rb`, "a second send of one form" |
| AC-1.7 | a removed deck in the same block; a deck moved between collections in "in the household collection" |
| AC-1.9 | "in the household collection" |
| AC-2.1 to AC-2.5 | `deck_proxies_sent_twice_spec.rb`, "nothing else is refused" |
| The unique-index retry inside the new transaction (Gate A note) | `spec/models/deck/proxy/addition_spec.rb` |

## Not verified

A browser's own behaviour (Back, Turbo's cached page, a double click without scripting) and two requests on separate connections: the overlapping send is made on one connection just before the write opens, and between connections the guard rests on SQLite's immediate transactions.

## Distillation

2026-12-26, before the pull request: the rules are in [collection and lots](../../architecture/collection-and-lots.md) ("Sending Add proxy twice", the re-read invariant, the proxy table's Add row, the named constants, sources and the distillation log) and the design system's `AddProxy` with its two previews, written with the build. The specs index row is frozen, with what it supersedes in spec 068 in both directions. `CLAUDE.md` restates none of it. No plan was written, and no decision needs an ADR.
