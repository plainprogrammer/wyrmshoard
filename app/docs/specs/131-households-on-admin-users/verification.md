# Verification: Feature 131, households on the admin users page

Verified on 2026-12-25, in the worktree, on the maintainer's macOS development machine, while other worktrees were running tests (1-minute load averages from 3 to 54).

## Implementation review

SPEC-ALIGNED. A read-only review on Opus at high effort, of `0fb3500e..efacc2d2`, run by reading only: 0 blocking, 0 major, 4 minor. All four were fixed in `c408f698`, in one pass, not reviewed again.

| Finding | Fix |
|---|---|
| The page read users, memberships and households apart, so a join or a delete that committed between the reads could leave a user with no household, and a 500 | `User.eager_load`, one joined statement; an example asserts it |
| No example proved the order of households: the one that compared two names would pass without `downcase` | An example with "ada", "Bea", "Zed", "élan" and "Émile"; it fails with `downcase` removed |
| The narrow layout from 640 to 899px went beyond the spec, dropped the Households table's "Members" column too, and had no example | The rule covers the users table only (`c-admin__users`); an example at 820px; listed below for the maintainer |
| The design system's App additions list lacked this spec's classes | Added |

The reviewer also named what it couldn't judge: whether a row's menu draws over the Households table. An example now opens the last row's menu and follows its "Delete…".

## Commands

| Command | At | Result |
|---|---|---|
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`), before any code | `44525842` | exit 0: 6,422 examples, 0 failures, 1 pending |
| `bin/rspec spec/requests/admin/users_households_spec.rb`, tests written and no code | before `c30f48e7` | 17 examples, 11 failures. The 6 that passed hold behaviour that must not change |
| `bin/rspec spec/system/admin_users_households_spec.rb`, before the CSS | before `4cf0cd2d` | the sideways-scroll example failed at 375px, 700px and 1280px |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `029f2c4c` | exit 0: 6,438 examples, 0 failures, 1 pending |
| `bin/ci checks` | `029f2c4c` | exit 0 |
| `bin/rspec spec/requests/admin spec/requests/households_reads_spec.rb spec/design_system_files_spec.rb`, and the four system specs that visit the admin users pages, after the review's fixes | the specs and code of `c408f698` | 223 examples, 0 failures |
| `bin/ci checks` | `c408f698` | exit 0: RuboCop, YARD, the comment ratchet, Brakeman, the audits, the licence and old-name checks, the released-migrations guard |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` | `c408f698` | exit 0: 6,440 examples, 0 failures, 1 pending |
| `bin/ci checks`, after merging `origin/main` (`1d8693ea`: specs 127, 133 and 134); the conflicts were in the specs index, the tenancy area doc and the design system README, both sides kept | `adf2d59b` | exit 0 |
| `bin/rspec` on the admin request specs, the household, sign-in and user specs the merge touches, spec 127's wording and drawn-for specs, the design system guard and two system specs, in one process | `adf2d59b` | 436 examples, 0 failures |

The full `bin/ci`, with every system spec, runs in the pre-push hook; the pull request's body has its result. No migration, route, parameter or job changed, so `bin/upgrade-smoke` is left to CI's image job.

The pages were also read by eye, in screenshots at 390px, 700px, 820px and 1280px, light and dark. That is how the mid-word breaks at 820px were found.

## Acceptance criteria

`users_households_spec.rb` and `users_spec.rb` are in `spec/requests/admin/`; `admin_users_households_spec.rb` is in `spec/system/`.

| Criterion | Evidence |
|---|---|
| AC-1.1 | `users_households_spec.rb`, "names each user's household" and "marks a user who is alone in their household, and no other" |
| AC-1.2 | the same file, "has a row for each, by name, with its members as they joined and its copies" and "repeats the members under the name, and leaves each user's own copies alone" |
| AC-1.3 | the same file, "is absent while no household has a household collection" |
| AC-1.4 | the same file, "tells two households with one name apart by their members" |
| AC-1.5 | the same file, "counts the copies, and not the proxies or the wish" and "shows none of them by name, and links only to the users' pages" |
| AC-1.6 | the same file, "calls a user without the admin flag \"User\", never \"Member\"" |
| AC-1.7 | the same file, "answers a household's manager who is not an admin with 404" |
| AC-1.8 | the same file, "runs the same number of queries however many users and households there are" |
| AC-1.9 | `admin_users_households_spec.rb`, "never scrolls sideways, on a phone or a wide screen" and "shows each listed household's name, members and copies at 360px" |
| AC-2.1 | `users_households_spec.rb`, "says the household goes with its only member, and it does" and "names the household by its stored name and deletes it with its empty collection"; `users_spec.rb`, the confirmed delete |
| AC-2.2 | `users_households_spec.rb`, "says nothing of the household for a member of one with others, and keeps it" and "for a manager beside another" |
| AC-2.3 | the same file, "shows no copies for it" and "keeps refusing the delete in spec 123's words"; `users_spec.rb`, the two refusals |

## For the maintainer

- P1 to P3 of the spec were ruled by the coordinator under the maintainer's delegation, and may be vetoed.
- From 640 to 899px of container the users table shows each user's email address, role and household under their name, not in columns, because the five columns broke a word and an address in the middle at 820px. The spec didn't say so.
- The spec supersedes in part specs 004, 090, 113, 120, 122 and 123, as far as the admin users page and its delete confirmation.

## Distillation

2026-12-25, before the pull request: the rules are in [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (glossary, the operator's invariant, the cross-account reads, the admin users page, decisions, sources and the distillation log) and in the design system (`AdminUsers` and its App additions line). The specs index row is frozen by both, the area list names spec 131, and `CLAUDE.md` points to the area doc. No plan was written, and no decision needs an ADR.
