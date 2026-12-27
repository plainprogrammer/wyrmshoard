# Verification: Feature 167, A refused Add to deck leaves the choice to the collector

Verified on 2026-12-26, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests.

## Implementation review

SPEC-ALIGNED. A read-only review on Opus of `642e23fe..d6b612a3`, run by reading only: 0 critical, 0 important, 5 minor. All five were fixed in `d8f70629`, in one pass, not reviewed again.

| Finding | Outcome |
|---|---|
| The fresh-page example did not check that a printing with no finish has its radio checked | It does |
| The two household examples of the second send did not assert the 422 | They do |
| An area doc sentence could be read as "one of the options is chosen" | It says a lone option is chosen |
| `#chosen`'s comment did not say why it asks both what was sent and what was refused | It does |
| Two context names read "with 1 finishes" and "with 0 finishes" | "with one finish", "with no finish" |

It did not run anything, and did not judge whether a browser stops a send with no radio chosen.

## Commands

| Command | At | Result |
|---|---|---|
| `bin/rspec` on the Add to deck request, sent-twice and model specs, `borrow_spec.rb` and `household_wording_pages_spec.rb`, before any code | `9ecd4452` | 118 examples, 0 failures |
| The new and changed examples, before the code | `9ecd4452` | 96 examples, 10 failures: the lone proxy came back checked, and the page's form, sent as drawn, recorded proxies |
| The five files, with the code | before `67b5f9bd` | 127 examples, 0 failures |
| `bin/ci checks` | the tree committed as `d6b612a3` | exit 0 |
| `bin/ci fast` | `d6b612a3` | exit 0, 0 failures |
| `bin/rspec` on `spec/system/deck_additions_spec.rb` and `card_page_decks_spec.rb` | `d6b612a3` | 35 examples, 0 failures |
| `bin/rspec` on the Add to deck request, sent-twice and model specs, and `bin/rubocop` on the changed files | the tree committed as `d8f70629` | 96 examples, 0 failures; no offences |

The whole suite was not run here: the pre-push hook's full `bin/ci` covers it, and the pull request's body has that result.

No migration, job, route, export format or user-facing sentence changed.

## Acceptance criteria

| Criterion | Evidence (`spec/requests/`) |
|---|---|
| AC-1.1, AC-1.2 | `deck_additions_sent_twice_spec.rb`, "A printing with one finish or none, every free copy taken by the first send", for one finish and for none; `deck_additions_spec.rb`, "offers only the proxy once nothing is free any more" |
| AC-1.3 | `deck_additions_sent_twice_spec.rb`, "Borrow from the household collection", "with a printing of one finish" |
| AC-1.4 | `deck_additions_sent_twice_spec.rb`, "Household copies, in the household collection", "with a printing of one finish" |
| AC-1.5 to AC-1.7, AC-2.2 | `deck_additions_spec.rb`, "a refused page with one option" |
| AC-2.1 | `deck_additions_spec.rb`, "chooses the only option when one is left" |

## Changed examples

Two existing examples expected the old behaviour and were changed on purpose (the coordinator's approval at Gate A): `spec/requests/deck_additions_spec.rb`, "offers only the proxy once nothing is free any more, chosen, after the refusal", and `spec/models/deck/addition_spec.rb`, "keeps what was submitted as the chosen option, unless it is no longer one".

## Not verified

A browser's own refusal to send the redrawn form with no radio chosen: every radio is `required` in the view, but no browser example sends that page. The server's 422 for such a send is covered (AC-1.2).

## Distillation

2026-12-26, before the pull request: the rules are in [collection and lots](../../architecture/collection-and-lots.md) (the card page's Add to deck, the limits of "Sending Add to deck twice", sources and the distillation log) and the design system's `AddToDeck` and `ChoicePage`, written with the build. The specs index row is frozen, with what it supersedes in specs 071 and 159 in both directions. `CLAUDE.md` restates none of it. No plan was written, and no decision needs an ADR.
