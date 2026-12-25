# Verification: spec 130 (make a member a manager, or stop being one)

Spec: [`spec.md`](spec.md) v0.3.1. Issue [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `59db66c2` with the two browser specs as then written, 2026-12-25):
no Critical and no Important finding, five Minor. It found no contract drift and judged all five Review Focus entries
handled. One fix pass:

| # | Finding | Outcome |
|---|---|---|
| M1 | No test failed if the delete judged the deleted user's own role from the `membership` association | A committed example swaps both roles after the association is loaded (`spec/models/user_spec.rb`) |
| M2 | The specs index did not record every supersession in both directions | Row 130 names 122 AC-2.1 and ruling P2's page; row 113 says 130 ends 122's supersession of decision 6 |
| M3 | An admin's refused delete can raise if a promotion commits between the refusal and the words for it: nothing is written, and the admin sees an error page. A member leaving in the same gap already did this | Not changed here: the admin users controller was spec 131's this wave. Filed as [#577](https://github.com/plainprogrammer/wyrmshoard/issues/577) |
| M4 | No example asserts the separator added to the design proof's sample markup | Not changed: the real separator is asserted by `spec/requests/household_roles_page_spec.rb` |
| M5 | A header comment in `spec/system/design_system_households_spec.rb` said no household view exists | Corrected |

The review also noted that no browser example covered the only manager's write, which redirects to the address its
button was on; one was added to `spec/system/household_roles_spec.rb`.

## Criteria

`roles` is `spec/models/household/roles_spec.rb`, `promotion` is `spec/requests/household_promotion_spec.rb`, `demotion` is
`spec/requests/household_demotion_spec.rb`, `page` is `spec/requests/household_roles_page_spec.rb`, `leave requests` is
`spec/requests/household_leaving_spec.rb`, `households` is `spec/requests/households_spec.rb`, `user` is
`spec/models/user_spec.rb`, `system` is `spec/system/household_roles_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 | `page`, `spec/requests/household_removal_spec.rb`, `system` |
| AC-1.2 | `promotion`; `spec/helpers/households_helper_spec.rb` |
| AC-1.3 | `promotion`, `roles` |
| AC-1.4 | `page` |
| AC-1.5 to AC-1.8 | `promotion`, `roles` (AC-1.8 past the query cache in `roles`) |
| AC-2.1 | `page`, `system` |
| AC-2.2 to AC-2.4 | `demotion`, `roles`, `page` |
| AC-2.5 | `page` |
| AC-2.6 to AC-2.9 | `demotion`, `roles`; `system` (AC-2.8 in the browser) |
| AC-2.10 | `roles` |
| AC-2.11 | `spec/models/household/invitation_spec.rb`, `households` |
| AC-3.1 | `leave requests`, `system` |
| AC-3.2, AC-3.3 | `demotion`, `system` |
| AC-3.4 | `page`, `leave requests`, `households` |
| AC-4.1 | `roles` (the nine ordered pairs) |
| AC-4.2 | `user` |
| AC-4.3 | `promotion`, `demotion` |
| AC-4.4 | `system` (345px and 361px, names of 100 characters) |
| AC-4.5 | `page` (the query count); `spec/requests/households_reads_spec.rb`, unchanged |
| AC-4.6 | `user` |
| Documents | by reading: the area doc, the household pattern and its previews, the design system's "What is live", `CLAUDE.md`, the multi-tenancy rule (spec 130's list) |

## Distillation

2026-12-25: into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (a Distillation log row; the rules were
written with task T9) and the design system (`HouseholdPage` and its previews, task T9). The index row is Frozen with the
plan's retirement owed, and the spec has its frozen line. No ADR was proposed. Spec 127's plan retirement is owed by
`main` (its pull request has merged) and was left out of this branch, which edits only its own index lines.

## Rulings

- P1 to P3: ruled by the maintainer as recommended, 2026-12-25.
- Routed architectural with no ADR (coordinator).
- The quiet answer to a second promotion is the design call approved at Gate A.

## Deviations

- The baseline before building was the targeted specs of the areas touched, not the whole suite.
- The final review ran before the integration runs, while test runs were on hold.
- Test runs resumed only on the coordinator's word; the browser spec was written during a hold and run afterwards, and one
  selector in it was wrong on its first run.

## Evidence

Before the push, with `origin/main` at `e92cf4e8` merged in (2026-12-25):

| Run | Result |
|---|---|
| `bin/ci checks` | passed |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`) | 6,601 examples, 0 failures, 1 pending |
| `bin/rspec` on `user_spec`, the household, design-system and touch-floor system specs, before the last merge | 116 examples, 1 failure (a selector in the new browser spec) |
| `bin/rspec spec/system/household_roles_spec.rb` after the fix | 8 examples, 0 failures |
| The delete's own-role example with `User#members_stranded_by_delete` changed to read the association | 1 failure, as it should |

After `main` at `fe04360a` (specs 131 and 132) was merged in, the conflicts being in documents and in the list of
controllers in `spec/requests/drawn_for_spec.rb`, both sides kept:

| Run | Result |
|---|---|
| `bin/ci checks` | passed |
| `bin/rspec` on the household, drawn-for, admin, model and helper specs and the household system specs, one process | 650 examples, 0 failures |

The pre-push hook's full `bin/ci` and GitHub CI's run are in the pull request's body.
