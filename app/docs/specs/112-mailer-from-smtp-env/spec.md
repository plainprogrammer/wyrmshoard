# Feature 112: The Mailer Is Configured From the Environment

**Type:** bounded
**Status:** Approved (Gate A and B, by the coordinator, 2026-12-24; decision 1 ruled by the maintainer, 2026-12-24)
**Version:** 1.0.1
**Created:** 2026-12-24
**Branch:** `112-mailer-from-smtp-env`
**Issue:** [#444](https://github.com/plainprogrammer/wyrmshoard/issues/444)
**Frozen:** the current rules are in [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)

## Problem

An operator can't point an instance at a mail server without changing code: `config/environments/production.rb` holds
only a commented SMTP example with a fixed address, and every mailer sends from `from@example.com`. The hosted service's
first email (password reset, #395) needs any SMTP provider to work from configuration alone, and a self-hoster who sends
no mail must notice nothing.

## Decisions

1. **The names carry the app's prefix: `WYRMS_HOARD_SMTP_*` and `WYRMS_HOARD_MAILER_FROM_ADDRESS`.**
   **Ruled by the maintainer, 2026-12-24.** The issue asks for `SMTP_*` and `MAILER_FROM_ADDRESS`, which it calls the
   hosted-service design's names. The hosted-service design and the operator's own configuration used those bare names
   and must follow; that is owed to the maintainer and named in the pull request. ADR 0032 decision 2 spells the app's environment variables `WYRMS_HOARD_`, spec 102 decision 1
   applied that to `COLLECTOR_HOSTED`, and a prefixed secret already exists (`WYRMS_HOARD_PASSWORD`). Every bare name the
   app's configuration reads is Rails' or a tool's (`SECRET_KEY_BASE`, `RAILS_LOG_LEVEL`). No bare alias is read
   (ADR 0032 decision 1).
2. **A blank value (empty, or only spaces) is an unset one, for every variable**, because `compose.yaml` passes each as
   an empty string. With all of them unset, the mailer's settings are exactly what they are today.
3. **SMTP is configured when `WYRMS_HOARD_SMTP_ADDRESS` is set.** The variables:

   | Variable | Value | Unset |
   |---|---|---|
   | `WYRMS_HOARD_SMTP_ADDRESS` | a host name or IP address, with no scheme or port | SMTP is not configured |
   | `WYRMS_HOARD_SMTP_PORT` | decimal digits, 1 to 65535 | 465 when TLS is `tls`, 25 when `none`, else 587 |
   | `WYRMS_HOARD_SMTP_USERNAME` | the account | no authentication |
   | `WYRMS_HOARD_SMTP_PASSWORD` | its password, taken as written | no authentication |
   | `WYRMS_HOARD_SMTP_AUTHENTICATION` | `plain` or `login` | `plain` when there is a user name |
   | `WYRMS_HOARD_SMTP_TLS` | `starttls`, `tls` or `none` | `tls` when the port is 465, else `starttls` |
   | `WYRMS_HOARD_SMTP_TLS_VERIFY` | `1`, `true`, `yes`, `on` or `0`, `false`, `no`, `off` | the certificate is verified |
   | `WYRMS_HOARD_SMTP_DOMAIN` | the name given in the SMTP greeting | the mail library's (`localhost.localdomain`) |
   | `WYRMS_HOARD_MAILER_FROM_ADDRESS` | `a@b.example` or `Name <a@b.example>` | `from@example.com`, as today |

   Every value but the password has surrounding spaces removed. `TLS`, `TLS_VERIFY` and `AUTHENTICATION` are read in
   any case. `cram_md5` is not offered: the mail library's SMTP client calls it deprecated.
4. **`starttls` requires STARTTLS**: a server that doesn't offer it gets no message and no password. `tls` is TLS from
   the first byte (usually port 465). `none` uses no TLS, for a relay on a private network; with a user name the password
   then travels in clear, which the README says. The certificate and its host name are verified unless `TLS_VERIFY` says
   otherwise.
5. **A mistake stops the boot, naming the variable** (as an unsupported `WYRMS_HOARD_CURRENCY` does), so it isn't first
   found by a message that silently never arrives:
   - another `WYRMS_HOARD_SMTP_*` set without `ADDRESS`;
   - a `WYRMS_HOARD_SMTP_*` name, with a value, that isn't in decision 3's table (`…_SMTP_HOST`, `…_SMTP_USER_NAME`);
   - `ADDRESS` without `MAILER_FROM_ADDRESS` (no provider accepts `from@example.com`);
   - `USERNAME` without `PASSWORD`, or `PASSWORD` without `USERNAME`;
   - `AUTHENTICATION` without `USERNAME`;
   - an `ADDRESS` holding a space, a `/`, a `[`, a `]` or exactly one `:` (a scheme or a port);
   - a `MAILER_FROM_ADDRESS` that isn't exactly one address with a local part and a domain, as the mail library's own
     parser reads it, so the boot check and delivery can't disagree;
   - a `PORT`, `TLS`, `TLS_VERIFY` or `AUTHENTICATION` outside its values.

   **Nothing a failed boot prints holds any value**, so two swapped lines can't put the password in a log. The error
   carries no cause: the library's parse error quotes what it was given, and Ruby prints an exception's cause.
6. **Read once at boot, in production and development. The test environment never reads them**, so a developer's
   exported variable can't change the suite (specs 023, 102). A mistake exported in a developer's shell stops
   development boots (`bin/dev`, `bin/setup`), which is intended. A change needs a restart.
7. **One parser, `WyrmsHoard::MailSettings`** (`lib/wyrms_hoard/mail_settings.rb`), required by path by
   `config/environments/production.rb` and `development.rb` and applied by them to `config.action_mailer`, replacing
   production's commented example. The `from@example.com` fallback moves from `ApplicationMailer` to
   `config/application.rb` (`config.action_mailer.default_options`), because a sender written in the class would
   override the configured one. Timeouts (5 seconds, Rails' default) and `raise_delivery_errors` stay.
8. **Compose passes every variable through. `config/deploy.yml` is not changed** by this branch: the commented lines
   that would offer the settings there, as the file offers the others, are owed to the maintainer (Contracts).
9. **It is an operator setting** (hosted-door rules): nothing is stored per account or user, no page shows or changes it.
10. **The password is a secret**, read from the environment only, never from encrypted credentials (spec 103). Under
    Kamal it goes under `env: secret:` with its line in the operator's `.kamal/secrets`, not under `env: clear:`. The
    repository's `env: secret:` stays `SECRET_KEY_BASE` alone, and `.kamal/secrets` is not edited.
11. **Supersedes in part spec 103**: AC-4.1's "the rest are settings for `env: clear:`" (the SMTP password is a second,
    optional secret) and decision 1's "`SECRET_KEY_BASE` is the one secret", which now reads "the one required secret".
    The specs index records both directions.

## Acceptance Criteria

**Story 1: an operator sends through any SMTP provider**

- [ ] **AC-1.1** Given a production process with `ADDRESS`, `USERNAME`, `PASSWORD` and `MAILER_FROM_ADDRESS` set When it boots and a mailer builds a message without delivering it Then the delivery method is SMTP, the settings hold the address, port 587, the user name, the password, `plain`, required STARTTLS and 5-second open and read timeouts, and the message is from the configured address
- [ ] **AC-1.2** Given `PORT=465` with `TLS` unset, `TLS=tls` with `PORT` unset, or `TLS=tls` with `PORT=2465` When the settings are read Then the port is 465, 465 or 2465 and the SMTP session built from them uses implicit TLS and no STARTTLS
- [ ] **AC-1.3** Given `TLS` unset or `starttls` with `PORT` unset or 2525, or `TLS=starttls` with `PORT=465` When the session is built Then it requires STARTTLS and uses no implicit TLS
- [ ] **AC-1.4** Given `TLS=none` and no user name, with `PORT` unset or 2525 When the session is built Then the port is 25 or 2525, it uses neither TLS nor STARTTLS, and the settings hold no user name, password or authentication
- [ ] **AC-1.5** Given `AUTHENTICATION=LOGIN`, `DOMAIN=mail.example.org`, a password with leading and trailing spaces, or `PORT=0587` When the settings are read Then they hold `login`, that domain, the password as written, and port 587
- [ ] **AC-1.6** Given `TLS_VERIFY=false` When the session is built Then its TLS context's verify mode is none, which skips the certificate and the host name alike; with it `true` or unset the mode is peer and host-name verification is on
- [ ] **AC-1.7** Given `MAILER_FROM_ADDRESS="Wyrm's Hoard <hoard@example.org>"` with `ADDRESS` unset When a mailer builds a message Then it is from `hoard@example.org` with that display name

**Story 2: a self-hoster who sends no mail notices nothing**

- [ ] **AC-2.1** Given a production process with every variable of decision 3 removed, and another with each set to an empty string When it boots Then the delivery method, the SMTP settings (`localhost`, port 25, no authentication, opportunistic STARTTLS, 5-second timeouts) and the sender (`from@example.com`) are what they are without this change
- [ ] **AC-2.2** Given a test-environment process with the variables set, a mistake among them When it boots Then it boots, the delivery method is `test` and the sender is `from@example.com`
- [ ] **AC-2.3** Given a development process with the settings of AC-1.1 When it boots Then its SMTP settings and sender are those of AC-1.1
- [ ] **AC-2.4** Given `compose.yaml` When it is read Then it passes each variable as `"${NAME:-}"` and names each in its header comment, and `spec/image_publishing_spec.rb` checks both and its list of environment keys

**Story 3: a mistake is named at boot**

- [ ] **AC-3.1** Given each case of decision 5 When the settings are read Then it raises an `ArgumentError` whose message names the variable at fault (for a value outside its set, the values allowed too) and holds none of the values given
- [ ] **AC-3.2** Given a production process with `ADDRESS` set and no sender When it boots Then it exits non-zero and its error names `WYRMS_HOARD_MAILER_FROM_ADDRESS`
- [ ] **AC-3.3** Given production processes with a password-like value as the sender, and as the port When each boots Then it exits non-zero and neither standard output nor standard error holds that value

**Story 4: the variables are documented**

- [ ] **AC-4.1** Given the README When an operator reads it Then the variable table lists all nine with their defaults, and an "Email" section says how to set them for Compose and Kamal, what the TLS values mean, that a relay without TLS needs `none` (also on port 25) and that `none` sends a password in clear, how to write a password holding `$` in Compose's `.env`, and that the app sends no email yet (verified by reading; the `$` advice and the example sender, with its apostrophe, space and angle brackets, by `docker compose config` on dummy values, recorded)
- [ ] **AC-4.2** Given the README's Kamal steps When an operator reads them Then they say the SMTP password is a secret (`env: secret:`, a `.kamal/secrets` line, exported in the shell), and no sentence sends it to `env: clear:` (verified by reading)
- [ ] **AC-4.3** Given the release and deploy area doc and `CLAUDE.md` When a later spec reads them Then the doc states the rules of decisions 2 to 7 and 10 with this spec as the source, says that an older image refuses a `WYRMS_HOARD_SMTP_*` name a newer one added, its bullet on the one secret says "required", and `CLAUDE.md` points to it (verified by reading)
- [ ] **AC-4.4** Given the branch When `bin/ci` runs Then it passes, the old-name check and the comment ratchet included

## Contracts

- `WyrmsHoard::MailSettings.from_env(env)` → a `MailSettings`; `env` answers `[]` and `keys` (`ENV`, a Hash); pure,
  reads nothing else; raises `ArgumentError`, with no cause, per decision 5. The file requires `mail` itself, which
  isn't loaded when an environment file runs.
- `#smtp_settings` → `nil` when SMTP is not configured; else a new, unfrozen Hash (Action Mailer writes the timeouts
  into it) with `address`, `port` (Integer), `user_name`, `password` and `authentication` (a Symbol) only when there is a
  user name, `domain` only when set, `openssl_verify_mode: "none"` only when verification is off, and by TLS mode
  `enable_starttls: :always`, `tls: true` (with no `enable_starttls*`, which the library refuses beside it) or
  `enable_starttls: false` (left out, the library would try STARTTLS).
- `#from` → the sender, or `nil`.
- `#apply(config)` takes `config.action_mailer`: sets the SMTP delivery method and settings only when configured, the
  default sender only when one is set, and touches nothing otherwise.
- The spec 103 guard fails a code line of `lib/` or `config/` that holds the word `credentials`.
- **Owed to the maintainer**, under `env: clear:` in `config/deploy.yml`:

  ```yaml
  # Outbound email (README, "Email"). The password is a secret: add WYRMS_HOARD_SMTP_PASSWORD under env: secret:.
  # WYRMS_HOARD_SMTP_ADDRESS: smtp.example.com
  # WYRMS_HOARD_SMTP_PORT: 587
  # WYRMS_HOARD_SMTP_USERNAME: hoard@example.com
  # WYRMS_HOARD_SMTP_AUTHENTICATION: plain
  # WYRMS_HOARD_SMTP_TLS: starttls
  # WYRMS_HOARD_SMTP_TLS_VERIFY: true
  # WYRMS_HOARD_SMTP_DOMAIN: example.com
  # WYRMS_HOARD_MAILER_FROM_ADDRESS: "Wyrm's Hoard <hoard@example.com>"
  ```

## Out of Scope

- Sending any email, password reset (#395), and any "is mail configured?" reader for a page: #395 adds what it needs.
- The host of links in an email (`default_url_options`, `example.com` in production today): no mail has a link yet;
  owed to #395, which needs the instance's public address.
- Delivery retries, a test-email task, `SMTP_URL`, secrets read from files, and OAuth authentication.
- `config/deploy.yml`, the `Dockerfile` and `deploy/`.

## Tasks

1. `WyrmsHoard::MailSettings` and `spec/lib/wyrms_hoard/mail_settings_spec.rb` (AC-1.2 to AC-1.6, AC-3.1), test first.
2. The wiring in `config/`, `ApplicationMailer`, and `spec/config/mailer_boot_spec.rb` (AC-1.1, AC-1.7, AC-2.1 to
   AC-2.3, AC-3.2, AC-3.3).
3. `compose.yaml`, its spec and the README (AC-2.4, AC-4.1, AC-4.2).
4. The area doc, `CLAUDE.md`'s pointer and the specs index (AC-4.3, AC-4.4).

## Verification plan

The specs above; nothing is delivered in any of them.

- **The session probe** (AC-1.2 to AC-1.6): `Mail::SMTP.new(settings)`'s private `build_smtp_session`, which opens no
  connection; then `tls?`, `starttls_always?`, `starttls_auto?` and the TLS context's `verify_mode` and
  `verify_hostname` (`@ssl_context_tls` or `@ssl_context_starttls`, which have no reader). A gem update that changes the
  mapping then fails the suite.
- **The boot examples** run `bin/rails runner` in a child process with `SECRET_KEY_BASE` given and `RAILS_MASTER_KEY`
  removed (never a wrong one), so none of them needs a key or skips where `config/master.key` exists; every variable of decision 3 set or explicitly removed, so a
  developer's export can't change them; all five database URLs on scratch paths; and `storage/`'s file list unchanged.
- `bin/ci` for the gate; AC-4.1 to AC-4.3 by reading, recorded in `verification.md`.

Area doc changed: [release and deploy](../../architecture/release-and-deploy.md). Supersedes: decision 11.

## Changelog

| Version | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-24 | Written from issue #444, with the findings of the read-only Fable review (round 1) applied: the shape of the sender and address, unknown `WYRMS_HOARD_SMTP_*` names, no value in a message, the Kamal password, the supersession of spec 103, `cram_md5` dropped, port 25 for `none`, the settings' keys and the proofs; then round 2's two majors (no value through the error's cause, AC-3.3; AC-1.6's host-name clause) and its minors |
| 1.0.1 | 2026-12-24 | Decision 1 ruled by the maintainer: the prefixed names; the design and the operator's configuration follow (owed) |
