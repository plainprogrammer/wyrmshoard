# Verification: spec 122 (leave a household, or be removed from it)

Spec: [`spec.md`](spec.md) v0.4.1. Issue [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `cd659766`, 2026-12-24): no Critical finding, one Important, six
Minor. The code, routes, migration and tests match the spec and the plan, with no contract drift. One fix pass:

| # | Finding | Outcome |
|---|---|---|
| I-1 (Important) | The specs index did not record the supersessions in both directions | The 122 row completed and the 090, 113 and 120 rows name it |
| M-1 | A comment gave a reason for resetting an association that a test showed to be needless | The reset is gone; the specs pass without it |
| M-2 | Turbo can throw away a fetched page that had used the alert up (changed asset digests, a second click, an error after the status line), and the browser's back-forward cache can show it again | No code change; accepted limits in [tenancy and accounts](../../architecture/tenancy-and-accounts.md) |
| M-3 | The frame case passes without `turbo_frame_request?`, since a frame's layout has no status line | A comment says so; the guard stays |
| M-4 | An admin who is a plain member was not asserted to see no row menu | Asserted |
| M-5 | The index row read "Draft" | Set when the spec was distilled |
| M-6 | `.sdd/` is untracked | Not staged |

## Criteria

`leaving` is `spec/models/household/leaving_spec.rb`, `leave requests` is `spec/requests/household_leaving_spec.rb`,
`removal requests` is `spec/requests/household_removal_spec.rb`, `alert requests` is
`spec/requests/household_removal_alert_spec.rb`, `system` is `spec/system/household_departures_spec.rb`, `admin` is
`spec/requests/admin/users_spec.rb`, `seeds` is `spec/script/upgrade/seeds_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1, AC-1.2 | `leave requests`; `spec/helpers/households_helper_spec.rb`; `system` |
| AC-1.3 to AC-1.5 | `leaving` (rows and export before and after), `leave requests` |
| AC-1.6, AC-1.7, AC-1.9 | `leave requests`, `leaving` |
| AC-1.8 | `leaving` (the two leaves run one after the other; past the query cache), `leave requests` |
| AC-1.10 | `leaving` |
| AC-2.1, AC-2.2, AC-2.7 | `removal requests`, `spec/requests/households_spec.rb`, `system` |
| AC-2.3, AC-2.4 | `leaving`, `removal requests`, `alert requests` (stays signed in) |
| AC-2.5, AC-2.6 | `removal requests`, `leaving`, `spec/models/membership_spec.rb` |
| AC-2.8 | `leaving` |
| AC-3.1 | `alert requests`; `system` (once across two pages, and Back) |
| AC-3.2 to AC-3.5, AC-3.7 | `alert requests` |
| AC-3.6, AC-3.8 | `spec/models/user_spec.rb`, `alert requests` |
| AC-4.1, AC-4.2 | `admin` |
| AC-4.3 | `expect_household_invariants!` in `leaving`, `removal requests`, `admin`, `seeds` |
| AC-4.4 | `spec/migrations/add_removed_from_household_to_users_spec.rb`, `seeds`; `script/upgrade/expected_changes.yml` is unchanged. The upgrade against the previous release's image is `bin/upgrade-smoke` in CI's image job |
| AC-4.5 | `leaving`, `spec/export_format_document_spec.rb`; `docs/export-format/README.md` |
| AC-4.6 | `system`, at 345px and 361px; `spec/system/small_controls_touch_floor_spec.rb` (the row menu's button) |
| AC-4.7 | `leave requests`, `removal requests` |
| AC-4.8 | Read: `docs/releasing.md` holds no release, and its upgrade note names `AddRemovedFromHouseholdToUsers` |
| FR-1 to FR-3 | As their criteria above; Read: one new CSS rule, no new token or class (FR-2) |

## Evidence

Run on 2026-12-24 at `afe069f4`, the branch with `main` at `2bf49db5` (spec 124) merged in:

| Command | Result |
|---|---|
| `bin/ci checks` | Passed, every step |
| `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`) | 6053 examples, 0 failures, 1 pending (`Prices::ProcessMemory`, Linux only) |
| `bin/rspec` on `household_departures`, `households`, `design_system_households` and `small_controls_touch_floor` in `spec/system/` | 72 examples, 0 failures |

The full `bin/ci`, with every system spec, runs in the pre-push hook, and the image and upgrade checks
(`bin/image-smoke`, `bin/backup-smoke`, `bin/upgrade-smoke`) run in CI. Their figures are recorded in the pull request
body.

## Distillation

Distilled on 2026-12-24, before the pull request (`distill-feature`): into
[tenancy and accounts](../../architecture/tenancy-and-accounts.md) (departures, the removed member's alert, the accepted
limits, what is owed to #383 and #384), [release and deploy](../../architecture/release-and-deploy.md) (the upgrade
seed's removed member) and [data portability](../../architecture/data-portability.md) (the column left out), with the
areas table and the specs index (`8bf0434b`) and the spec's frozen line (`ef546214`). The plan's retirement is owed
after the merge.

## Rulings

The maintainer ruled P1 and P2 on 2026-12-24, both as the spec recommended: a manager can't remove another manager, and
the only manager of a household with others is shown no Leave section. O3 (the admin's refusal to delete the only member
of a household whose shared collection holds something) is pending the maintainer and is not built here: O1 to O6 are owed
to whichever of specs 122 and 123 merges second, and `Household::Leaving#leave_household_collection` is their one place.

## Deviations

- `Household::Leaving#check` asks for itself whether the person is alone, not `Household::Joining.open_to?`: who may join
  can tighten (O3) without a household of one gaining anything to leave.
- `spec/system/small_controls_touch_floor_spec.rb` gained the household page, which the plan missed.
- `HouseholdPage`'s sample and previews gained a second manager: they drew a Leave section beside an only manager.
- Spec decision 7 knowingly differs from spec 113's "next page": a prefetched page can put the alert on the second.
