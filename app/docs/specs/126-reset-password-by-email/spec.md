# Feature 126: Reset a Password by Email

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-24; rulings P1 to P4 ruled by the maintainer, 2026-12-25)
**Version:** 1.2.3
**Created:** 2026-12-24
**Last Updated:** 2026-12-25
**Branch:** `126-reset-password-by-email`
**Issue:** [#395](https://github.com/plainprogrammer/wyrmshoard/issues/395)
**Decision record:** [ADR 0037](../../adr/0037-password-reset-by-signed-link.md)
**Plan:** retired in `5a128167bfdcda7533dadd179c15f0c1a43f91f7`; read it with `git show 5a128167bfdcda7533dadd179c15f0c1a43f91f7^:./docs/specs/126-reset-password-by-email/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`release-and-deploy.md`](../../architecture/release-and-deploy.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A person who forgets their password can't get back in by themselves: an admin, or the operator at a shell, has to set
a new one. That doesn't work for a hosted service and is a chore on a family instance. Spec 112 made the mail server a
setting; this is the first email the app sends.

## Goals

- A person gets a link by email and sets a new password with it, on an instance that can send mail.
- The answer to a request tells nothing about whether the address has an account.
- The link, its token and the address stay out of every log the app and its own web server write.
- An instance that can't send mail shows no trace of the feature, and the operator command stays the way.

## Non-Goals

- Public sign-up (#396), email verification, invitations by email, and every other email, a "your password was
  changed" notice included.
- Changing your password while signed in, or your email address.
- Second factors, or a reset an admin starts.

## Users and Context

**Primary users:** a collector who has forgotten their password, signed out, often on a phone, opening the link from
their mail app.
**Secondary users:** the operator, who decides whether the instance sends mail.
**User mental model:** "Forgot your password?" under the sign-in form, an email with a link, a new password twice.

## Decisions

1. **The feature is on only when the instance can send mail and knows its own address.** Mail: SMTP is configured
   (`WYRMS_HOARD_SMTP_ADDRESS`, spec 112 decision 3). Address: decision 2. One reader, `PasswordReset.available?`,
   answers for pages, controllers and jobs. When it is off, the sign-in page has no link and every reset route answers
   404.
2. **The instance's address is a new setting, `WYRMS_HOARD_URL`** (ruling P1, ruled by the maintainer, 2026-12-25): the address people use to
   reach the instance. `WyrmsHoard::MailSettings` parses it, with the nine mail variables, at boot in production and
   development, and it sets Action Mailer's default protocol, host and port. Links in email are built from it alone,
   never from a request, so a forged `Host` header can't point a victim's link at another site.
   - Accepted: `http` or `https`, then a host name, an IPv4 address or a bracketed IPv6 address, an optional port
     from 1 to 65535 and an optional trailing slash. Scheme and host are read in any case; surrounding spaces are
     removed; a blank value is unset; a port that is the scheme's default is left out of links.
   - Anything else stops the boot, naming the variable and holding no value (spec 112 decision 5): no scheme or
     another, a user name or password, a path, a query, a fragment, no host, an empty port, a space inside, a
     non-ASCII host (write it as `xn--…`).
   - `http` with `WYRMS_HOARD_HTTPS=true` stops the boot, naming both: the link would open unprotected first.
   - SMTP configured and no address: the app boots, the feature is off, and after initialisation each process writes
     one `warn` line naming `WYRMS_HOARD_URL`. An instance that set up SMTP before this release keeps starting.
   - An address and no SMTP: accepted and unused.
3. **The token is signed, expiring and single use, and nothing about it is stored.** It replaces the reset token Rails
   defines on `User`. It is signed with the instance's secret and holds the user's id and one digest of their password
   salt and email address, so neither is readable in it (the id is, which is accepted). It works for **30 minutes**
   (ruling P2, ruled by the maintainer, 2026-12-25). It stops working when the password changes, by this link or any other way, when the address
   changes, when the user is deleted, and when its time is up. Asking again doesn't cancel an earlier link.
4. **The token travels in the link's fragment** (ruling P3, ruled by the maintainer, 2026-12-25), `…/password_reset/edit#token=…`, which a browser
   never sends to a server, so no web server or proxy log can hold it. The page moves it into the form with a small
   script and takes it out of the address bar. The page's "Reset link" field shows whenever it is empty (scripting
   off, or no fragment) and the person pastes the link from the email; holding a token, it is hidden where scripting
   runs.
5. **A reset ends every session of that user**, the one in the browser that did it included (that browser is signed
   out, whoever it was signed in as), as an admin's new password and the operator command already do (spec 004
   AC-5.3, AC-5.7). It signs no one in: the person signs in with the new password.
6. **Limits**, counted where the sign-in limit's are:

   | What | Limit | Over it |
   |---|---|---|
   | Asking, per client address | 10 in 3 minutes and 20 in an hour | 429 |
   | Asking, the whole instance | 500 in an hour | 429 |
   | Asking, per submitted email address | 3 in 15 minutes and 10 in 24 hours | The usual 303, nothing queued |
   | Setting a password, per client address and submitted token | 10 in 3 minutes | 429 |

   A client is its address; an IPv6 one is its /64, so the addresses within one /64 are one client. An IPv4
   address written as IPv6 (`::ffff:…`) is that IPv4 address. The limit on
   setting a password counts by token too, so people behind one address can't block each other's last step. They are
   checked in that order, and a request one refuses doesn't count against a later one. The per-address
   count is the same for an address with an account and one without, and is kept under a keyed digest of the address
   as the app would store it, never the address. It answers as usual, so someone else asking for your address can't
   be seen; no answer says whether an address was asked for lately.
7. **The request does the same work for every address:** it looks the address up once and queues one job, with the
   user's id or nothing and the time of asking. No mail is built, no token made and no password hashed in the request.
   The job makes the token when it sends, so a token is never in the queue's database. It sends nothing, and succeeds,
   when the feature is off, when there is no user, when the asking is more than the token's lifetime old, or when the
   stored address doesn't read as exactly one mailbox.
8. **A delivery that fails for a passing reason is tried 3 times** in all, waiting 15 and then 60 seconds. Passing:
   the server unreachable or not answering (`Net::OpenTimeout`, `Net::ReadTimeout`, `Errno::ECONNREFUSED`,
   `ECONNRESET`, `EHOSTUNREACH`, `ENETUNREACH`, `SocketError`, `EOFError`) and a temporary refusal
   (`Net::SMTPServerBusy`). Every other failure fails at once. A failed job shows on the admin jobs page; retrying it
   there sends a new link while the asking is within the token's lifetime, and nothing after.
9. **Nothing the app writes about a delivery holds the address, the link or the token.** Action Mailer's own log
   lines are turned off in every environment, because a failure's message can quote the recipient and its `debug`
   line is the whole message. The job replaces any error from building or delivering with its own, with no cause,
   whose message is the original's class and the server's three-digit status where there is one. The job logs its own
   line with the user's id.

## Rulings

Asked at Gate A, and each ruled by the maintainer, 2026-12-25, as recommended: **P1** (the address setting, decision 2), **P2** (the lifetime, decision 3), **P3** (the
token in the fragment, decision 4), **P4** (500 askings an hour for the instance, with 20 an hour for one client, decision 6).

## User Stories

### Story 1: Ask for a link

**As a** collector who forgot their password
**I want** to ask for a reset link
**So that** I can get back in without asking anyone

**Acceptance criteria:**

- [ ] **AC-1.1** Given the feature is on and a visitor on the sign-in page When they follow "Forgot your password?"
  Then they see "Reset your password" with one "Email" field and "Send reset link"
- [ ] **AC-1.2** Given a user's email address, in any letter case and with surrounding spaces When it is submitted
  Then the answer is a 303 to sign-in saying "If an account uses that address, a link to set a new password is on its
  way to it.", and one job is queued that sends one email to that user
- [ ] **AC-1.3** Given an address no user has, a blank one or one that is no address When it is submitted Then the
  status, the message and the page are those of AC-1.2, one job of the same kind is queued, and it sends nothing
- [ ] **AC-1.4** Given the queued job for a user When it runs Then one email is sent to the user's address from the
  configured sender, with the subject "Reset your Wyrm's Hoard password", a text part and an HTML part, each holding
  the link `<address>/password_reset/edit#token=…`, that this link works once and for 30 minutes, and that a person
  who didn't ask can ignore it
- [ ] **AC-1.5** Given the feature off, a user deleted after asking, an asking more than 30 minutes old, or a stored
  address that reads as two mailboxes or none When the job runs Then nothing is sent and the job succeeds
- [ ] **AC-1.6** Given a signed-in user When they open the request page or submit it Then they are sent to the
  collection and nothing is queued

### Story 2: Set a new password

**As a** collector with a reset link
**I want** to set a new password
**So that** I can sign in again

**Acceptance criteria:**

- [ ] **AC-2.1** Given a live link and a browser that runs scripts When it is opened Then the page "Set a new
  password" shows "Password" and "Confirm password" and no link field, and the address bar no longer holds the token
  (browser-level)
- [ ] **AC-2.2** Given a live link and no script to read its fragment When the person pastes the whole link, with
  surrounding spaces, angle brackets or percent-encoding, into "Reset link" and enters a new password twice Then the
  password is changed
- [ ] **AC-2.3** Given a live token and a password of at least 12 characters with a matching confirmation When it is
  submitted Then the old password no longer signs in, the new one does, every session of that user is gone, the
  submitting browser has no session, and the answer is a 303 to sign-in saying "Your password is changed. Sign in
  with the new one."
- [ ] **AC-2.4** Given a live token When the password is blank or missing, under 12 characters, over 72 bytes, or the
  confirmation is missing or different Then the answer is 422 with the message under its field, the password and the
  sessions are unchanged, and the form still carries the token, which still works
- [ ] **AC-2.5** Given a token that is expired, altered, empty, already used, for a user since deleted, or issued
  before the user's password or email address changed When it is submitted with any password Then the answer is 422
  "That link has expired or has already been used." with a link to ask for a new one, no password is hashed and
  nothing changes
- [ ] **AC-2.6** Given a token that was live when a submission was checked and is dead by the time it writes (another
  submission of it, or another password change, in between) When it writes Then it changes nothing and gets AC-2.5's
  answer
- [ ] **AC-2.7** Given a live link opened in a browser signed in as another user When the password is changed Then
  that browser is signed out, the other user's password and their other sessions are unchanged
- [ ] **AC-2.8** Given scripting on, no fragment and no token carried from a refused submission (the page opened by
  hand, or reloaded after the script took the token out) When the page is shown Then the "Reset link" field is there
  (browser-level)
- [ ] **AC-2.9** Given a live token When its readable parts are decoded Then they hold no email address

### Story 3: An instance that can't send mail

**As an** operator
**I want** the feature to appear only when it can work
**So that** nobody waits for an email that never comes

**Acceptance criteria:**

- [ ] **AC-3.1** Given SMTP is not configured, or `WYRMS_HOARD_URL` is unset or blank When the sign-in page is shown
  Then it has no "Forgot your password?", and `GET /password_reset/new`, `POST /password_reset`,
  `GET /password_reset/edit` and `PATCH /password_reset` answer 404, a live token included
- [ ] **AC-3.2** Given a production process with SMTP configured and no `WYRMS_HOARD_URL` When it boots Then it
  starts and logs one line naming `WYRMS_HOARD_URL`; with neither set, or both, no such line
- [ ] **AC-3.3** Given each refused value of decision 2, and an `http` address with `WYRMS_HOARD_HTTPS=true` When the
  settings are read Then each raises an error naming the variable (both, for the last) and holding no value, and a
  production process given one exits non-zero with neither output holding it
- [ ] **AC-3.4** Given `WYRMS_HOARD_URL=https://hoard.example.org:8443/` and a request whose `Host` header names
  another site When a link is emailed Then it starts `https://hoard.example.org:8443/password_reset/edit`, and with
  `HTTPS://Hoard.Example.org:443` it starts `https://hoard.example.org/password_reset/edit`
- [ ] **AC-3.5** Given `compose.yaml` When it is read Then it passes `WYRMS_HOARD_URL` as `"${WYRMS_HOARD_URL:-}"` and
  names it in its header, and `spec/image_publishing_spec.rb` checks both
- [ ] **AC-3.6** Given the README When an operator reads it Then the variable table lists `WYRMS_HOARD_URL`, the
  "Email" section says that password reset needs it and SMTP, to turn off the mail provider's click tracking and link
  rewriting, and that behind a proxy missing from `WYRMS_HOARD_TRUSTED_PROXIES` every client shares one limit; the
  operator command is still documented for an instance without mail (verified by reading)

### Story 4: Nothing leaks and nothing floods

**As an** account holder
**I want** the reset path to give nothing away
**So that** it can't be used against me

**Acceptance criteria:**

- [ ] **AC-4.1** Given logging at `debug` When a link is asked for, sent and used, when a submission is refused, and
  when the delivery method itself raises an error quoting the recipient (through Action Mailer's real delivery, not a
  stub of the mailer) Then no log line holds the token, the link or the email address
- [ ] **AC-4.2** Given a known and an unknown address When each is submitted Then both requests run the same number of
  queries, queue one job, and build no mail, make no token and hash no password
- [ ] **AC-4.3** Given 3 askings for one address within 15 minutes, or 10 within 24 hours, from any clients and in any
  letter case When another arrives Then the answer is AC-1.2's and nothing is queued, for a known and an unknown
  address alike, and another address is not refused
- [ ] **AC-4.4** Given 10 askings from one client within 3 minutes, 20 from one client within an hour, or 500 from
  all clients within an hour When
  another arrives, for any address Then it is 429 "Too many attempts. Try again in a few minutes.", queues nothing and
  doesn't count against that address
- [ ] **AC-4.5** Given 10 submissions of a new password with one token from one client within 3 minutes When an
  eleventh arrives Then it is 429 with the same words, the form still carries the token, and nothing is changed; the
  same client with another token is not refused
- [ ] **AC-4.10** Given any answer of a reset page, over a limit or not Then its `X-Runtime` header says `0`
- [ ] **AC-4.9** Given IPv6 addresses in one /64 When they ask or set a password Then they are counted as one client
- [ ] **AC-4.6** Given the request and new-password pages When they are answered Then they are sent `no-store`, ask
  Turbo to keep no snapshot, and load nothing from another origin
- [ ] **AC-4.7** Given a delivery that fails for a passing reason of decision 8 When the job runs Then it is tried 3
  times and then fails; any other failure fails on the first try; the recorded message holds the error's class, the
  server's status where there is one, and no address
- [ ] **AC-4.8** Given a user's new password set by this flow When it is written Then the digest and the deletion of
  their sessions happen in one write transaction, and the password was hashed before it opened (shown in a
  `:committed` example, outside the suite's own transaction)

## Functional Requirements

### FR-1: The reset flow

**Must:**
- Offer it only when decision 1 holds.
- Keep every state-changing request behind the forgery check, and read only the email address, the token and the two
  passwords; a parameter that isn't a string counts as blank.
- Send mail only from a job.

**Must not:**
- Say, by message, status, redirect, limit or work done, whether an address has an account.
- Build a link from anything in a request.
- Change a password on a `GET`, so a mail scanner that follows links changes nothing.
- Sign anyone in.
- Put the email address in a URL, a redirect's included.

### FR-2: The token

**Must:**
- Expire after the lifetime, and stop working as decision 3 says.
- Be handled in this order on a submission: the limit; the token checked; the password validated and hashed; then one
  write transaction that reads the user again, past the query cache, checks the token again, writes the digest and
  deletes the sessions.

**Must not:**
- Be stored, queued, logged, or placed in a URL's path or query.
- Carry the email address or a password in a readable form.

## Design and Contracts

### Data Model

No table, column or migration. Nothing new for the export format or the backup. The password write is the user's
`password_digest`; the sessions are deleted, and their bulk selections, Undo records and Got it record go with them
(spec 006 FR-4, FR-6; spec 117 AC-5.2).

### Interface Contracts

| Request | Answer |
|---|---|
| `GET /password_reset/new` | 200, the request form |
| `POST /password_reset` (`email_address`) | 303 to `/session/new` with AC-1.2's notice; 429 over a limit |
| `GET /password_reset/edit` | 200, the new-password form, whatever the fragment holds |
| `PATCH /password_reset` (`token`, `password`, `password_confirmation`) | 303 to `/session/new`; 422 (AC-2.4, AC-2.5); 429 |

- `token` is the token alone or a whole reset link. The server alone tidies it: it trims spaces, drops angle
  brackets, takes what follows `#token=` when that is there, stops at the first whitespace, and percent-decodes
  without turning `+` into a space. The script puts the fragment's value into the field as it is. The field has
  `autocomplete="off"`.
- Order of checks for all four: the first-run redirect every page has, the feature (404), for the first two the
  signed-in redirect to the collection, then the limits. No sign-in is required; the last two work signed in or out,
  and a signed-in user's submissions to the first two don't count.
- A 429 renders the page it came from: the request form with the address as typed, or the new-password form with the
  token and no password.
- `PasswordReset::DeliveryJob` (queue `default`): the user's id or nil, and the time of asking.
  `PasswordResetMailer`: the one message. `PasswordReset::DeliveryFailed`: the replacement error, with a subclass
  `PasswordReset::DeliveryDeferred` for a passing reason, the only one retried (no jitter on the waits).
- `Rails.configuration.x` holds whether SMTP is configured and the address; the environment files set them from
  `MailSettings`. The test environment never reads the environment (spec 112 decision 6); an example turns the
  feature on with the `:password_reset` tag.
- Filtered from logs: `token`, `password`, `password_confirmation`, `email_address` (the existing filter list).

### Words

Request page: "Reset your password"; "Enter the email address you sign in with. If an account uses it, a link to set a
new password is sent there."; "Send reset link". New-password page: "Set a new password"; "This signs you out on every
device."; "Reset link" with "Paste the whole link from the email."; "Password" with "At least 12 characters.";
"Confirm password"; "Set new password". Both use the `AuthPage` pattern. The email is plain: no images, colours or
web fonts.

## Non-Functional Requirements

### Performance

- Beyond what every signed-out page runs, a request to ask for a link does the limits' counts, one lookup by address
  and one queue insert.

### Security

- Guessing a token means forging a signature; the limits bound the work and the mail, not the guessing.
- One address gets at most 3 reset emails in 15 minutes and 10 in a day, however many clients ask; the instance
  queues at most 500 askings an hour.
- Accepted: a sign-in that checked the old password just before a reset committed can still create its session (the
  admin's password change has the same window today): [#561](https://github.com/plainprogrammer/wyrmshoard/issues/561).
- Accepted: someone who keeps asking for an address can keep its owner from getting a link of their own for as long
  as they keep it up, since each window can be filled again as it ends. The owner still gets the messages those
  askings send, each with a working link.
- Accepted: 25 clients (25 IPv4 addresses, or 25 IPv6 /64s, which one network with a shorter prefix holds) can reach the instance's limit each hour
  and keep reset off for everyone for as long as they keep it up (ruling P4). In both cases an admin or the operator
  command still sets a password.
- Rails states each request's run time in the `X-Runtime` header, and an over-limit request does less work (no
  lookup, no queued job). Removing the statement is cheap, so it is done: every reset page sends the header with a
  constant `0`, which the middleware that adds it keeps (in the reset controller, nothing app-wide), the answer to a
  refused forgery token included. A server error's page, which Rails draws, states its own time and says nothing about an
  address.
- Accepted: a client can still time answers itself, so enough samples can show that an address is over its limit. It
  says nothing about whether the address has an account, which does the same work either way.
- Accepted, as for sign-in: behind a proxy the app doesn't trust, every person is one client, and so is everyone
  behind one shared address (NAT, carrier NAT, one /64) or behind a translator that puts every IPv4 visitor in one
  IPv6 prefix. One of them can use up that client's askings.
- Accepted, as for sign-in: a machine on a trusted network that reaches the app over plain HTTP (the Compose path)
  can name its own client address in `X-Forwarded-For`, another's included, and so can reach the instance's limit
  alone. It can't get more mail to any address, or block another person's step of setting a password.

### Reliability

- A missed or failed email costs nothing: ask again, or use the operator command.
- Under a restore from a backup, a link issued for the restored password works again until its time is up (accepted).

### Hosted door

Nothing shows an operator or admin a token or a link. Cost per account is bounded by decision 6. Nothing is stored per
account. It works with hosted mode on or off.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| SMTP is down or slow | The request answers as always; the job retries, then fails and shows on the admin jobs page |
| Development, where Action Mailer raises no delivery error | The job succeeds although nothing was sent, as any mail there |
| Wrong SMTP password | The job fails at once, with the error's class and status (535), on the admin jobs page |
| The link is opened after 30 minutes | The page opens; submitting gets AC-2.5's answer |
| The queue database is busy | The request fails as any write does, alike for every address |
| The mail app shortens or rewrites the link and drops the fragment | The "Reset link" field shows; the person pastes the link from the email |
| The operator removes SMTP with links outstanding | The routes are 404; the operator command remains |

## Supersedes

- Spec 004, in part: FR-2 "Must not: send email", the Non-Goal "Email of any kind, including password reset by email"
  and the matching Out of Scope lines, for this one email.
- Rails' default in `User`: its 15-minute reset token is replaced.
- Spec 112, in part: AC-4.1's README sentence that the app sends no email, and the settings list, which gains
  `WYRMS_HOARD_URL`. Its deferred link host is delivered here.

## Documents that change

`README.md`, `compose.yaml`, `docs/releasing.md` (upgrade note: an older `compose.yaml` passes no
`WYRMS_HOARD_URL`, and an older image ignores it), the area docs
[tenancy and accounts](../../architecture/tenancy-and-accounts.md) and
[release and deploy](../../architecture/release-and-deploy.md), the design system's `AuthPage`, `CLAUDE.md`'s pointer,
the specs and ADR indexes.

**Owed to the maintainer:** under `env: clear:` in `config/deploy.yml`, with spec 112's lines:

```yaml
# The address people use to reach this instance, for links in email (password reset needs it).
# WYRMS_HOARD_URL: https://hoard.example.com
```

## Open Questions

P1 to P4 under Rulings.

## Out of Scope (Future Considerations)

- A notice by email that a password changed; "sign out everywhere" without a reset; cancelling earlier links when a
  new one is asked for.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.2.3 | 2026-12-25 | Rulings P1 to P4 ruled by the maintainer, 2026-12-25, all as recommended; no rule changed |
| 1.2.2 | 2026-12-24 | From the implementation review: a refused forgery token is answered with no run time too; a server error's page is the exception |
| 1.2.1 | 2026-12-24 | The third review's smaller limits accepted in words: shared addresses, and a client in a trusted range |
| 1.2.0 | 2026-12-24 | The coordinator's ruling: the reset pages state no run time (`X-Runtime` is `0`); AC-4.10 |
| 1.1.0 | 2026-12-24 | From the plan's read-only Fable review: an IPv6 client is its /64; the set-password limit counts by client and token; the accepted limits say that both lockouts renew and that timing shows an address over its limit; AC-4.9 |
| 1.0.0 | 2026-12-24 | Written from issue #395, with the read-only Fable review's round 1 applied: Action Mailer's log lines and error messages, the token's digest, the instance-wide limit, the order of the write, `http` under HTTPS, the named contracts and the accepted limits; then round 2's one major (a per-client hourly limit, ruling P4) and its minors |
