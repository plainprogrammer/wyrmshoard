# Verification: spec 112 (the mailer is configured from the environment)

Spec: [`spec.md`](spec.md) v1.0.1. Issue [#444](https://github.com/plainprogrammer/wyrmshoard/issues/444). Nothing was
delivered and no connection to a mail server was opened in any of this: the app sends no email yet.

## Criteria

Short names: `parser` is `spec/lib/wyrms_hoard/mail_settings_spec.rb`, `boot` is `spec/config/mailer_boot_spec.rb`
(child processes in production, development and test), `image` is `spec/image_publishing_spec.rb`.

| Criterion | How it is verified |
|---|---|
| AC-1.1 | `boot`, "sends through the configured server, from the configured address, in production" |
| AC-1.2 to AC-1.4, AC-1.6 | `parser`, "the session built from the settings", over the mail library's own session |
| AC-1.5 | `parser`, "reads AUTHENTICATION=LOGIN…" and "removes surrounding spaces…" |
| AC-1.7 | `boot`, "sends from a sender with a display name…" |
| AC-2.1 | `boot`, "changes nothing in production with every variable removed, or empty" |
| AC-2.2, AC-2.3 | `boot`, the test and development examples |
| AC-2.4 | `image`, the environment key list and the two spec 112 examples |
| AC-3.1 | `parser`, "a mistake" |
| AC-3.2, AC-3.3 | `boot`, the server without a sender, and the password given as the sender or the port |
| AC-4.1 | Read: the README's Compose table (nine rows) and "Email"; the `.env` advice by the record below |
| AC-4.2 | Read: the README's Kamal step 2 names the SMTP password as a second, optional secret, and no sentence sends it to `env: clear:` |
| AC-4.3 | Read: "The mail settings", Named constants and Sources in the release and deploy area doc; the pointer in `CLAUDE.md` |
| AC-4.4 | `bin/ci checks` passes at `1dd3ed58`; `bin/ci fast` on the merge `e72e380f`: 5,295 examples, 0 failures, 1 pending (spec 111's Linux-only example). The full `bin/ci` is the pre-push hook on the pushed commit, and GitHub's |

## The `.env` advice (AC-4.1)

`docker compose config`, Docker Compose 5.8.0, on a scratch Compose file that passes the variables as `compose.yaml`
does, with dummy values in an `--env-file` (no `.env` of the repository was read). In this output `$$` is a literal `$`.

| Line in the env file | What the container gets |
|---|---|
| `WYRMS_HOARD_SMTP_PASSWORD=pa$word` | `pa`, with a warning that `word` is not set |
| `WYRMS_HOARD_SMTP_PASSWORD='pa$word$HOME'` | `pa$word$HOME`, as written |
| `WYRMS_HOARD_MAILER_FROM_ADDRESS=Wyrm's Hoard <hoard@example.org>` | `Wyrm's Hoard <hoard@example.org>` |
| `WYRMS_HOARD_MAILER_FROM_ADDRESS="Wyrm's Hoard <hoard@example.org>"` | `Wyrm's Hoard <hoard@example.org>` |

`podman compose` was not checked: the machine has no Podman.

## Implementation review

SPEC-ALIGNED (read-only Opus review at `e72e380f`, high effort): no Critical findings, two Important, five Minor. It ran
no tests. All seven are addressed in one fix pass, which was not reviewed again.

| Finding | What was done |
|---|---|
| Important: under Compose a misspelled name never reaches the app, and an older `compose.yaml` passes none of the settings, though the README said a mistake stops the boot | README, area doc and `docs/releasing.md` (an upgrade note) say so (`1dd3ed58`). Decision 5 holds wherever the name reaches the app |
| Important: AC-4.1's record did not exist | This file |
| Minor: `inspect` on the parsed settings printed the whole environment | Failing example first, then no environment is kept and `inspect` shows no value (`d0cf2267`) |
| Minor: Kamal writes a backslash in a secret doubled (`kamal` 2.13.0, `lib/kamal/env_file.rb`) | The README says to choose a password without one. Kamal's behaviour, read in its source and not run |
| Minor: two unclear README sentences | Reworded (`1dd3ed58`) |
| Minor: the specs index row read "Draft" and sat out of order | "Approved", after spec 111 (`1dd3ed58`) |

After the fixes: the parser, boot, image and no-encrypted-credentials specs, 97 examples, 0 failures.

## Deviations

- One implementer ran `bin/rails runner 'puts :ok'` in the production environment with `SECRET_KEY_BASE_DUMMY`, on the
  default `storage/` database paths, before the coordinator's instruction not to run such a command reached it. It
  printed `ok`, was not repeated, and `storage/` was not inspected.

## Owed to the maintainer

- The commented mail lines in `config/deploy.yml` (spec 112, Contracts; decision 8).
- The hosted-service design and the operator's own configuration use the bare `SMTP_*` and `MAILER_FROM_ADDRESS`; they
  must take the `WYRMS_HOARD_` names (decision 1).
- The host of links in an email is still `example.com` in production; #395 needs the instance's public address.

## Distillation

Distilled into [release and deploy](../../architecture/release-and-deploy.md) ("The mail settings", Scope, Named
constants, Sources, Distillation log) in `6ed729fa`; the spec is frozen by it. No ADR: the naming is ADR 0032's, applied.
The Distillation log row reads "spec 112's pull request" until the number is filled in after the merge.
