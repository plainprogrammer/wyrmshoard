# Verification: 162 A Household Has a Plan

Date: 2026-12-26. Branch `162-household-plan`, `origin/main` at `642e23fe` merged in.

## Runs

| Run | At | Result |
|---|---|---|
| Full `bin/ci` (checks and the whole suite, system specs included) | `754dd191` | 8412 examples, 0 failures, 2 pending |
| `bin/ci checks` | `99475238` | passed |
| `bin/ci fast` (every spec outside `spec/system/`) | `99475238` | 7528 examples, 0 failures, 1 pending |
| The affected request and system files after the review fixes | `99475238`'s tree | 262 examples, 0 failures |

`99475238` changes a stylesheet, specs and documents after the full run. The pre-push hook runs the full `bin/ci` on the
pushed commit, and GitHub runs the suite again.

## Acceptance criteria

The spec files are under `spec/`: **P** `requests/admin/users_plans_spec.rb`, **C**
`requests/admin/users_plan_column_spec.rb`, **R** `models/household/plan_reading_spec.rb`, **M**
`models/household/plan_change_spec.rb`, **G** `models/household/plan_spec.rb`, **S** `system/admin_users_plans_spec.rb`,
**Mig** `migrations/add_plan_key_to_households_spec.rb`.

| AC | Evidence |
|---|---|
| 1.1 | C "names each user's plan" |
| 1.2 | C "offers Change plan on every row, the admin's included" |
| 1.3 | P "shows the household, its members and the five plans…"; C (each row's link) |
| 1.4 | P "sets the plan and says so"; C "shows a changed plan on every member's row" |
| 1.5 | P "writes nothing when the plan is the one it had" |
| 1.6 | P "refuses no plan or an unknown one", "ignores ids and roles in the body"; M |
| 1.7 | P "changes nothing when the user has since left the household", "…without the page's stamp"; M (moved since the membership was read) |
| 1.8 | P "answers a manager who is not an admin with 404", "sends a visitor to sign in" |
| 1.9 | P "answers an id no user has with 404" |
| 1.10 | P "shows nothing a collection holds" |
| 1.11 | C "runs no more queries for plans, however many households" |
| 1.12 | S (no sideways scroll, names and limits readable) |
| 1.13 | C "shows Unknown…"; P "shows an unknown stored key and stores a known one over it"; G (exact match) |
| 2.1 | G, the values written as literals |
| 2.2 to 2.6 | R |
| 3.1 | Mig, both examples |
| 3.2, 3.3, 3.5 | P |
| 3.4 | R "keeps the stored key across a switch of the mode" |
| 4.1, 4.3 | C |
| 4.2 | P "answers 404 with hosted mode off"; `routing/routes_spec.rb` |

## The down migration

The migration reverses with `ALTER TABLE households DROP COLUMN plan_key`. **Mutation check:** with `down` changed to
`remove_column :households, :plan_key`, Mig failed after going down and again after going up, with
`household_invitations` expected to hold its row and coming back `[]`; `households`, `memberships` and `accounts` were
unchanged. `down` was restored before the commit.

The older `migrations/create_households_and_memberships_spec.rb` takes the new version down and up with the table it is
on. All of `spec/migrations` and then `models/household_spec.rb` were run in one process, in that order.

## Screenshots

In [`screenshots/`](screenshots/), headless Firefox with factory data, a 390px frame for the phone:

- `users-{wide,phone}-{light,dark}.jpg`: the users page, hosted, with an unknown stored key in one row.
- `plan-{wide,phone}-{light,dark}.jpg`: the plan page.
- `plan-unknown-{wide,phone}-light.jpg`: a stored key the registry lacks.
- `users-menu-wide-light.jpg`: the row menu with "Change plan…". `users-saved-wide-light.jpg`: the notice after a save.
- `users-hosted-off-{wide,phone}-{light,dark}.jpg`: the users page with hosted mode off.

The first set showed two layout faults that no spec had caught, each then fixed against a failing example: a plan's name
and limits stood in two columns on a phone, and a wrapped label squeezed its radio.

## Not verified

- The 959px limit of the users table's narrow layout was measured on macOS Firefox, not on CI's Linux Firefox; CI runs
  the examples that would fail if a word broke.
- The 44px touch floor of a plan's row: headless Firefox can't emulate a coarse pointer.
- The upgrade and backup smokes need a container engine and were not run here; CI runs them.

## Implementation review

SPEC-ALIGNED after one fix pass. The reviewer (a read-only Opus subagent at `754dd191`, running no tests) returned NOT
SPEC-ALIGNED for M1 alone and said it would be aligned with M1 fixed; the fix was not reviewed again.

| Finding | Severity | How it was closed |
|---|---|---|
| M1: the plan page's paragraph rule outranked the hints of the two move pages, in every mode | major | Scoped to `p:not([class])`. A system example read 15px on the move page before and passes at 12px (S). |
| m1: a wrapped label squeezed its radio | minor | `flex:none` on the radio, against a failing example (S); phone shots retaken. |
| m2: the area doc cited the design's decision 1 | minor | Now decisions 17 and 18. |
| m3: "No file holds a plan" beside "a backup holds it" | minor | "No export holds a plan." |
| m4: the specs index said "in hosted mode only" of a column every instance gets | minor | Reworded. |
| m5: AC-1.10's example would pass with counts on the page | minor | It now states the page's only paragraph. |
| m6: AC-1.7's landing page was not asserted | minor | The example follows the redirect. |
| m7: a stale comment in `requests/hosted_mode_spec.rb` | minor | Comment corrected; the examples are unchanged. |
| m8: this file, the area doc's distillation row and the architecture index's list | minor | This file and the index list now; the row is written with the pull request's number. |
| m9: two wording points | minor | Both corrected. |

## Distillation

Into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the plan registry, a household's plan and limits, the
admin's column and page) and the design system (`AdminUsers` and its README). The export format's document and the
README's "Hosted mode" section were written with the feature. No ADR (spec decision 11).
