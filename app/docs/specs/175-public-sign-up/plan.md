# Implementation Plan: Public Sign-up That Resists Abuse

**Goal:** On a hosted instance, public sign-up makes an account that can do nothing until its address is confirmed, with limits on sign-ups and messages.
**Spec:** docs/specs/175-public-sign-up/spec.md
**Decisions:** docs/adr/0037-password-reset-by-signed-link.md (the link's design, reused)
**Created:** 2026-12-27

## Global Constraints

- Run every command from `app/`. Ruby 4.0.10, Rails 8.1.4, SQLite. One test run at a time in the worktree.
- Test first: each test case is written, seen to fail, then made to pass. One commit per task, `<type>(175): <message>`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call. Never `--no-verify`, never rebase, never force.
- Task suite: the task's own spec files with `bin/rspec <files>`, then `bin/rubocop` on changed files. Expected: `0 failures`, no offenses. No full `bin/rspec`, `bin/ci` or `bin/ci rspec` without the coordinator's slot; `bin/ci checks` and `bin/ci fast` are free.
- "Confirmation is on" is `EmailConfirmation.on?`; "can be sent" is `EmailConfirmation.can_send?`. Nothing else asks `Hosted.on?` for this feature. No new setting, gem or third-party service.
- Specs: `:hosted` turns hosted mode on, `:password_reset` turns mail and the address on; a hosted example that must send carries both. Never write `Rails.configuration.x.hosted` or ENV in a spec.
- With hosted mode off, sign-up, sign-in and password reset behave as on `main`, but for the address rule of T4b, and this branch adds no limit there.
- The limits on branch 178 are that branch's work. Do not write, change or copy them.
- Build order: T0, T1, T2, T4b, T6, T7, then T3, T4, T5, T8, T9 and the verification. T3 starts only once the limits on that branch are merged into `main` and this branch has merged `main`.
- Words, verbatim: "Check your email"; "If that address can be used, we've sent a message to it. Open the link in it to finish. It works for 24 hours."; "Nothing arrived? Enter your email to send it again."; "Email"; "Send again"; "If that address can be used, we've sent it again."; "Confirm your email"; "Enter the password you signed up with."; "Confirmation link"; "Password"; "Confirm email"; "Your email is confirmed."; "Password is incorrect."; "That link has expired or has already been used."; "Too many attempts. Try again later." (sign-up and "Send again"); "Too many attempts. Try again in a few minutes." (confirm page); "If you just signed up, open the link we sent you first."; "Unconfirmed".
- Public repository: made-up data only (`@example.test`). No address or token in a log, a queue or a URL's path or query.
- Public code added or changed under `app/models/`, `app/helpers/`, concerns, `lib/` and `spec/support/` carries a YARD summary (`.claude/rules/code-documentation.md`).
- Commands that wait for a person, never run: `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`; `bin/rails runner` against production; `bundle add`, `bundle update`; `bin/importmap pin`/`unpin`; `sqlite3`; `RAILS_ENV=production …`; `curl`/`wget` that sends data; any `kamal deploy`/`rollback`/`setup`; edits to the Dockerfile, `config/deploy*.yml`, `.github/workflows/`, `.claude/settings*.json`; anything that skips or moves the git hooks or sets `core.hooksPath`.
- Off limits, never read or edit: `config/master.key`, `config/credentials/*.key`, `.kamal/secrets*`, `.env*`, `storage/`, `tmp/local_secret.txt`, any `*.sqlite3`, `*.pem`, `*.key` file, the root `deploy/`.

## Review Focus

1. **A session for a waiting account.** Any path that signs one in breaks the whole feature, and the confirm path must not refuse its own session from a stale object. Pinned in T1: "start_session makes no session for a waiting user while confirmation is on"; in T5: "confirms and signs in from the object whose password was checked".
2. **An answer that says an address is taken.** Status, redirect, page, field errors and queued work must match. Pinned in T4: "a taken and a new address are answered alike" and "field errors never say an address is used".
3. **What a limit counts, and in what order.** A field error counts nothing; a taken or over-address-limit sign-up counts against client and instance. Pinned in T4: "counts a sign-up for a taken or exhausted address like any other".
4. **The sweep deleting someone.** Pinned in T6: "keeps a user confirmed or given something after it was listed".
5. **Hosted mode off changing.** Pinned in T4: "signs up and in as before with hosted mode off".

## Wave 0: Contracts and Stubs

### Task T0: The column, the one reader, the token and the routes

**Implements:** FR-1, FR-2
**Files:** `db/migrate/20261227000000_add_unconfirmed_since_to_users.rb`, `db/schema.rb`, `app/models/email_confirmation.rb`, `app/models/mailbox.rb`, `app/models/user.rb`, `config/routes.rb`, `docs/export-format/README.md`, `spec/export_format_document_spec.rb` (add `users.unconfirmed_since` to its left-out list), `app/controllers/email_confirmations_controller.rb` (a stub: `acts_on_no_collection` and a header comment, so the specs that walk every route can load it), `spec/requests/drawn_for_spec.rb` (add `EmailConfirmationsController` to the list of unchecked controllers), `spec/factories/accounts.rb`, `spec/models/email_confirmation_spec.rb`, `spec/models/mailbox_spec.rb`
**Interfaces:**
- Consumes: `Hosted.on?`, `PasswordReset.available?`, `.url_options`, `.token_in(entered)`.
- Produces: column `users.unconfirmed_since` (datetime, null); `EmailConfirmation::LIFETIME` (24.hours); `EmailConfirmation.on?`, `.can_send?`, `.blocked?` → Boolean; `.link_for(token)` → String; `.token_in(entered)` → String; `.user_for(token)` → User or nil (a waiting user only); `Mailbox.one?(address)` → Boolean; `User#unconfirmed?` → Boolean; `User#confirm!` → void (idempotent); `generates_token_for :email_confirmation`; factory trait `:unconfirmed`; routes `email_confirmation_path` (GET show, POST create, PATCH update) and `edit_email_confirmation_path`.

**Test cases:**
- `is on only when hosted` — Given each hosted mode, when `on?` is asked, then it equals the mode.
- `can send only when hosted with mail and an address` — Given hosted and `:password_reset`, then `can_send?` true and `blocked?` false; hosted without it, then false and true; not hosted, then both false.
- `finds a waiting user by a live token` — Given a waiting user's token, then `user_for` returns them.
- `refuses a token that is dead` — Given the token 24 hours and a second later, after `confirm!`, after a password change, after an address change, after `destroy`, altered, empty, or a password reset token, then nil (one example each); and a confirmation token finds no user through `PasswordReset.user_for`.
- `builds the link from the instance's address` — Given `:password_reset`, then `https://hoard.example.org/email_confirmation/edit#token=<token>`.
- `reads one mailbox` — `ann@example.test` true; `a,b@c.example`, `g:a@b.example;`, `nobody`, `""` false.
- `confirm! is idempotent` — Given a waiting user, when called twice, then `unconfirmed_since` is nil and nothing raises; a confirmed user's row is not written.
- The export document spec passes with the new column listed, and `spec/requests/drawn_for_spec.rb` and `spec/requests/household_wording_spec.rb` pass with the new routes.

**Depends on:** nothing
**Wave:** 0

```ruby
# db/migrate/20261227000000_add_unconfirmed_since_to_users.rb
# Spec 175: when an account made by public sign-up, whose address isn't confirmed yet, was made. Empty means confirmed, so
# every user that exists at the upgrade is confirmed and nothing is backfilled.
class AddUnconfirmedSinceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :unconfirmed_since, :datetime
  end
end

# app/models/email_confirmation.rb
# Confirming the address of an account made by public sign-up, on a hosted instance (spec 175). The one reader of whether
# confirmation is on and whether its mail can be sent, for pages, controllers and jobs. The link is built as the password
# reset link is (spec 126): signed, expiring, stored nowhere, its token in the fragment.
#
# @see file:tenancy-and-accounts.md
module EmailConfirmation
  # How long a link works (spec 175 decision 6).
  LIFETIME = 24.hours

  # Whether a new account must confirm its address: on a hosted instance (decision 1).
  #
  # @return [Boolean]
  def self.on? = Hosted.on?

  # Whether confirmation is on and its mail can be sent (the test of spec 126 decision 1).
  #
  # @return [Boolean]
  def self.can_send? = on? && PasswordReset.available?

  # Whether confirmation is on with no way to send, so public sign-up is closed (decision 15).
  #
  # @return [Boolean]
  def self.blocked? = on? && !PasswordReset.available?

  # The link to email for a token, built from the instance's address, never from a request. The token is in the fragment.
  #
  # @param token [String]
  # @return [String]
  def self.link_for(token)
    Rails.application.routes.url_helpers.edit_email_confirmation_url(**PasswordReset.url_options, anchor: "token=#{token}")
  end

  # The token in what a person sent, a pasted link included, read as a reset link is.
  #
  # @param entered [Object]
  # @return [String] "" when there is nothing usable
  def self.token_in(entered) = PasswordReset.token_in(entered)

  # The waiting user a live confirmation token belongs to. "" runs no query.
  #
  # @param token [String]
  # @return [User, nil] nil for a dead token and for a user already confirmed
  def self.user_for(token)
    return if token.empty?

    user = User.find_by_token_for(:email_confirmation, token)
    user if user&.unconfirmed?
  end
end

# app/models/mailbox.rb
# What the mail library, which delivery uses, reads an address as (moved from the reset job, which T2 points here).
module Mailbox
  # Whether an address is exactly one mailbox with a local part and a domain, so that mail to it goes to one place.
  #
  # @param address [Object]
  # @return [Boolean]
  def self.one?(address)
    list = Mail::AddressList.new(address.to_s)
    mailbox = list.addresses.first
    list.addresses.one? && list.group_names.empty? && !mailbox.local.to_s.empty? && !mailbox.domain.to_s.empty?
  rescue StandardError
    false # the parser's errors quote what they were given
  end
end

# app/models/user.rb, beside the reset token
generates_token_for :email_confirmation, expires_in: EmailConfirmation::LIFETIME do
  Digest::SHA256.hexdigest("#{password_salt}\n#{email_address}\n#{unconfirmed_since&.utc&.iso8601(6)}").first(16)
end

# Whether this account, made by public sign-up, still has to confirm its address (spec 175).
#
# @return [Boolean]
def unconfirmed? = unconfirmed_since.present?

# One conditional statement that skips the model on purpose: a user who fails another validation must still be able to
# sign in (spec 175 decision 13). Writes nothing for a confirmed user.
def confirm!
  return unless unconfirmed?

  now = Time.current
  User.where(id:).where.not(unconfirmed_since: nil).update_all(unconfirmed_since: nil, updated_at: now)
  self.unconfirmed_since = nil
  self.updated_at = now
  clear_attribute_changes(%w[unconfirmed_since updated_at])
end

# config/routes.rb, after the password_reset line
resource :email_confirmation, only: %i[show create edit update] # spec 175: 404 unless confirmation is on
```

Run the new specs and confirm they fail before the code is in, then pass. Commit: `feat(175): add the unconfirmed mark, its token and the routes`.

## Wave 1: The session gate

### Task T1: No session while waiting, and every path that confirms

**Files:**
- Modify: `app/models/user.rb` (`start_session`), `app/controllers/concerns/authentication.rb`, `app/controllers/sessions_controller.rb`, `app/views/sessions/new.html.erb`, `app/models/password_reset/change.rb`, `app/models/user/command.rb`, `app/controllers/admin/users_controller.rb`
- Test: `spec/models/user/confirmation_spec.rb`, `spec/requests/email_confirmation_sign_in_spec.rb`, `spec/session_creation_core_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.on?`, `User#unconfirmed?`, `User#confirm!`.
- Produces: `User#start_session` → Session or nil (nil too for a waiting user while on; confirms them while off); `Authentication#adopt_session(session)` (private: sets `Current.session` and the cookie), used by `start_new_session_for` and by T5.

`start_session` reads `password_digest` and `unconfirmed_since` in one uncached `pick`, inside its transaction. `find_session_by_cookie` calls `session.user.confirm!` for a waiting user in either mode, rescuing `ActiveRecord::StatementTimeout` and `SQLite3::BusyException` with a warning naming the class only. `PasswordReset::Change#write` sets `unconfirmed_since: nil` with the digest. `User::Command` sets it nil before save. `Admin::UsersController#update` sets it nil when the params give a new password or leave the user an admin. `SessionsController#create` asks the user it has just authenticated whether it is waiting (`User#held_back?` → Boolean, `unconfirmed? && EmailConfirmation.on?`) and, if so, answers as for a wrong password without calling `start_new_session_for`, so a waiting account costs no statement a wrong password doesn't. `render_new` sets `@confirmation_help = EmailConfirmation.on?`; the view, under the form, shows the line in a `<p>` and a `c-btn c-btn--secondary` link "Send the link again" to `email_confirmation_path` in another, both direct children of `c-auth`. Every failed sign-in, whatever refuses it, renders through `render_new` or shows the same lines.

**Test cases:**
- `start_session makes no session for a waiting user while confirmation is on` — nil, no row, user still waiting.
- `start_session reads the mark past the query cache` — Given a user object loaded while waiting and confirmed by another statement, inside a cached block, then a session is made.
- `start_session confirms a waiting user with confirmation off` — session made, `unconfirmed?` false.
- `only User#start_session inserts a session` — a scan of `app/` and `lib/` for `sessions.create`, `sessions.new`, `sessions.build`, `Session.create`, `Session.new`, `Session.insert` finds only `app/models/user.rb`.
- `does the same database work for a waiting account's right password as for a wrong one` (`:hosted`) — every `sql.active_record` statement, transaction statements included, is collected for each request; the two lists and the one for an unknown address have the same statements (values aside).
- `answers a waiting account's right password as a wrong one` (`:hosted`) — Then status 422, the alert, the page's main text and the lack of a session cookie equal those of a wrong password for the same address.
- `shows the signed-up line on every failed sign-in while on` — wrong password, unknown address, waiting account and the eleventh attempt (429) each hold the line and the link to `/email_confirmation`; a plain `GET` of sign-in does not; not hosted, a failure does not.
- `confirms a session left by an older image` — Given a session row for a waiting user, when a page is asked for, then 200 and the user is confirmed, hosted or not.
- `a busy database leaves the page working` — Given `confirm!`'s statement raising `SQLite3::BusyException`, then the page still answers 200.
- `a reset confirms` and `the operator command confirms` — a waiting user is confirmed, hosted or not.
- `an admin's new password or admin flag confirms` — each confirms; a change of name or email alone does not; "Add a user" and `User::Command` for a new address make a confirmed user.
- `an existing user signs in when hosted` — a user with no mark gets a session (AC-5.2's request half).

**Implements:** FR-1, FR-2 | **Satisfies:** AC-3.1, AC-3.2, AC-3.5, AC-3.6, AC-3.7, AC-5.4
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The messages

### Task T2: The delivery job and the two emails

**Files:**
- Create: `app/jobs/email_confirmation/delivery_job.rb`, `app/mailers/email_confirmation_mailer.rb`, `app/views/email_confirmation_mailer/{link,already_registered}.{html,text}.erb`
- Modify: `app/models/password_reset/delivery_failed.rb`, `app/jobs/password_reset/delivery_job.rb`, `app/mailers/password_reset_mailer.rb` (its comment says it is the only mail the app sends), `spec/support/password_reset.rb` (`:failing_delivery` sets and restores both mailers)
- Test: `spec/jobs/email_confirmation/delivery_job_spec.rb`, `spec/mailers/email_confirmation_mailer_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.can_send?`, `LIFETIME`, `link_for`, `Mailbox.one?`, `generate_token_for(:email_confirmation)`.
- Produces: `EmailConfirmation::DeliveryJob#perform(kind, user_id, asked_at)` with `kind` `"confirmation"` or `"registered"`; `EmailConfirmation::DeliveryJob.enqueue!(kind, user_id)` → void, raising `job.enqueue_error` or `ActiveJob::EnqueueError` when not queued; `EmailConfirmationMailer.link(user, token)` and `.already_registered(user)`; `PasswordReset::DeliveryFailed.for(error, what: "Password reset")`.

The job mirrors `PasswordReset::DeliveryJob`: queue `default`, `retry_on PasswordReset::DeliveryDeferred` with the same `WAITS` and no jitter, sends nothing when it can't send, the asking is older than `LIFETIME` (warning with the user id), there is no user, or the address isn't one mailbox; `"confirmation"` only to a waiting user, `"registered"` only to a confirmed one; a failure logs the user id and error class and raises `DeliveryFailed.for(error, what: "Confirmation")` with `cause: nil`. `PasswordReset::DeliveryJob` drops its private `one_mailbox?` for `Mailbox.one?`. Mail text, both parts, holds the instance's address; the confirmation: "Open this link to confirm your email:", the link, "It works for 24 hours.", "If your password doesn't work, use "Forgot your password?" on the sign-in page.", "If you didn't sign up, you can ignore this email."; subject "Confirm your email for Wyrm's Hoard". The other: "Someone entered this address to sign up. An account already uses it.", links `<address>/session/new` and `<address>/password_reset/new`, "If this wasn't you, you can ignore this email. Your account is unchanged."; subject "You already have a Wyrm's Hoard account". Neither names anyone.

**Test cases:**
- `sends the confirmation to a waiting user` — one mail from the sender, both parts with a link `user_for` finds; the text and HTML hold neither the user's name.
- `sends the already-registered message to a confirmed user` — subject and both links in both parts, no name.
- `sends nothing and succeeds` — one example each: feature off, hosted off, nil id, deleted user, confirmation for a confirmed user, registered for a waiting one, asked 25 hours ago, a stored address that isn't one mailbox.
- `retries a passing failure and records no address` (`:failing_delivery`, on `EmailConfirmationMailer`) — three attempts, then a failed execution whose message names "Confirmation" and no address.
- `enqueue! raises when the job is not queued` — Given the adapter raising `ActiveJob::EnqueueError`, and given an aborting `before_enqueue`, then it raises (as `password_reset_requests_spec.rb` does).
- The reset delivery job's and `DeliveryFailed`'s existing specs still pass.

**Implements:** FR-1 | **Satisfies:** AC-1.5, AC-1.6, AC-1.7
**Depends on:** Wave 0
**Wave:** 2

### Task T4b: A plainly written address, everywhere [NEW v1.2.0]

**Files:**
- Modify: `app/models/mailbox.rb`, `app/models/user.rb`
- Test: `spec/models/mailbox_spec.rb`, `spec/models/user/address_spec.rb`, `spec/requests/plain_address_spec.rb`

**Interfaces:**
- Consumes: `Mailbox.one?(address)`.
- Produces: `Mailbox.plain?(address)` → Boolean: `one?`, the mailbox read is the whole string, and the string holds no `"` or backslash. A `User` validation on `email_address`, `if: :email_address_changed?`, adding "must look like name@example.com" when the address is not plain and has no error yet.

The one validation covers every sign-up, the admin's add and change of address, and the operator command making a user (decision 16); no controller or command asks for itself. `mailbox.rb` requires `mail`, since its rescue would otherwise turn a library not yet loaded into a refusal of every address.

**Test cases:**
- `reads a plainly written address` — `ann@example.test`, `ann+cards@example.test`, `ann.smith@example.test` and `ann@mail.example.test` are plain.
- `refuses other writings` — `x<ann@example.test>`, `<ann@example.test>`, `ann(1)@example.test`, `"ann"@example.test`, `ann@example.test,` and `=?utf-8?q?ann?=@example.test` are not.
- `refuses them at sign-up in both modes` — the first account and a later one: 422 with the message once, nothing made.
- `refuses them on an admin's add and change of address` — 422, nothing made or changed.
- `refuses the operator command making a user` — raises `ActiveRecord::RecordInvalid`, nothing made.
- `an existing account keeps working` — Given a user whose stored address was written past validation as `x<ann@example.test>`: it signs in, a reset token sets a password, the operator command sets its password, and an admin's rename that sends the same address is saved.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.4, AC-5.5, AC-5.6
**Depends on:** Wave 0
**Wave:** 2

## Wave 3: "Check your email" and Send again

### Task T3: The waiting page, its limits and untimed answers

**Files:**
- Create: `app/controllers/email_confirmations_controller.rb` (`show`, `create`), `app/controllers/concerns/email_confirmation_limits.rb`, `app/controllers/concerns/untimed_answers.rb`, `app/views/email_confirmations/show.html.erb`
- Test: `spec/requests/email_confirmation_resends_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.on?`, `can_send?`, `EmailConfirmation::DeliveryJob.enqueue!(kind, user_id)`, and a client key and a keyed digest that this plan doesn't write (named here `client_key` and `keyed_digest(purpose, value)`). Take them from `main` as it is when T3 starts; extract nothing from `PasswordResetLimits` here, and if `main` offers no shared method, ask the coordinator.
- Produces: `EmailConfirmationLimits` with constants `SIGN_UP_CLIENT_HOURLY = 10`, `SIGN_UP_CLIENT_DAILY = 20`, `SIGN_UP_INSTANCE_HOURLY = 200`, `RESEND_CLIENT_BURST = 10`, `RESEND_CLIENT_HOURLY = 20`, `RESEND_INSTANCE_HOURLY = 200`, `ADDRESS_BURST = 3`, `ADDRESS_DAILY = 10`, `CONFIRM_BURST = 10`, and class methods `limit_sign_ups(**options)`, `limit_resends(**options)`, `limit_confirmations(**options)` that declare `rate_limit`s in the order client, instance, address, passing `options` (`only:`, `if:`) through; `UntimedAnswers.untimed(**options)`, which prepends the `x-runtime: 0` header for those requests and answers a refused forgery token itself for them.

The including controller defines `submitted_address`, `refuse_sign_up`, `refuse_resend`, `refuse_confirmation` and `answer_as_sent`. The address limits use `scope: "email_confirmation_address"` with `name: "burst"` and `"daily"`, so sign-up and "Send again" count together, keyed by `keyed_digest("email confirmation address limit", address)`, where the address is `User.normalize_value_for(:email_address, submitted_address)` with its local part cut at the first "+" (`ann+cards@example.test` counts as `ann@example.test`; a "+" that starts the local part is kept); over either, `answer_as_sent`. Every store is `config.x.sign_in_rate_limit_store || Rails.cache`. The controller: `untimed`; `allow_unauthenticated_access`; `acts_on_no_collection`; `before_action` 404 unless `on?`; then the signed-in redirect (`show`, `create`); `no_store`; on `create`, a redirect to the page unless `can_send?` (before any limit); then `limit_resends only: :create`. `create` looks up once by the submitted address (a non-string is blank) and enqueues `"registered"` for a confirmed user, else `"confirmation"`, with the user's id or nil. The view follows `AuthPage` (brand appbar, `c-main c-auth`, turbo `no-cache`): heading, the two paragraphs, an "Email" field (`autocomplete="username"`), "Send again"; when `can_send?` is false, "This instance can't send mail right now. Try again later." and no form.

**Test cases:**
- `is a 404 when not hosted` — `show` and `create`, header `x-runtime` `0`, nothing queued.
- `shows the page` — the words and the form; signed in, 303 to the collection and nothing queued.
- `queues one job whichever the address is` — waiting, confirmed, unknown, and an array parameter: 303 to the page, the notice, one job with `"confirmation"`/`"registered"`/`"confirmation"` and the id or nil.
- `says it can't send and queues nothing` — hosted without `:password_reset`: page text, no form; `POST` 303, nothing queued.
- `limits a client` — the 10th within 3 minutes is accepted, the 11th is 429 with the words; with `travel`, the 20th within the hour accepted, the 21st 429.
- `limits the instance` — 200 from 20 addresses accepted, the 201st from a new client 429.
- `limits an address quietly` — 3 asks in any letter case, the 4th gets the usual answer and queues nothing; the 10th in 24 hours queued, the 11th not; another address is queued.
- `counts IPv6 addresses of one /64 as one client`.
- `counts an address with and without a plus tag as one` — 3 asks mixing `ann@example.test`, `ann+a@example.test` and `ANN+b@example.test`, then the 4th queues nothing; `+ann@example.test` is another address.
- `states no run time` — the 303, the 429 and a refused forgery token carry `x-runtime` `0`; a refused token queues nothing.

**Implements:** FR-1 | **Satisfies:** AC-3.3, AC-3.4, AC-4.4, AC-4.5, AC-4.6, AC-4.7, AC-7.3
**Depends on:** Waves 0, 2
**Wave:** 3

## Wave 4: Sign-up

### Task T4: Sign-up that doesn't sign in

**Files:**
- Modify: `app/models/registration.rb`, `app/controllers/registrations_controller.rb`, `spec/requests/admin/users_plans_spec.rb` (tag "takes a plan key from no other write" and "gives every new household Free" `:password_reset`: hosted sign-up without mail is now closed)
- Test: `spec/requests/registration_confirmation_spec.rb`, `spec/models/registration_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.on?`, `blocked?`, `limit_sign_ups(**options)`, `untimed`, `EmailConfirmation::DeliveryJob.enqueue!`.
- Produces: `Registration.open?` → false too when users exist and `blocked?`; `Registration#acceptable?` → Boolean (field errors on `user`, never `:taken`; T4b's address rule is among them; memoised; writes nothing); `Registration#save_unconfirmed` → `[kind, user_id]` or `:closed`.

`save` (the old path) refuses as closed when users exist and `EmailConfirmation.on?`, so only the first run can make a confirmed user by it. `save_unconfirmed` runs in one `User.transaction` inside `User.uncached`: a user with the address → `["confirmation", id]` if waiting else `["registered", id]`, nothing written; else `:closed` unless `InstanceSetting.current.sign_up_open?`; else save with `unconfirmed_since: Time.current`, `admin: false` → `["confirmation", id]`. The controller takes the new path when `EmailConfirmation.on? && User.exists?`: a `before_action` (create only, after the signed-in redirect) builds the registration only when `Registration.open?`, and `limit_sign_ups only: :create, if:` the registration is acceptable. `create`: not open → the closed page, 422; not acceptable → 422 with the messages; `:closed` → closed, 422; else `enqueue!` after the transaction and 303 to `email_confirmation_path`. `refuse_sign_up` renders `new` 429 with the alert and the typed name and address. `answer_as_sent` is the same 303. `untimed only: :create, if: -> { EmailConfirmation.on? }`. The limits on that branch stay first and are not duplicated.

**Test cases:**
- `makes a waiting account and signs nobody in` — 303 to `/email_confirmation`, waiting user, own household, no session or cookie, one job `["confirmation", id]`.
- `a taken and a new address are answered alike` — confirmed user's address (upper case, spaces) and waiting account's address: same status, location and page as new; no row changed or made; `"registered"` / `"confirmation"` queued; the waiting account keeps name and password.
- `answers a refused writing as a malformed address` — T4b's refused writings at confirmation-on sign-up: 422, nothing made, queued or counted.
- `field errors never say an address is used` — blank name, two mailboxes, short password, mismatch: 422 with messages for a taken and a new address alike, no "already used", nothing made, queued or counted (11 such then a valid one is accepted).
- `is closed without mail` — hosted, sign-up open, no `:password_reset`: `GET` and `POST` show the closed words, no user made.
- `is closed when sign-up is closed, also for a taken address`.
- `the first account is confirmed and signed in when hosted`, mail or not.
- `two submissions for one new address make one account` — a second `save_unconfirmed` for the same address returns the first's id and makes nothing.
- `limits a client and the instance` — the 10th in an hour accepted, the 11th 429 with the form's name and address kept and nothing made or queued; the 20th in 24 hours accepted, the 21st 429; 200 across clients, the 201st 429.
- `counts a sign-up for a taken or exhausted address like any other` — 10 such, then a new address from the same client is 429; over the address limit the answer is the 303, nothing made or queued.
- `states no run time when on` — the 303, 422, 429 and forgery refusal; off, the header is Rails' own.
- `signs up and in as before with hosted mode off` — signed in, on the collection, nothing queued, "Email is already used" for a taken address.
- `counts nothing with hosted mode off` — a spy on the limit store's `increment` sees no `sign_up` or `email_confirmation_address` key during a sign-up.
- `counts IPv6 sign-ups of one /64 as one client` — 10 from different addresses of a /64, then the 11th is 429.
- `counts sign-ups apart from "Send again"` — Given a client refused by "Send again", then its sign-up is accepted.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-4.1, AC-4.2, AC-4.3, AC-5.1, AC-5.3, AC-7.1
**Depends on:** Waves 0, 2, 3
**Wave:** 4

## Wave 5: Confirming

### Task T5: The confirm page

**Files:**
- Create: `app/models/email_confirmation/attempt.rb`, `app/views/email_confirmations/edit.html.erb`
- Modify: `app/controllers/email_confirmations_controller.rb`
- Test: `spec/models/email_confirmation/attempt_spec.rb`, `spec/requests/email_confirmations_spec.rb`, `spec/system/email_confirmation_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.user_for`, `token_in`, `User#confirm!`, `User#start_session`, `Authentication#adopt_session`, `limit_confirmations`.
- Produces: `EmailConfirmation::Attempt.new(token:, password:)`; `#save` → `:confirmed`, `:dead_link` or `:wrong_password`; `#session` → Session after `:confirmed`; `#token` → String.

`save`: `user_for(token_in(token))` else `:dead_link`; `authenticate(password)` (a non-string is "") else `:wrong_password`; then in one `User.transaction`, `User.uncached { user_for }` again else `:dead_link`, `confirm!` on it, and `start_session` on the object whose password was checked. `edit` renders the form with an empty link field and runs no lookup. `update`: `limit_confirmations only: :update`, keyed by client and `keyed_digest("email confirmation attempt limit", token_in(params[:token]))`; on `:confirmed` end any session of this browser (`resume_session`, `terminate_session`), `adopt_session`, drop `return_to_after_authenticating`, 303 to the collection with "Your email is confirmed."; `:wrong_password` 422 keeping the token in the form, with "Forgot your password?" when `PasswordReset.available?`; `:dead_link` 422 with links "Sign in" and "Send it again". The view copies `password_resets/edit`'s head (`no-cache`, `turbo-refresh-method` replace) and its `reset-link` wrapper unchanged, labelled "Confirmation link" with the hint "Paste the whole link from the email.", then "Password" (`autocomplete="current-password"`), "Confirm email".

**Test cases:**
- `confirms and signs in from the object whose password was checked` — `:confirmed`, one session, user confirmed.
- `writes nothing for a wrong password or a dead link`, and `checks no password for a dead link`.
- `is dead when the link dies between the check and the write` — Given the user confirmed by another statement after the first lookup, then `:dead_link`, no session.
- `the page asks for the password and changes nothing` — `GET` 200, fields and words, the user still waiting; the same with a signed-in visitor.
- `confirms` (`PATCH`) — 303, notice, session cookie, `collection` reachable; a browser signed in as someone else loses that session.
- `refuses a wrong password` — 422, the words, the token in the field, the reset link, no cookie.
- `refuses every dead token` — expired, altered, empty, used, reset token, deleted user, password changed, address changed: 422, the words, both links, nothing changed.
- `takes a whole pasted link` — spaces, angle brackets, percent-encoding.
- `limits attempts by client and token` — the 10th in 3 minutes answered, the 11th 429 with nothing changed, another client not refused; 404 when not hosted; `x-runtime` `0` on the 303, 422, 429 and 404.
- system: `the link's fragment goes into the form and leaves the address bar` — sign up in the browser, run the job, visit the emailed path: no "Confirmation link" field, no fragment, still waiting; type the password, "Confirm email", see the collection and "Your email is confirmed.".

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-2.6, AC-4.5, AC-4.7
**Depends on:** Waves 0, 1, 3
**Wave:** 5

## Wave 6: Sweep

### Task T6: Delete accounts nobody confirmed

**Files:**
- Create: `app/models/email_confirmation/sweep.rb`, `app/jobs/email_confirmation/sweep_job.rb`
- Modify: `config/recurring.yml`, `spec/config/recurring_spec.rb`
- Test: `spec/models/email_confirmation/sweep_spec.rb`, `spec/jobs/email_confirmation/sweep_job_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.can_send?`, `User#only_member_of_household?`, `User#household_collection`, `Account#holds_something?`.
- Produces: `EmailConfirmation::Sweep::AGE` (7.days); `EmailConfirmation::Sweep.call(now: Time.current)` → Integer deleted.

Returns 0 unless `can_send?`. Walks the users with `unconfirmed_since <= now - AGE` once, in id order in batches of 100 (`find_each`; not a re-query until empty, which would never end on an account it keeps); each delete is its own `User.transaction`, reading inside `User.uncached`: the user still so, not an admin, alone in their household, and holding nothing in their own account or their household collection (`holds_something?` for lots, places and decks, and wishes; plus `import_uploads`, `scanner_sittings`, `number_entries`); then `destroy`. A `false` from `destroy`, `ActiveRecord::RecordNotDestroyed` or `ActiveRecord::InvalidForeignKey` is logged with the user id and error class and skipped. A comment says it reads across accounts. The job: queue `default`, `limits_concurrency to: 1, key: "email_confirmation_sweep", duration: 15.minutes`, `retry_on SQLite3::BusyException, ActiveRecord::StatementTimeout` as `Session::SweepJob`. `recurring.yml`: `sweep_unconfirmed_accounts`, `at 4:40am every day`, in `development` and `production`.

**Test cases:**
- `deletes a waiting account older than 7 days` — user, account, household gone, the address signs up again; one 7 days less a minute old stays; a confirmed user of any age stays.
- `deletes nothing when it can't send` — hosted off, and hosted without mail.
- `keeps an account that holds something` — one example each: a copy, a wish, a place, a deck with no cards, a deck proxy, a stored import upload, a scanner sitting, a number-entry list, something in the household collection; plus a shared household and an admin.
- `keeps a user confirmed or given something after it was listed` — the change made between the list and the delete (stub the listing to return the id), one for confirmed and one for gained a wish.
- `skips a refused delete and goes on` — the first raises `ActiveRecord::InvalidForeignKey`, the second is deleted.
- `does nothing the second time`.
- `is scheduled nightly in development and production` and the job calls the sweep.

**Implements:** FR-1 | **Satisfies:** AC-6.1, AC-6.2, AC-6.3, AC-6.4
**Depends on:** Wave 0
**Wave:** 6

## Wave 7: What an admin sees

### Task T7: The users page

**Files:**
- Modify: `app/views/admin/users/index.html.erb`
- Test: `spec/requests/admin/users_confirmation_spec.rb`

**Interfaces:**
- Consumes: `EmailConfirmation.on?`, `blocked?`, `User#unconfirmed?`.
- Produces: nothing.

A waiting user's row shows "Unconfirmed" when `on?`: in the `c-table__sub` line (" · Unconfirmed") and beside the address in the Email column (`<span class="is-muted">· Unconfirmed</span>`), as "only member" is shown. When sign-up is open and `blocked?`, the sign-up sentence reads "Sign-up is open, but no one can sign up until this instance can send mail." The button stays. The page takes no query per user.

**Test cases:**
- `labels a waiting user when hosted` — the label in that row only, never a token or link.
- `shows no label when not hosted`.
- `says sign-up waits for mail` — hosted, open, no mail; not when mail is set, when sign-up is closed, or not hosted.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-3.5, AC-7.2
**Depends on:** Wave 0
**Wave:** 7

## Wave 8: Logs and upgrade

### Task T8: Nothing in the logs, and the upgrade proof's row

**Files:**
- Create: `spec/requests/email_confirmation_logging_spec.rb`
- Modify: `script/upgrade/seeds/next.rb`

**Interfaces:**
- Consumes: the routes of T3–T5, `captured_log` (`BackupHelpers`), `:failing_delivery`.
- Produces: nothing.

As `spec/requests/password_reset_logging_spec.rb`: at debug, sign up, run the job, take the link, confirm refused and accepted, "Send again", and a delivery raising an SMTP error that quotes the recipient. The seed gains one waiting user (`User.create!(name: "Linus", email_address: "linus@upgrade.example", password:, unconfirmed_since: now)`) with no session, not listed among the users the harness signs in, with a comment saying the next release's proof carries `users.unconfirmed_since` across.

**Test cases:**
- `no log line holds the token, the link or the address` — the log holds the request and job lines it must, and none of the address (any case or encoding), `#token=`, the token's parts or the password.
- `a failed delivery stores no address` — the job's serialized arguments and recorded error hold none.
- `spec/script/upgrade` specs pass with the seed changed.

**Implements:** FR-1 | **Satisfies:** AC-4.8, AC-5.2
**Depends on:** Waves 3, 4, 5
**Wave:** 8

## Wave 9: Documents

### Task T9: Say what the app now does

**Files:**
- Modify: `README.md`, `docs/design-system/components/AdminUsers.md` (it quotes the sign-up sentence; add "Unconfirmed"), `docs/releasing.md`, `docs/architecture/tenancy-and-accounts.md`, `docs/architecture/release-and-deploy.md`, `docs/design-system/components/AuthPage.md`, `CLAUDE.md`, `docs/specs/README.md`

**Interfaces:**
- Consumes: the finished behaviour.
- Produces: nothing.

`README.md`: a hosted instance needs SMTP and `WYRMS_HOARD_URL` for public sign-up. `releasing.md`: the upgrade notes (one column; existing accounts are confirmed; a hosted instance without mail closes public sign-up; sign-up, adding or changing a user and the operator command take a plainly written address, such as name@example.com, and existing accounts keep working). Area docs: the rules with their AC sources, the sweep under cross-account reads, the constants. `AuthPage.md`: the two new pages and the sign-in lines. `CLAUDE.md`: one sentence pointing to the area doc. The specs index row: plan "present", areas, supersessions both directions.

**Test cases:**
- `documents read true` — each statement checked against the code; `ruby script/old_name/check.rb` passes.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-7.2
**Depends on:** Waves 1–8
**Wave:** 9

## Wave 10: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 10

- Merge `origin/main` and run `bundle install`; with the limits on that branch merged, word spec decision 1, AC-5.1 and FR-2 as "no limit beyond what `main` has", and check that every failed sign-in on the merged `main` shows T1's lines.
- Run `bin/ci checks` (expected: every step passes), then, with the coordinator's slot, the full `bin/ci` (expected: 0 failures).
- Screenshots at phone and wide widths, light and dark, of "Check your email", "Confirm your email", the failed sign-in and the users page, from made-up data, into `docs/specs/175-public-sign-up/screenshots/`.
- Check every acceptance criterion against a named test or a reading, record it in `verification.md`, then the implementation review.
- Commit: `docs(175): record the verification`.
