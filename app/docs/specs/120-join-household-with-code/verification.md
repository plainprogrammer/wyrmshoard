# Verification: spec 120 (join a household with an invitation code)

Spec: [`spec.md`](spec.md) v0.4.1. Issue [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `4f6f2d4b`, 2026-12-24): no blocking finding, one major, two minor,
four nits. All seven are fixed in one pass:

| # | Finding | Fix |
|---|---|---|
| 1 (major) | Back after a join, a cancel or a wrong code reached a routing error: the code form's POST leaves `/household/join_confirmation` in history, and it had no GET route | It redirects to the page. Reproduced first in the browser. Spec 0.4.0, AC-2.15. A reload does the same, so decision 7's "reloading sends the code again" was wrong and is corrected |
| 2 | `Household`'s class comment still said a household is one user's | Comment |
| 3 | The order of members was not proven: date, name and creation order agreed | An example where only the date puts them in order; it fails with `order(:id)` |
| 4 | "Sends no email" missed a queued one | Asserts no job is queued |
| 5 | "Every request counts" left out requests that sign-in or CSRF refuse | Comment, area doc, decision 10 |
| 6 | A comment stated #382 as done | Comment |
| 7 | The manager check ran outside the write that makes a code, so a join in another tab between them would answer 500 | `Household::Invitation.create_or_keep_by!` reads the membership inside the transaction |

## Criteria

`requests` is `spec/requests/households_spec.rb`, `joining requests` is `spec/requests/household_joining_spec.rb`,
`joining` is `spec/models/household/joining_spec.rb`, `invitation` is `spec/models/household/invitation_spec.rb`, `system`
is `spec/system/households_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1, AC-1.3 to AC-1.6, AC-1.8 | `requests`; `invitation` (kept and replaced codes, the manager read inside the write) |
| AC-1.2 | `invitation`; Read: `SecureRandom` is the source |
| AC-1.7 | `requests`, `joining requests` (visitors; an admin who is a plain member) |
| AC-2.1, AC-2.5, AC-2.6, AC-2.12 | `joining requests`; `joining`; `system` |
| AC-2.2, AC-2.3 | `joining`, `joining requests` |
| AC-2.4 | `invitation` |
| AC-2.7 to AC-2.9, AC-2.13 | `joining` (the two joins of AC-2.8 run one after the other, not at once) |
| AC-2.10 | `joining requests` |
| AC-2.11 | `joining requests` (the request log), `invitation` (SQL log and `inspect`) |
| AC-2.14 | `joining requests` |
| AC-2.15 | `system` (Back after Cancel, after an error and after joining; reload), `joining requests` |
| AC-3.1 | `spec/requests/admin/navigation_spec.rb`, `spec/requests/shell_spec.rb` |
| AC-3.2 to AC-3.5 | `requests` |
| AC-3.6, AC-3.8 | `spec/requests/households_reads_spec.rb` |
| AC-3.7 | `system`, at 345px and 361px. The household of one's page shows no name, so it proves only that a code fits |
| AC-4.1, AC-4.2 | `spec/requests/admin/users_spec.rb`, `spec/models/user_spec.rb`, `spec/helpers/households_helper_spec.rb` |
| AC-4.3 | `spec/lib/wyrms_hoard/backup/restore_spec.rb`, `snapshot_spec.rb` |
| AC-4.4 | `spec/migrations/create_household_invitations_spec.rb`; `script/upgrade/expected_changes.yml` is unchanged. `bin/upgrade-smoke` is CI's image job (owed until the pull request's run) |
| AC-4.5 | `spec/script/upgrade/seeds_spec.rb`, `expected_changes_spec.rb`, `harness_spec.rb`; the run against the previous release's image is CI's (owed) |
| AC-4.6 | `joining` (the export before and after), `spec/export_format_document_spec.rb`; `docs/export-format/README.md` |
| AC-4.7 | `expect_household_invariants!` in `joining`, the admin users requests and the seeds |
| FR-1 to FR-4 | As their criteria above; Read: no stylesheet changed (FR-3) |

## Evidence

Run on this machine, 2026-12-24, at the fix commits:

- `bin/ci checks`: passed.
- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (at `f93d5ad2`): 2,713 and 2,819 examples in two workers, 0 failures, 1 pending
  (Linux-only).
- `spec/system/households_spec.rb` and, at `4f6f2d4b`, `menu_tab_bar_clearance_spec.rb`, `number_entry_spec.rb`,
  `wishlist_spec.rb` and `narrow_pages_spec.rb`, by file: no failure.
- After merging `origin/main` (`df05f8b8`, specs 117 and 118) and recording the rulings, at `490d5c43`: the backup, upgrade,
  migration and household specs (805 examples, at the merge), `bin/ci checks`, and `bin/ci fast` with two workers: 2,768 and
  2,951 examples, 0 failures, 1 pending (Linux-only).
- After merging `origin/main` (`4e794fbd`, spec 119), at `43d2d472`: `bin/ci checks`, and the backup, upgrade, migration,
  household and price specs: 1,114 examples, 0 failures, 1 pending.
- The full `bin/ci` runs in the pre-push hook at the push; CI's image job runs on the pull request.

## Rulings

The maintainer ruled P1 to P7 on 2026-12-24, all as the spec recommended, so no behaviour changed. P5's Rename is
[#555](https://github.com/plainprogrammer/wyrmshoard/issues/555). Each ruled choice sits in one place:
`Household::Invitation::LIFETIME` (P2), one line of `Household::Joining#move` and the words "Works once" (P3),
`Household::Joining.open_to?` and its alert (P4), one paragraph of `docs/releasing.md` (P6),
`HouseholdsHelper#stranded_household_sentence` (P7).

## Deviations

- `spec/support/household_helpers.rb` was added beyond the plan, and `GET /household/join_confirmation` beyond spec 0.3.0.
- The design system's `HouseholdPage.md` also records the admin's refusal and the attempt-limit alert.

## Left for the maintainer

- `docs/releasing.md`'s note for 0.4.0 said a household with no member, left by an old container during a deploy, is
  removed by "the households issue #381 or an operator". #381 does not remove it, and pull request #558 corrected the
  sentence, so nothing is left to do here.
- `spec/support/runtime_log.txt` still names the guard spec's old file; it only balances CI's shards.

## Distillation

2026-12-24: the rules are in the area docs [tenancy and accounts](../../architecture/tenancy-and-accounts.md),
[release and deploy](../../architecture/release-and-deploy.md) and [data portability](../../architecture/data-portability.md)
and in the design system; the index and the areas table mark the spec frozen, its plan's retirement owed.
