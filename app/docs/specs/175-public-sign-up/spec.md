# Feature 175: Public Sign-up That Resists Abuse

**Type:** architectural
**Status:** Approved (Gate A, by the coordinator under the maintainer's delegation, 2026-12-27; rulings P1 and P2 ruled by the maintainer, 2026-12-27)
**Version:** 1.3.0
**Created:** 2026-12-27
**Last Updated:** 2026-12-27
**Branch:** `175-public-sign-up`
**Issue:** [#396](https://github.com/plainprogrammer/wyrmshoard/issues/396)
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `83f9bb17ffc04a27a2777d888d8fa04e0454dabd`; read it with `git show 83f9bb17ffc04a27a2777d888d8fa04e0454dabd^:./docs/specs/175-public-sign-up/plan.md`

## Rulings

Each asked at Gate A and ruled by the maintainer, 2026-12-27, as recommended: **P1**, an unconfirmed account can do
nothing and has no session until it is confirmed (decision 2); **P2**, the limit figures (decisions 8 and 9), "Send
again"'s included.

---

## Problem Statement

A hosted instance wants sign-up open to the public. Today a sign-up takes any address unchecked, signs the person in at
once and can be repeated without end, so one person could fill an instance with accounts, or take an address that isn't
theirs. This feature makes a new account prove its address before it can be used, and bounds how often anyone can ask.

## Goals

- On a hosted instance, an account made by public sign-up can do nothing until its address is confirmed by a link sent
  to that address.
- Sign-ups and confirmation messages are limited per client, per submitted address and for the instance.
- No answer of the sign-up, sign-in or confirmation pages says whether an address already has an account.
- No account that has ever been signed in to, and no self-hosted instance, is locked out or behaves differently, but
  for the address rule of decision 16.

## Non-Goals

- Plan limits (#394), paying (#397), children's sign-ins and the legal pages (#400).
- A captcha, a block list of mail domains or any third-party service.
- Changing your own email address or password while signed in.
- Confirming addresses on a self-hosted instance, or those of accounts an admin or the operator makes.
- Invitations by email, and every email but the two this spec and the one spec 126 name.

## Users and Context

**Primary users:** a person signing up to a hosted instance, often on a phone, opening the link from their mail app.
**Secondary users:** the operator who runs the hosted instance; the owner of an address someone else typed.
**Usage context:** once per account.
**User mental model:** sign up, open the email, click, use the app.

## Terms

- **Confirmation is on:** hosted mode is on. **Confirmation can be sent:** confirmation is on, the instance can send mail
  and knows its own address (the test spec 126 decision 1 makes). One reader answers each, for pages, controllers, jobs
  and routes.
- **Waiting account:** a user made by public sign-up whose address isn't confirmed. **Confirmed:** every other user.
- **Confirmation message**, **already-registered message:** the two emails of decision 5.
- **Holds nothing:** the user's own collection has none of these, and nor has their household's collection where there is
  one: a copy (a lot), a wish, a place, a deck (its zones and proxies with it), a stored import upload, a scanner sitting
  or a number-entry list.

## Decisions

1. **Confirmation is a feature of hosted mode, with no setting of its own.** With hosted mode off, sign-up, sign-in,
   password reset and every page behave as before this spec, and this spec adds no limit. Decision 16 alone holds in
   every mode. Apart from this spec, in both modes, one client can send the sign-up form 60 times in 3 minutes; past
   that the page says to try again in a few minutes.
2. **A waiting account can do nothing but be confirmed** (ruling P1). It has no session: sign-in with its right password is
   answered exactly as a wrong password. So it can't see or change a collection, join, name or invite to a household,
   import or scan, and no page needs to know about it. While confirmation is on, every failed sign-in says, under the
   usual words, "If you just signed up, open the link we sent you first." with a way to have it sent again: the same
   words for every address and every failure.
3. **Sign-up doesn't sign in, and answers the same for every address.** When confirmation can be sent, an accepted
   submission answers with the "Check your email" page, whether the address was new, had a waiting account or had a
   confirmed one. A new address gets a waiting account; a taken one changes nothing. The lookup and any insert share
   one write transaction, which takes the database's write lock on both paths, so two sign-ups for one new address make
   one account and the second is answered as a taken address.
4. **The link proves the address and the password together.** The page the link opens asks for the account's password
   and has one button. Opening it changes nothing. Only the right password with a live link confirms, and then signs
   the person in. So nobody can have another person confirm an account whose password they chose. A person who finds
   their address already taken sets a password of their own with "Forgot your password?", which the refusal and the
   message both point to; that confirms the account.
5. **Two new emails, both sent from a job.** The **confirmation message** goes to a waiting account: it holds the link,
   that it works for 24 hours, that a person whose password doesn't work can use "Forgot your password?" on the sign-in
   page, and that a person who didn't sign up can ignore it. The **already-registered message** goes to a confirmed
   account whose address was typed into sign-up or "Send again": it says an account exists, with a link to sign in and
   one to ask for a password reset. Neither holds anything the person who typed the address chose: no name, no other
   text of theirs.
6. **The link is signed, expiring and stored nowhere,** built as spec 126's reset link is (its decisions 2, 3, 4 and 9):
   from `WYRMS_HOARD_URL` alone, with the token in the fragment. The token has a purpose of its own, so it sets no
   password and a reset token confirms nothing. It works for **24 hours**, and stops working when the account is
   confirmed (so it works once), when the password or the address changes, and when the account is deleted. Asking again
   cancels no earlier link.
7. **An address can't be changed by the person who is waiting.** Whoever mistyped signs up again with the right address;
   the mistaken account is removed by decision 10. An admin's change of the address ends outstanding links.
8. **Limits on signing up** (ruling P2). A submission counts when its fields are acceptable, whether or not the address is
   taken or over decision 9's limit, and it is counted in one step before anything is made. A submission with a field
   error is answered with the error and counts nothing, over a limit or not.

   | What | Limit | Over it |
   |---|---|---|
   | Sign-ups, per client | 10 in an hour and 20 in 24 hours | 429 |
   | Sign-ups, the whole instance | 200 in an hour | 429 |

   These are beside the cap on every sign-up form one client sends (decision 1), which is checked first.

9. **Limits on the messages** (ruling P2). "Send again" has limits of its own, counted apart from sign-up's:

   | What | Limit | Over it |
   |---|---|---|
   | "Send again", per client | 10 in 3 minutes and 20 in an hour | 429 |
   | "Send again", the whole instance | 200 in an hour | 429 |
   | Messages, per submitted address, sign-up and "Send again" together | 3 in 15 minutes and 10 in 24 hours | The usual answer, nothing made or sent |

   The confirm page takes at most 10 submissions in 3 minutes per client and submitted token, and answers 429 over it.
   A client is what spec 126 decision 6 says it is. The limits are checked in the order client, instance, address; one
   that refuses counts nothing against a later one. Counts are kept where the sign-in
   limit's are, an address only as a keyed digest, under a purpose apart from reset's. For these counts an address is
   read as stored but without a plus tag (its local part from the first "+"); accounts and uniqueness are unchanged.
10. **A waiting account older than 7 days is deleted** by a nightly job, with its account and household of one, so the
    address is free again. The job deletes only while confirmation can be sent. Each delete is its own write, which
    reads the user again past the query cache and leaves them unless they are still waiting, still that old, not an
    admin, they hold nothing (Terms) and their household holds no one else. A refusal of the model is skipped.
11. **Proving the address another way confirms.** A password set from a reset link confirms a waiting account. This is
    safe because a waiting account holds nothing anyone else chose but its name (accepted, below): a later change that
    lets a waiting account hold anything must revisit it.
12. **The operator and the admin vouch.** The operator's command, the admin's "Add a user" and the first run make
    confirmed users. The command setting an existing user's password, and an admin setting a new password or giving
    the admin flag, confirm a waiting one, so no admin is ever waiting. An admin's other edits confirm nothing. In
    hosted mode the users page labels a waiting user "Unconfirmed".
13. **An account that is used is confirmed.** With hosted mode off a waiting account signs in like any other, and the
    write that makes its session confirms it. A request whose session belongs to a waiting user (one made by an older
    image, which knows nothing of waiting) confirms them too. So an account that has ever been used is never waiting. A
    reset and the operator's command confirm in either mode. Nothing shows any of this with the mode off.
14. **Every account that exists at the upgrade is confirmed.** A user is waiting only when public sign-up marked them so;
    nothing is backfilled, and neither the upgrade nor switching hosted mode on marks anyone.
15. **A hosted instance that can't send mail closes public sign-up,** whatever the sign-up setting says, and the sign-up
    page shows it as closed. The first run still works. The users page says that sign-up is open but waits for mail.
16. **An address is taken only when written plainly,** in every mode: at every sign-up, the first included, when an
    admin adds a user or changes a user's address, and when the operator command makes a user. Plainly written: the mail
    library reads it as exactly one mailbox, that mailbox is the whole of what was typed, and it holds no quote or
    backslash. It holds ASCII characters only, in every mode, a self-hosted instance included; a domain may be given in
    its `xn--` form (the maintainer's ruling of 2026-12-27). Anything else gets the usual message for a malformed address,
    but for an address outside ASCII, whose message says what to type instead. An account that exists keeps working: it
    signs in, resets its password and is edited, and its address is asked only when it changes.

## User Stories

### Story 1: Sign up and be told to check email

**As a** person signing up to a hosted instance
**I want** to be sent a link
**So that** I can start using my account

**Acceptance criteria:**

- [ ] **AC-1.1** Given sign-up is open, confirmation can be sent, and an address no user has When a valid sign-up is
  submitted Then a waiting account exists, no session is made, the answer is a 303 to the "Check your email" page, and
  one job is queued that sends the confirmation message to that address
- [ ] **AC-1.2** Given an address, in any letter case and with surrounding spaces, that a confirmed user has When a valid
  sign-up is submitted Then the status, the redirect and the page are those of AC-1.1, no user, account or household
  is made or changed, and one job is queued that sends the already-registered message
- [ ] **AC-1.3** Given an address a waiting account has When a valid sign-up is submitted with another name and password
  Then the answer is AC-1.1's, the waiting account keeps its name and password, and a confirmation message is queued
- [ ] **AC-1.4** Given a blank or refused name, an address that isn't one mailbox, a short password or a confirmation
  that doesn't match When submitted Then the answer is 422 with the messages under their fields, nothing is made or
  queued, and no message says the address is used, for a taken address as for a new one
- [ ] **AC-1.5** Given the queued job for a waiting account When it runs Then one message is sent from the configured
  sender, with the subject "Confirm your email for Wyrm's Hoard", a text part and an HTML part, each holding
  `<address>/email_confirmation/edit#token=…` and what decision 5 says, and neither holding the account's name
- [ ] **AC-1.6** Given the queued job for a confirmed user When it runs Then the message's subject is "You already have a
  Wyrm's Hoard account" and both parts link `<address>/session/new` and `<address>/password_reset/new`
- [ ] **AC-1.7** Given the job's user is gone, a confirmation whose user has since been confirmed, an asking more than
  24 hours old, an instance that can't send or a stored address that isn't one mailbox When the job runs Then nothing is
  sent and the job succeeds

### Story 2: Confirm the address

**As a** person with a confirmation link
**I want** to confirm my address
**So that** I can use my account

**Acceptance criteria:**

- [ ] **AC-2.1** Given a live link and a browser that runs scripts When it is opened Then the page shows "Password" and
  "Confirm email", no link field, and the address bar no longer holds the token (browser-level); and the account is
  still waiting
- [ ] **AC-2.2** Given a live token and the account's password When submitted Then the account is confirmed, a session of
  that user is made, the answer is a 303 to the collection saying "Your email is confirmed.", and any session the
  browser had is ended
- [ ] **AC-2.3** Given a live token and another password When submitted Then 422 "Password is incorrect.", the account is
  still waiting, no session is made, the form still carries the token, and the page links "Forgot your password?"
- [ ] **AC-2.4** Given a token that is expired, altered, empty, already used, a reset token, for a deleted user, or issued
  before the password or address changed When submitted with any password Then 422 "That link has expired or has
  already been used.", with links to sign in and to have it sent again, nothing changes and no password is checked
- [ ] **AC-2.5** Given a token live when checked and dead when the write happens When it writes Then it changes nothing
  and gets AC-2.4's answer
- [ ] **AC-2.6** Given no script to read the fragment When the whole link is pasted into "Confirmation link", with
  spaces, angle brackets or percent-encoding, with the password Then the account is confirmed

### Story 3: Waiting

**As a** person who signed up but hasn't confirmed
**I want** to get the message again
**So that** a lost email doesn't lock me out

**Acceptance criteria:**

- [ ] **AC-3.1** Given confirmation on and a waiting account When it signs in with its right password Then the status,
  the page and the words are those of a wrong password and no session or cookie is made; that page, for every failed
  sign-in while confirmation is on, a refusal over the sign-in limit included, holds decision 2's line and a link to the
  "Check your email" page
- [ ] **AC-3.2** Given any waiting account When the app's session-making is asked for one with confirmation on Then none
  is made, whichever path asks; and a check fails on any other code that makes a session
- [ ] **AC-3.3** Given an address When it is submitted to "Send again" (on the "Check your email" page) Then the answer is
  a 303 to that page, "If that address can be used, we've sent it again.", the same for a waiting, a confirmed and an
  unknown address, and exactly one job is queued for each of the three: it sends the confirmation message to a waiting
  account, the already-registered message to a confirmed one, and nothing when the address is nobody's
- [ ] **AC-3.4** Given a signed-in user When they ask for the "Check your email" page or submit "Send again" Then they are
  sent to the collection and nothing is queued
- [ ] **AC-3.5** Given hosted mode is off When any confirmation route is asked for Then it is 404; a waiting account signs
  in, uses the app and is confirmed from then on; and no page shows "Unconfirmed" or the sign-up line of decision 15
- [ ] **AC-3.6** Given a waiting account, hosted mode on or off When a password is set from a reset link or by the
  operator command Then it is confirmed
- [ ] **AC-3.7** Given a waiting user When an admin sets a new password or gives the admin flag Then they are confirmed;
  an admin's change of name or address alone confirms nothing

### Story 4: Abuse is limited

**As an** operator of a hosted instance
**I want** sign-up to have limits
**So that** nobody can fill the instance or flood a mailbox

**Acceptance criteria:**

- [ ] **AC-4.1** Given 10 counted sign-ups from one client within an hour, or 20 within 24 hours When another arrives
  Then 429 "Too many attempts. Try again later.", the form as typed but for the passwords, and nothing is made or
  queued; the tenth and twentieth were accepted
- [ ] **AC-4.2** Given 200 counted sign-ups from all clients within an hour When another arrives from any client Then it
  is AC-4.1's answer
- [ ] **AC-4.3** Given sign-ups for taken addresses, or for an address over its limit When they arrive Then each counts
  against the client and the instance exactly as a sign-up for a new address does
- [ ] **AC-4.4** Given 3 messages asked for one address within 15 minutes, or 10 within 24 hours, by sign-up or "Send
  again", in any letter case and with or without a plus tag When another names it Then the usual answer, no account is made and nothing is queued, for
  a taken and an unused address alike, and another address is not refused
- [ ] **AC-4.5** Given 10 "Send again" from one client within 3 minutes, 20 from one client within an hour, 200 from all
  clients within an hour, or 10 submissions of one token from one client within 3 minutes When another arrives Then 429
  and nothing is queued or changed, and the sign-up counts are untouched
- [ ] **AC-4.6** Given IPv6 addresses in one /64 When they sign up Then they are counted as one client
- [ ] **AC-4.7** Given any answer of a confirmation route, and of a sign-up submission with confirmation on, a 404, a 429
  and a refused forgery token included, Then its `X-Runtime` header says `0`
- [ ] **AC-4.8** Given logging at `debug` When a person signs up, is sent the message, confirms, is refused and a
  delivery raises an error quoting the recipient Then no log line holds the token, the link or the address, and no job's
  stored arguments or error holds them

### Story 5: Nothing else changes

**As a** self-hoster, or a person who already has an account
**I want** this to leave me alone
**So that** an upgrade breaks nothing

**Acceptance criteria:**

- [ ] **AC-5.1** Given hosted mode off and sign-up open When a valid sign-up is submitted Then the user is signed in and
  in their collection with no message queued, a taken address answers "Email is already used", and no sign-up limit
  of this spec applies (the cap of decision 1 does)
- [ ] **AC-5.2** Given the data of each release the upgrade proof seeds When it is upgraded Then every user is confirmed
  and signs in as before, with hosted mode on and off
- [ ] **AC-5.3** Given a hosted instance with no user When the first account is made Then it is an admin, confirmed and
  signed in, mail or no mail
- [ ] **AC-5.4** Given an admin's "Add a user" or the operator command creating one Then the user is confirmed
- [ ] **AC-5.5** Given either hosted mode When a sign-up, an admin's add or change of address, or the operator command
  making a user gives an address not written plainly (decision 16) Then it is refused with the message for a malformed
  address, and nothing is made or changed
- [ ] **AC-5.6** Given an account that exists, however its address is written When it signs in, sets a password from a
  reset link or by the operator command, or an admin edits it without changing the address Then it works as before

### Story 6: Unconfirmed accounts go away

**As an** operator of a hosted instance
**I want** accounts nobody confirmed to be removed
**So that** they don't pile up or hold an address

**Acceptance criteria:**

- [ ] **AC-6.1** Given a waiting account made more than 7 days ago, alone in its household and holding nothing When the nightly job
  runs and confirmation can be sent Then the user, their account and household are gone and the address can sign up
  again; one made less than 7 days ago stays
- [ ] **AC-6.2** Given hosted mode off or no mail, or a waiting account that shares a household, is an admin, or has any
  one of: a copy, a wish, a place, a deck with no cards, a deck proxy, a stored import upload, a scanner sitting, a
  number-entry list, or something in its household's collection When the job runs Then it is kept (one example for each
  kind)
- [ ] **AC-6.3** Given a user who was confirmed, or gained any of AC-6.2's kinds, after the job listed them and before it
  deletes them When it writes Then they are kept
- [ ] **AC-6.4** Given the job run twice Then the second run deletes nothing and raises nothing

### Story 7: A hosted instance that can't send mail

**As an** operator
**I want** public sign-up to stay shut until mail works
**So that** nobody makes an account they can't confirm

**Acceptance criteria:**

- [ ] **AC-7.1** Given hosted mode on, users exist, sign-up open and no mail or no `WYRMS_HOARD_URL` When the sign-up page
  is asked for or submitted Then it says sign-up is closed, in today's words, and no user is made
- [ ] **AC-7.2** Given the same When an admin opens the users page Then it says sign-up is open but no one can sign up
  until the instance can send mail
- [ ] **AC-7.3** Given the same When "Check your email" is asked for Then it says this instance can't send mail right now,
  with no "Send again", and a submission of it queues nothing

## Functional Requirements

### FR-1: Confirmation

**Must:**
- Make no session for a waiting account while confirmation is on, at the one place a session is made, which reads
  whether the user is waiting again, inside its own write and past the query cache.
- Read only the name, email address, password and confirmation from a sign-up, only the address from "Send again", and
  only the token and password from a confirmation; a parameter that isn't a string counts as blank.
- Keep every state-changing request behind the forgery check.
- Check a confirmation's limit, then the token, then the password; then, in one write that reads the user again past the
  query cache and checks the token again, confirm and make the session.

**Must not:**
- Say, by message, status, redirect, limit, session or queued work, whether a submitted address has an account.
- Confirm on a `GET`, or from a confirmation link without the account's password.
- Put an address in a URL, or a token in a URL's path or query, a queue or a log.
- Change an existing user's name, password or address because someone typed their address.

### FR-2: Self-hosted instances

**Must:**
- Leave sign-up, sign-in and password reset behaving exactly as they did with hosted mode off, but for decision 16.

**Must not:**
- Show any trace of confirmation there, or add a limit of this spec's.

## Design and Contracts

### Data Model

- One new nullable column on `users`: when a waiting account was made. Empty means confirmed. No backfill, so the
  migration is one column added, safe from any earlier version, and an older image ignores it.
- The export's coverage table lists it as left out: it is a fact about signing in, not the collector's collection. The
  format version stays.

### Interface Contracts

The routes exist only with confirmation on (else 404); none names a user; none needs a sign-in. The checks run in the
order: the first-run redirect every page has, the 404, the signed-in redirect (`GET` and `POST` of the page only), then
the limits, so a signed-in "Send again" counts nothing.

| Request | Answer |
|---|---|
| `GET /email_confirmation` | 200 "Check your email"; a signed-in user 303 to the collection |
| `POST /email_confirmation` (`email_address`) | 303 to the page; 429 over the client's limit; signed in, 303 to the collection |
| `GET /email_confirmation/edit` | 200, the confirm form, whatever the fragment holds |
| `PATCH /email_confirmation` (`token`, `password`) | 303 to the collection; 422; 429 |

`POST /registration` with confirmation on: 303 to `/email_confirmation`; 422 (field errors, or closed); 429.

Jobs:

- **The message job** (queue `default`): which of the two messages, the user's id or nothing, and the time of asking; no
  address. The request does the same work for every address: one lookup and one queued job. A confirmation message goes
  only to a user still waiting. Failures are retried, recorded and logged as spec 126 decisions 8 and 9 say.
- **The sweep job** (queue `default`, nightly in production and development, one at a time, in batches, retrying a busy
  database): decision 10. It reads across accounts, which the area doc lists.

### Words

- "Check your email": "If that address can be used, we've sent a message to it. Open the link in it to finish. It works
  for 24 hours." "Nothing arrived? Enter your email to send it again." "Email", "Send again".
- The confirm page: "Confirm your email", "Enter the password you signed up with.", "Confirmation link" (as the reset
  page's "Reset link"), "Password", "Confirm email".

The pages use the `AuthPage` pattern. The emails are plain: no images, colours or web fonts.

## Non-Functional Requirements

### Performance

- A signed-in request does no added query: whether the user is waiting is a column of the user it already loads.

### Security

- One address gets at most 10 messages from sign-up and "Send again" in 24 hours, beside password reset's own 10.
- The instance makes at most 200 waiting accounts an hour. Each is deleted by the first nightly run after 7 days, while
  the sweep deletes.
- Accepted: about 20 clients can use up the instance's hourly limit and keep public sign-up refused for as long as they
  keep it up; an admin can still add users.
- Accepted: someone can use up an address's messages, or hold its waiting account, so that its owner gets no new message
  for a while. The owner can set a password with "Forgot your password?", which confirms the account. For up to a day
  after the sweep frees such an address, its message limit can still be full.
- Accepted: the owner of an address who takes over a waiting account someone else made keeps the name that person typed;
  an admin can change it.
- Accepted: an accepted sign-up for a taken address writes no rows, so it can be a few milliseconds quicker than one for
  a new address. Both hash one password and both wait for the write lock, which dominate, and no answer states its run
  time.
- Accepted, as for sign-in: clients behind one address or an untrusted proxy share the client limits, and a machine on a
  trusted network can name its own client address.
- Accepted: with hosted mode off a sign-in confirms an address nobody proved, so someone who signed up with another
  person's address and signed in before the mode was switched on again holds a confirmed account.

### Reliability

- A lost or failed message costs nothing: ask for it again. A failed delivery is shown on the admin jobs page as a reset
  message is. A message sent late in a waiting account's week may name a link that dies with the account before 24 hours
  are up (accepted).

### Hosted door

The admin sees that a user is unconfirmed, never a link or a token, and nothing of a collection. Nothing is a collector's
choice. Cost per account: one column, a few messages at sign-up, and a week's rows for an account never confirmed.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| SMTP is down or slow | Sign-up answers as always; the job retries, then fails; "Send again" later works |
| The link is opened after 24 hours | The page opens; submitting gets AC-2.4's answer; have it sent again |
| Hosted mode switched off, then on | Accounts signed in to meanwhile are confirmed; the rest are waiting again, and those older than 7 days that hold nothing go at the next sweep |
| A restore from an older backup | A user confirmed since is waiting again (every session is ended by the restore); "Send again" or a reset confirms. One older than 7 days that holds nothing goes at the next sweep and signs up again; one that holds anything is kept |
| An older image run on the new database | It knows nothing of waiting accounts: they sign in, and nothing is limited. Back on the new image, a session made meanwhile confirms its user (decision 13) |

## Supersedes

- Spec 004, in part, in hosted mode: AC-4.1 (sign-up signs in), AC-4.3's "already used" at sign-up, and AC-4.4 (a right
  password signs in) for a waiting account.
- Spec 126, in part: its Non-Goals "email verification" and "Public sign-up (#396)"; AC-2.3, which now also confirms; and
  that the reset message is the only email.

- Spec 004, in part, in every mode: the email rule of AC-4.3, AC-5.3 and the operator command (AC-3.6) is narrower
  (decision 16).

## Documents that change

`README.md` (hosted sign-up needs mail), `docs/releasing.md` (upgrade notes: confirmation, and the address rule), the export format document's coverage
table, the area docs [tenancy and accounts](../../architecture/tenancy-and-accounts.md) and
[release and deploy](../../architecture/release-and-deploy.md), the design system's `AuthPage`, `CLAUDE.md`'s pointer and
the specs index.

## Open Questions

None.

## Out of Scope (Future Considerations)

- A captcha or blocked mail domains; confirming a changed address; an admin's "confirm" button; limits on an account
  once confirmed (plans, #394).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-27 | Initial draft from issue #396, with the read-only Fable review's two rounds applied; approved at Gate A with P1 and P2 ruled |
| 1.1.0 | 2026-12-27 | From the plan review, ruled the same day: the per-address limit reads an address without its plus tag (decision 9, AC-4.4); decision 16 takes only a plainly written address |
| 1.2.0 | 2026-12-27 | Ruled by the maintainer: decision 16 holds in every mode, for every sign-up, admin add and change of address and the operator command; existing accounts keep working (AC-5.5, AC-5.6) |
| 1.2.1 | 2026-12-27 | Wording: the cap per client on the sign-up form, which is apart from this spec, holds in both modes (decisions 1 and 8, AC-5.1) |
| 1.3.0 | 2026-12-27 | From the implementation review: an address taken anew or changed is ASCII (decision 16), the maintainer's ruling of 2026-12-27; its refusal says what to type |
