# Verification: spec 126 (reset a password by email)

Spec: [`spec.md`](spec.md) v1.2.2. Issue [#395](https://github.com/plainprogrammer/wyrmshoard/issues/395).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `3c41da71`, 2026-12-24): no critical or important finding, five
minor. All five are fixed in one pass (`91b5edd6`), which no second review read:

| # | Finding | Fix |
|---|---|---|
| M1 | A refused forgery token was answered with a real `X-Runtime`, since the exception discards the controller's headers (AC-4.10) | The controller answers it with Rails' 422 page, so the constant stays. A server error's page is named in the spec as the exception (1.2.2) |
| M2 | No test held that the limit keys carry no address or token, or that the 15-minute limit is checked before the day's | Three examples. Each was shown to fail with the raw address as a key, the raw token as a key, and the two limits swapped |
| M3 | `WYRMS_HOARD_URL` accepted `https://-`, `https://a..b` and `https://999.1.1.1` | A host is a host name, an IPv4 address or a bracketed IPv6 address, or the boot stops |
| M4 | A `before_enqueue` that aborts would have raised `nil` | It raises `ActiveJob::EnqueueError` |
| M5 | Two environment files said their placeholder host is what mail links use; the README named one of two client limits | Comments and README |

The spec was reviewed twice on Fable before Gate A, and the plan three times before Gate B, the last pass limited to the
client key and the three limits together; it found nothing blocking or major.

## Criteria

Paths are under `spec/`. `asking` is `requests/password_reset_requests_spec.rb`, `setting` is
`requests/password_resets_spec.rb`, `change` is `models/password_reset/change_spec.rb`, `job` is
`jobs/password_reset/delivery_job_spec.rb`, `settings` is `lib/wyrms_hoard/mail_settings_spec.rb`, `boot` is
`config/mailer_boot_spec.rb`, `system` is `system/password_reset_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 to AC-1.3, AC-1.6 | `asking`; `system`; `job` |
| AC-1.4 | `mailers/password_reset_mailer_spec.rb`; `job` |
| AC-1.5 | `job` |
| AC-2.1, AC-2.8 | `system` |
| AC-2.2 to AC-2.4, AC-2.7 | `setting`; `change`; `models/password_reset_spec.rb`; `system` |
| AC-2.5, AC-2.9 | `change`; `setting`; `models/user/password_reset_token_spec.rb` |
| AC-2.6, AC-4.8 | `change` (a change landing while the new password is hashed; one transaction, on committed rows) |
| AC-3.1 | `asking`, `setting`, `models/password_reset_spec.rb` |
| AC-3.2 to AC-3.4 | `boot`, `settings`, `asking` (a hostile `Host` header). No single example goes from a port in the setting to the sent mail |
| AC-3.5 | `image_publishing_spec.rb` |
| AC-3.6 | Read: `README.md`, "Email" and "Accounts" |
| AC-4.1 | `requests/password_reset_logging_spec.rb`, at debug level with real delivery |
| AC-4.2 to AC-4.4, AC-4.9 | `asking`; `setting` |
| AC-4.5 | `setting` |
| AC-4.6, AC-4.10 | `asking`, `setting` |
| AC-4.7 | `job`, `models/password_reset/delivery_failed_spec.rb` |
| FR-1, FR-2 | As their criteria above; the forgery check is on in one example of each write; the limit keys are read in one of each |

Not verified: no mail was sent through a real SMTP server or opened in a mail client, and no browser other than headless
Firefox ran the script.

## Evidence

Run on this machine, 2026-12-24:

- Baseline, before the first task: `bin/ci checks` passed; `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` 0 failures.
- Development boot with SMTP and no address: the feature off and one warn line naming `WYRMS_HOARD_URL`. With
  `WYRMS_HOARD_URL=https://hoard.example.org:8443/`: on, the link built from it, Action Mailer's logger `nil`.
- Screens: the request, set-password (with and without a token, refused, dead link) and sign-in pages at 1280px and
  390px, light and dark, against `AuthPage`.
- At the head after `origin/main` was merged (specs 122, 124, 125) and the review's fixes: see "After the merge and the fixes".

The full `bin/ci` runs in the pre-push hook, and the image and upgrade checks run in CI; the pull request's body records
the figures of both.

## After the merge and the fixes

At `91b5edd6`:

- `bin/ci checks`: passed.
- `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` (every spec outside `spec/system/`): 3,067 and 3,093 examples in two workers,
  0 failures, 1 pending (macOS has no process status file).
- `spec/system/password_reset_spec.rb` and `household_departures_spec.rb`: 12 examples, 0 failures.
- The session, household, admin, registration, user, reset and mail settings files by name: 401 examples, 0 failures.

## Rulings

Every `Ruling:` line of [`progress.md`](progress.md). The coordinator approved both gates under the maintainer's
delegation; rulings P1 to P4 are the maintainer's and are still open.

## Deviations

- The set-password page asks Turbo to replace itself, not morph: a morphed refusal showed the "Reset link" field again.
- "Forgot your password?" and "Ask for a new link" are secondary buttons: a bare link had no colour of the design
  system's.
- A link opened where the set-password page already is replaces the token in the field.
- No coverage figure: the project has no coverage tool.

## Left for the maintainer

- Rulings P1 (the name `WYRMS_HOARD_URL`), P2 (30 minutes), P3 (the token in the fragment) and P4 (500 asks an hour for
  the instance). Each was built on the recommendation and sits in one place.
- `config/deploy.yml`, under `env: clear:`, two commented lines:
  `# The address people use to reach this instance, for links in email (password reset needs it).` and
  `# WYRMS_HOARD_URL: https://hoard.example.com`.
- [#561](https://github.com/plainprogrammer/wyrmshoard/issues/561): a sign-in checked just before a password change can
  keep its session. Filed, not fixed here.

## Distillation

Done on 2026-12-24, before the rulings: the area docs were written with the build (T8), and their Sources and
Distillation logs name this spec; the index marks it frozen with its plan's retirement owed. A ruling that changes P1 to
P4 changes the spec, the area docs and this record before the push.
