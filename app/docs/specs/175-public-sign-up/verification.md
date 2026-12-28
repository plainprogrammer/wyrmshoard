# Verification: spec 175 (public sign-up with a confirmed address)

Spec: [`spec.md`](spec.md) v1.3.0. Issue [#396](https://github.com/plainprogrammer/wyrmshoard/issues/396).

## Implementation review

SPEC-ALIGNED after one fix pass. The read-only review on Opus, at `fa4bf474` on 2026-12-27, said "not yet", by two small
FR-1 deviations (I1, M1) and no critical finding. Both are fixed; no second review read the fixes. The reviewer ran no
spec.

| # | Finding | Fix |
|---|---|---|
| I1 | A sign-up field that isn't text wasn't counted as blank (FR-1) | It is. A request example sends a number, a boolean and a file (`82a4f14c`) |
| M1 | Sign-up closed while it was being sent was answered differently for a used and a new address (FR-1) | Closed is asked before the address is looked up; the two examples try both (`82a4f14c`) |
| M2 | The tenancy area doc's list of jobs and its sign-up paragraph didn't follow the code | Both corrected (`09cdd67e`) |
| M3 | The boot warning and `compose.yaml` tied `WYRMS_HOARD_URL` to password reset alone | Both name public sign-up on a hosted instance (`09cdd67e`) |
| M4 | Two stale comments | Corrected (`09cdd67e`) |
| M5 | The guard on session-making missed some ways of inserting one | The pattern is wider (`09cdd67e`) |
| M6 | An address outside ASCII passed as plainly written, and not every mail server takes one | Decision 16 takes ASCII only for an address made or changed, and its refusal says what to type (spec 1.3.0, the maintainer's ruling of 2026-12-27; `12bf49ad`, `ba739ab6`) |

The three examples added for I1 and M1 were run against the unfixed `registration.rb` and failed there.

The spec and the plan were each reviewed before their gate (spec on Fable, plan on Opus).

## Criteria

Paths are under `spec/`. `signup` is `requests/registration_confirmation_spec.rb`, `resends` is
`requests/email_confirmation_resends_spec.rb`, `signin` is `requests/email_confirmation_sign_in_spec.rb`, `confirm` is
`requests/email_confirmations_spec.rb`, `job` is `jobs/email_confirmation/delivery_job_spec.rb`, `mailer` is
`mailers/email_confirmation_mailer_spec.rb`, `attempt` is `models/email_confirmation/attempt_spec.rb`, `sweep` is
`models/email_confirmation/sweep_spec.rb`, `user` is `models/user/confirmation_spec.rb`, `registration` is
`models/registration_spec.rb`, `plain` is `requests/plain_address_spec.rb`, `system` is
`system/email_confirmation_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 to AC-1.4 | `signup`; `registration` |
| AC-1.5 to AC-1.7 | `job`; `mailer` |
| AC-2.1 to AC-2.6 | `system`; `confirm`; `attempt` |
| AC-3.1 | `signin` |
| AC-3.2 | `user`; `session_creation_core_spec.rb` |
| AC-3.3, AC-3.4 | `resends`; `job` |
| AC-3.5 | `resends`, `confirm`, `user`, `requests/admin/users_confirmation_spec.rb`; `signin` signs a waiting account in with hosted mode off |
| AC-3.6, AC-3.7 | `user`; `signin` |
| AC-4.1 to AC-4.6 | `signup`, `resends`, `confirm`: each limit at its edge |
| AC-4.7 | `signup`, `resends`, `confirm` |
| AC-4.8 | `requests/email_confirmation_logging_spec.rb`: no address or token in a log line, a job's arguments or a stored error |
| AC-5.1, AC-5.3 | `signup` |
| AC-5.2 | `signin`; `script/upgrade/seeds_spec.rb`; CI's upgrade proof on the published image |
| AC-5.4 | `signin`; `user` |
| AC-5.5, AC-5.6 | `plain`; `models/mailbox_spec.rb`; `models/user/address_spec.rb` |
| AC-6.1 to AC-6.4 | `sweep` |
| AC-7.1 to AC-7.3 | `signup`, `registration`, `requests/admin/users_confirmation_spec.rb`, `resends` |

**The migration.** `20261227000000_add_unconfirmed_since_to_users` adds one nullable column and writes no row, so it
runs unattended from any earlier version and marks nobody. Read; `ruby script/upgrade/guard.rb` passes.

**The documents** the spec lists were changed and read against the code: `README.md`, `docs/releasing.md`, the export
format's coverage table, the two area docs, `AuthPage`, `AdminUsers`, `CLAUDE.md` and the specs index.

## Screens

[`screenshots/`](screenshots/), at 1280px and 390px, light and dark, made-up data, each looked at: "Check your email",
"Confirm your email" (as opened, wrong password, dead link), sign-in's refusal lines, and the users page with an
"Unconfirmed" user, with sign-up open and waiting for mail. The sign-up form itself is unchanged.

## Evidence

Run on this machine, 2026-12-27:

- Baseline, before the first task: `bin/ci fast` 0 failures.
- Full `bin/ci` at `fa4bf474`, before the review's fixes: passed, 8,944 examples, 0 failures, 2 pending, seed 60400.
- After the fixes: see "After the review's fixes".

## After the review's fixes

At `49f3b08a`'s code, before the refusal's wording changed:

- `bin/ci checks`: passed.
- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`): 3,974 and 3,944 examples in two workers,
  0 failures, 1 pending.
- `spec/system/email_confirmation_spec.rb` and `password_reset_spec.rb`: 5 examples, 0 failures.

At `ba739ab6`:

- `bin/ci checks`: passed.
- The user, registration, mailbox, address, admin, name and operator command files by name: 410 examples, 0 failures.

The full `bin/ci` runs in the pre-push hook after `main` is merged; the pull request's body records its figures and CI's.

## After the merge of plan limits and build mode

`origin/174-enforce-plan-limits` (`31387381`, which holds the changes of #641, all that `main` had) was merged as `65ae45c3`; `db/schema.rb`
takes the later version with both sides' changes, loaded into the test databases by the runs below.

Where the two meet, read and held by examples: public sign-up makes a household of one and no session, so a waiting
account makes and redeems no invitation code and counts toward no other household's members; the sweep deletes the
household and its stored count with the account; an account with a build sitting has a deck, so the sweep keeps it;
`households:recount` counts a waiting account's household and leaves it waiting.

- `bin/ci checks`: passed.
- `bin/ci fast`: 8,258 examples in four workers, 0 failures.

## Not verified

- No mail was sent through a real SMTP server or opened in a mail client.
- No browser other than headless Firefox ran the script, and no phone was used; phone widths are an iframe's.
- The time taken by a sign-up for a new and for a used address was not measured (the spec accepts the difference).
- The image and upgrade smoke tests run in CI, not here.

## Rulings

Every `Ruling:` line of [`progress.md`](progress.md). Gates A and B passed through the coordinator; the plain-address
rule in every mode, and its ASCII part, are the maintainer's rulings of 2026-12-27.

## Deviations from the plan

- Each message has one introductory line naming the instance's address.
- The sweep deletes with `destroy!` and rescues (ruling).
- `EmailConfirmationsController` answers its signed-in redirect with 303.
- `UntimedAnswers` also answers a missing parameter.
- A used address is asked the plain-address rule too, so the answer doesn't differ.
- The keyed digest of the limits is a shared `KeyedDigest` concern (ruling).

## Distilled

2026-12-27: into [tenancy and accounts](../../architecture/tenancy-and-accounts.md) and
[release and deploy](../../architecture/release-and-deploy.md), with the specs index and the frozen line. The plan is
owed a retirement after the merge.
