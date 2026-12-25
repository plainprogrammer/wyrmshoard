# Implementation Plan: Reset a Password by Email

**Goal:** A person who forgot their password sets a new one through a link the app emails, on an instance that can send mail.
**Spec:** docs/specs/126-reset-password-by-email/spec.md
**Decisions:** docs/adr/0037-password-reset-by-signed-link.md
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/`. Test first: see each new example fail for the stated reason before the code.
- Targeted runs only: `bin/rspec <files>` (expect `0 failures`) and `bin/ci checks`. Never `bin/ci`, `bin/ci rspec`,
  `bin/ci fast` or all of `spec/system/` from a task, and never two test runs at once.
- One commit per task, `<type>(126): <message>`, message written to a file and `git commit -F <file>` as its own shell
  call, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per call. No push.
- Never run `bin/rails console|c|dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with
  `RAILS_ENV=production` or `-e production`, `bundle update|add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl`
  with a body or a method, `kamal deploy|rollback|setup`; never edit `Dockerfile`, `config/deploy*.yml`,
  `.github/workflows/**` or `.claude/settings*.json`.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`,
  `tmp/local_secret.txt`, any `*.sqlite3*` file or anything under the repository's `deploy/`.
- Public classes, modules and methods under `app/models/`, `app/controllers/concerns/`, `lib/` and `spec/support/`
  carry summary text, not tags alone
  (`.claude/rules/code-documentation.md`). No migration, no new gem, no npm.
- UI: the `AuthPage` pattern, existing `c-*` classes only; sentence case, "you", never "we"; no exclamation marks.
- Rulings (all as recommended, ruled by the maintainer, 2026-12-25), each in one place: **P1** the name is `MailSettings::NAMES[:url]`; **P2** `PasswordReset::LIFETIME`;
  **P3** `PasswordReset.link_for` and `reset_link_controller.js`; **P4** `PasswordResetLimits`' two new constants.
  Words that state the name or "30 minutes" are derived from those where code can; documents are written last (T8).
- No non-comment line under `app/`, `config/`, `db/` or `lib/` holds the word `credentials` (spec 103's guard).

## Review Focus

1. **A failed delivery leaks the address or link into a log or a job record.** Action Mailer and Active Job both log
   messages. Pinned in T7: test case "no log line holds the address when the delivery method raises quoting it".
2. **The request tells known from unknown.** Pinned in T4: test case "a known and an unknown address run the same
   queries and queue one job each".
3. **A link used twice, or beside another password change.** Pinned in T5: test case "a password change that lands
   while the new one is hashed wins".
4. **The three kinds of limit switch reset off or answer differently by account.** Pinned in T4: test cases "over the
   address limit answers as usual and queues nothing, known and unknown alike" and "a request the client limit refuses
   does not count against the address".
5. **A link built from anything but the setting.** Pinned in T4: test case "the emailed link ignores the request's
   Host header".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1, FR-2
**Files:** `app/models/password_reset.rb`, `config/routes.rb`, `config/application.rb`, `spec/support/password_reset.rb`, `spec/models/password_reset_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: `PasswordReset::LIFETIME`; `PasswordReset.available? → Boolean`, `.url_options → Hash | nil`,
  `.url_missing? → Boolean`, `.link_for(token) → String`, `.token_in(entered) → String` (`""` for nothing usable),
  `.user_for(token) → User | nil`; routes `password_reset_path`, `new_password_reset_path`,
  `edit_password_reset_path/url`; `Rails.configuration.x.mail_delivery` (Boolean) and `.x.instance_url`
  (`{ protocol:, host:, port: }`, port optional, or nil); the `:password_reset` tag and
  `PasswordResetHelpers::URL_OPTIONS`.

**Test cases:**
- `is available only with mail delivery and an address` — Given each combination of the two settings, when asked, then
  `available?` is true only for both, and `url_missing?` only for delivery without an address.
- `turns a pasted link into its token` — Given the token alone, a whole link, `<link>`, surrounding spaces, a second
  word after it, percent-encoding and a `+`, when `token_in` reads it, then the token comes back (the `+` kept).
- `reads nothing from what is no text` — Given nil, an array, a hash, `"%zz"` or bytes that are not UTF-8, then `""`.
- `builds the link from the setting` — Given URL options with and without a port, then
  `https://hoard.example.org:8443/password_reset/edit#token=abc` and the same without the port.

**Depends on:** nothing
**Wave:** 0

```ruby
# app/models/password_reset.rb
# Password reset by email (spec 126): whether this instance offers it, how long a link works, and the link's shape.
# The token itself is User's (`generates_token_for :password_reset`).
#
# @see file:tenancy-and-accounts.md
module PasswordReset
  # How long a link works (spec 126 decision 3; ruling P2).
  LIFETIME = 30.minutes

  # Whether this instance offers password reset by email.
  #
  # @return [Boolean] true when SMTP is configured and the instance knows its address (decision 1)
  def self.available? = Rails.configuration.x.mail_delivery == true && !url_options.nil?

  # The instance's address, as URL helpers take it.
  #
  # @return [Hash, nil] the protocol, host and port of `WYRMS_HOARD_URL`, or nil when it is unset
  def self.url_options = Rails.configuration.x.instance_url

  # Whether the operator set up mail and left the address out, which the boot warns about.
  #
  # @return [Boolean] true when mail is configured and only the address is missing
  def self.url_missing? = Rails.configuration.x.mail_delivery == true && url_options.nil?

  # The link to email for a token: the token is in the fragment, which no browser sends to a server (decision 4).
  #
  # @param token [String]
  # @return [String] a full address, built from the instance's setting and never from a request
  def self.link_for(token) = raise(NotImplementedError)

  # Reads the token out of what a person sent, a pasted link and its wrappings included.
  #
  # @param entered [Object] what the "Reset link" field sent: the token or a whole link
  # @return [String] the token, tidied, or "" when there is nothing usable
  def self.token_in(entered) = raise(NotImplementedError)

  # Finds whose live token this is; "" runs no query.
  #
  # @param token [String]
  # @return [User, nil]
  def self.user_for(token) = raise(NotImplementedError)
end

# config/routes.rb, after `resource :registration`
resource :password_reset, only: %i[new create edit update] # spec 126: ask for a link, set a new password

# config/application.rb, beside the other config.x defaults
# Password reset (spec 126): off until the environment files read the mail variables.
config.x.mail_delivery = false
config.x.instance_url = nil

# spec/support/password_reset.rb
# Password reset in specs (spec 126): the test environment reads no mail variable (spec 112 decision 6), so
# `:password_reset` turns the feature on for one example and restores both settings after it.
module PasswordResetHelpers
  # The instance's address while the tag is on.
  URL_OPTIONS = { protocol: "https", host: "hoard.example.org" }.freeze
end

RSpec.configure do |config|
  # Request, job and system examples don't empty the test deliveries themselves, and an example that sends one would
  # fail a later one that expects none.
  config.before { ActionMailer::Base.deliveries.clear }
  config.after { ActionMailer::Base.deliveries.clear }

  config.around(:each, :password_reset) do |example|
    settings = Rails.configuration.x
    previous = [ settings.mail_delivery, settings.instance_url ]
    settings.mail_delivery = true
    settings.instance_url = PasswordResetHelpers::URL_OPTIONS
    example.run
  ensure
    settings.mail_delivery, settings.instance_url = previous
  end
end

# spec/models/password_reset_spec.rb
require "rails_helper"

RSpec.describe PasswordReset, type: :model do
  describe ".available?" do
    it "is available only with mail delivery and an address", :aggregate_failures do
      address = PasswordResetHelpers::URL_OPTIONS
      [ [ false, nil, false, false ], [ true, nil, false, true ], [ false, address, false, false ],
        [ true, address, true, false ] ].each do |delivery, url, available, missing|
        allow(Rails.configuration.x).to receive_messages(mail_delivery: delivery, instance_url: url)

        expect([ described_class.available?, described_class.url_missing? ]).to eq([ available, missing ])
      end
    end
  end

  describe ".token_in" do
    let(:token) { "eyJf+x/y==--0a1b" }

    it "turns a pasted link into its token", :aggregate_failures do
      link = "https://hoard.example.org/password_reset/edit#token=#{token}"
      [ token, link, "<#{link}>", "  #{link}\n", "#{link} sent from my phone",
        link.sub(token, "eyJf+x%2Fy%3D%3D--0a1b") ].each do |entered|
        expect(described_class.token_in(entered)).to eq(token), entered.inspect
      end
    end

    it "reads nothing from what is no text", :aggregate_failures do
      [ nil, [ "a" ], { "a" => "b" }, "", "%zz", "%ff%fe" ].each do |entered|
        expect(described_class.token_in(entered)).to eq(""), entered.inspect
      end
    end
  end

  describe ".link_for" do
    it "builds the link from the setting", :aggregate_failures do
      { PasswordResetHelpers::URL_OPTIONS.merge(port: 8443) => "https://hoard.example.org:8443",
        PasswordResetHelpers::URL_OPTIONS => "https://hoard.example.org" }.each do |options, origin|
        allow(Rails.configuration.x).to receive(:instance_url).and_return(options)

        expect(described_class.link_for("abc")).to eq("#{origin}/password_reset/edit#token=abc")
      end
    end
  end
end
```

Run `bin/rspec spec/models/password_reset_spec.rb`: the first example passes, the other three fail with
`NotImplementedError`. Commit: `test(126): add the reset contract`.

## Wave 1: Settings and token

### Task T1: `WYRMS_HOARD_URL` and the environment wiring

**Files:**
- Modify: `lib/wyrms_hoard/mail_settings.rb`, `config/environments/production.rb`,
  `config/environments/development.rb`, `compose.yaml`, `spec/lib/wyrms_hoard/mail_settings_spec.rb`,
  `spec/config/mailer_boot_spec.rb`, `spec/image_publishing_spec.rb`
- Create: `config/initializers/password_reset.rb`

**Interfaces:**
- Consumes: `PasswordReset.url_missing?`, `x.mail_delivery`, `x.instance_url`.
- Produces: `MailSettings::NAMES[:url] == "WYRMS_HOARD_URL"`; `MailSettings#delivers? → Boolean`;
  `#url_options → Hash | nil` (`{ protocol: "https", host: "hoard.example.org" }`, plus `port:` only when it is not the
  scheme's default); `#apply(config)` also sets `config.default_url_options` when there is an address. `from_env` reads
  `WYRMS_HOARD_HTTPS` only to refuse `http` when it is exactly `"true"` (production's own test). The environment files
  keep the parsed settings and set `config.x.mail_delivery` and `config.x.instance_url` from them. The initializer
  requires `lib/wyrms_hoard/mail_settings` and, `after_initialize`, logs at `warn` once when `url_missing?`:
  "Password reset by email is off: set <NAMES[:url]> to the address people use to reach this instance."

**Notes:** Accepted shape, one regular expression plus three checks: `\A(https?)://(\[hex:.\]|[a-z0-9_.-]+)(:digits)?/?\z`
case-insensitive, after stripping; the text must be ASCII only (`/i` matches `ſ` and `K`); a bracketed host must be an
IPv6 address (`IPAddr`); the port is 1 to 65535. Scheme and host are lowercased. The refusals describe the shape in
words, with no example address (a refused value such as `https://` must not appear in the message), and say "user
name or password". The HTTPS refusal says `WYRMS_HOARD_HTTPS` "is on", never its value. The orphan check for SMTP
settings excludes `:url`. Two existing examples in `mail_settings_spec.rb` change with it: the one that pins the
instance variables as `@from` and `@smtp`, and the loop over every name but the address and the sender. Update the
comments that say "nine".

**Test cases:**
- `reads these ten names` — the NAMES list, with `WYRMS_HOARD_URL`.
- `reads an address` — Given `https://hoard.example.org`, `HTTPS://Hoard.Example.org:443/`,
  ` http://192.168.1.10:3000 `, `http://[::1]:3000`, `http://host:0587` and blank, then the options of AC-3.4's kind,
  default ports left out, nil for blank.
- `refuses what is no address, without repeating it` — Given no scheme, `ftp://`, user info, `/path`, `?q`, `#f`,
  `https://`, `https://host:`, an inner space, `https://héllo.example`, `https://[abc]`, ports 0 and 65536, then
  `ArgumentError` naming the variable, holding no value, with no cause.
- `refuses http when the instance is served over HTTPS` — Given `http://…` and `WYRMS_HOARD_HTTPS=true`, then the
  error names both; with `WYRMS_HOARD_HTTPS=false` it is accepted.
- `accepts an address without SMTP` and `sets the default URL options` (and leaves them alone with no address).
- Boot, production: `reads the address into the app and the mailer` (probe adds `default_url_options`,
  `x.mail_delivery`, `x.instance_url`); `says password reset needs the address` (SMTP and no address: one line naming
  `WYRMS_HOARD_URL`; neither and both: none) (AC-3.2); `doesn't boot with a bad address, and prints no value`
  (AC-3.3). Every child also removes `WYRMS_HOARD_HTTPS` unless the example sets it.
- `passes the instance's address to the container and names it in the header` (AC-3.5); add it to the environment key
  list.

**Implements:** FR-1 | **Satisfies:** AC-3.2, AC-3.3, AC-3.4, AC-3.5
**Depends on:** Wave 0
**Wave:** 1

### Task T2: The token

**Files:**
- Modify: `app/models/password_reset.rb`, `app/models/user.rb`
- Create: `spec/models/user/password_reset_token_spec.rb`

**Interfaces:**
- Consumes: the stubs of T0.
- Produces: `user.generate_token_for(:password_reset) → String`; `link_for`, `token_in`, `user_for` implemented.

**Notes:** `has_secure_password reset_token: false`, then
`generates_token_for :password_reset, expires_in: PasswordReset::LIFETIME` whose block returns the first 16 hex
characters of `Digest::SHA256.hexdigest("#{password_salt}\n#{email_address}")`. `token_in`: strip, delete `<` and `>`,
take what follows `#token=` when there, cut at the first whitespace, `URI.decode_uri_component` (`ArgumentError` → ""),
"" unless the result is valid UTF-8. `user_for("")` is nil with no query. `link_for` uses
`Rails.application.routes.url_helpers.edit_password_reset_url(**url_options, anchor: "token=#{token}")`.

**Test cases:**
- `finds the user for 30 minutes` — Given a fresh token, then found at 29 minutes and nil at 31 (AC-2.5).
- `dies with the password, the address and the user` — Given a token, when the password changes, the email changes or
  the user is deleted, then `user_for` is nil; a name change leaves it live.
- `refuses an altered or empty token`.
- `no longer answers Rails' default token` — `User` has no `password_reset_token` instance method and no
  `find_by_password_reset_token`.
- `holds no address in what can be read` — Given the token's first part Base64-decoded, then it holds the user's id and
  neither the address, its local part nor its domain (AC-2.9).
- T0's contract spec passes.

**Implements:** FR-2 | **Satisfies:** AC-2.5, AC-2.9
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: Delivery

### Task T3: The mail, the job and the quiet mailer

**Files:**
- Create: `app/jobs/password_reset/delivery_job.rb`, `app/models/password_reset/delivery_failed.rb`,
  `app/models/password_reset/delivery_deferred.rb`, `app/mailers/password_reset_mailer.rb`,
  `app/views/password_reset_mailer/link.text.erb`, `app/views/password_reset_mailer/link.html.erb`,
  `spec/jobs/password_reset/delivery_job_spec.rb`, `spec/mailers/password_reset_mailer_spec.rb`,
  `spec/models/password_reset/delivery_failed_spec.rb`
- Modify: `config/application.rb` (`config.action_mailer.logger = nil`, with why), `spec/support/password_reset.rb`
  (a delivery method that raises; its examples put `PasswordResetMailer.delivery_method`, the error and the count back
  in an `ensure`)

**Interfaces:**
- Consumes: T2's token and link.
- Produces: `PasswordResetMailer.link(user, token)`; `PasswordReset::DeliveryJob.perform_later(user_id, asked_at)`
  (`user_id` Integer or nil, `asked_at` Time); `PasswordReset::DeliveryFailed.for(error) → DeliveryFailed`
  (a `DeliveryDeferred` for a passing reason); `PasswordResetHelpers::FailingDelivery` with a class-level `error` and
  `attempts`, registered as the `:failing` delivery method and set on `PasswordResetMailer` for the examples that ask.

**Notes:** Passing: `Net::OpenTimeout`, `Net::ReadTimeout`, `Errno::ECONNREFUSED`, `ECONNRESET`, `EHOSTUNREACH`,
`ENETUNREACH`, `SocketError`, `EOFError`, `Net::SMTPServerBusy` (`require "net/smtp"`). Message:
`Password reset mail could not be delivered (<class>)`, plus ` <status>` inside the brackets when
`error.respond_to?(:response)` and the response has one (only `Net::SMTPError` has it; a test builds its error from
`Net::SMTP::Response.parse`). The job: `queue_as :default`;
`retry_on DeliveryDeferred, attempts: 3, wait: ->(executions) { WAITS.fetch(executions - 1) }, jitter: 0` with
`WAITS = [ 15.seconds, 60.seconds ]`. `perform` returns unless `PasswordReset.available?`, `asked_at` is within
`LIFETIME` (a job with a user skipped for age logs a `warn` line with the id, so a backed-up queue shows), the user
exists and their address parses (`Mail::AddressList`, errors rescued) as one mailbox with a local part and a domain
and no group name, as `MailSettings` checks the sender. The job is not idempotent, on purpose: nothing is stored about
a link, so a second run sends a second one; its comment says so. It makes the token, `deliver_now`s, rescues every `StandardError` from building and delivering and
raises `DeliveryFailed.for(error)` with `cause: nil`, then logs `password reset mail sent to user <id>` (and, on
failure, a line with the id and the class). The mail's words are spec AC-1.4's and the design system's: what was
asked, the instance's address, the link, "This link works once and for 30 minutes." (from `LIFETIME`), and that a
person who didn't ask can do nothing and their password is unchanged. No images, colours, fonts or inline styles.

**Test cases:**
- Mailer: `addresses the user from the configured sender with the link in both parts` — subject
  "Reset your Wyrm's Hoard password", `multipart/alternative`, the link starting with the setting's address, the three
  sentences (AC-1.4).
- Job: `sends one mail whose link finds the user`; `sends nothing and succeeds` for: feature off, nil id, a deleted
  user, an asking 31 minutes old (with its warn line), a stored `a,b@c.example`, a stored `g:a@b.example;` and a stored
  address with no mailbox (written with `update_column`) (AC-1.5).
- Job: `a second run sends a second link, and both work`.
- Job: `tries a passing failure three times, 15 then 60 seconds apart` (`Errno::ECONNREFUSED`); `fails a permanent one
  at once` (`Net::SMTPFatalError` whose reply quotes the address); `records the class and status and no address` — the
  raised error's message, nil cause (AC-4.7).
- `DeliveryFailed.for` — each passing class gives a `DeliveryDeferred`; an authentication error, a TLS error and an
  `ArgumentError` don't.
- `Action Mailer logs nothing` — `ActionMailer::Base.logger` is nil.

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-1.5, AC-4.7
**Depends on:** T2
**Wave:** 2

## Wave 3: Asking

### Task T4: The request page and its limits

**Files:**
- Create: `app/controllers/password_resets_controller.rb`, `app/controllers/concerns/password_reset_limits.rb`,
  `app/views/password_resets/new.html.erb`, `spec/requests/password_reset_requests_spec.rb`
- Modify: `app/views/sessions/new.html.erb`

**Interfaces:**
- Consumes: `PasswordReset.available?`, `DeliveryJob.perform_later(user&.id, Time.current)`.
- Produces: `PasswordResetsController#new, #create`; `PasswordResetLimits` included by it, with
  `CLIENT_BURST = 10`, `CLIENT_HOURLY = 20`, `INSTANCE_HOURLY = 500`, `ADDRESS_BURST = 3`, `ADDRESS_DAILY = 10`,
  `CHANGE_BURST = 10` (used by T5's `update`, declared here).

**Notes:** Every `rate_limit` names its action (`only: :create`; T5's `only: :update`), so no `GET` counts. A client
is `request.remote_ip` through `IPAddr#native` (so `::ffff:203.0.113.9` is that IPv4 address; masking a mapped address
would make every IPv4 visitor one client), masked to /64 only when it is still IPv6, and the raw string when it doesn't
parse (`IPAddr::Error`; `remote_ip` can be ""), in one private method all the client limits use. `create` queues with a block and raises `job.enqueue_error` unless `successfully_enqueued?`: a failed queue
insert returns false and would otherwise answer as if sent. The success answer and the address limits' answer are one
private method. The controller's first `before_action` sets `response.headers["x-runtime"] = "0"` (Rack::Runtime
keeps a header already set), so no answer states how long it took. `allow_unauthenticated_access`; then, in order: `head :not_found` unless available; on
`new`/`create` redirect signed-in users; then the concern's `rate_limit`s (so declare the gates before including it),
each with a distinct `name:`, store `config.x.sign_in_rate_limit_store || Rails.cache`: client 10 in 3 minutes, client
20 in 1 hour, instance 500 in 1 hour (`by:` a constant), address 3 in 15 minutes, address 10 in 24 hours. The first
three render the request form with the typed address and "Too many attempts. Try again in a few minutes." at 429. The
address two do exactly what success does: 303 to `new_session_path` with AC-1.2's notice. The address key is
`OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("password reset address limit", 32),
User.normalize_value_for(:email_address, address))`, `address` being `params[:email_address]` when it is a String, else
"". `create` does `User.find_by(email_address: address)` and queues. Views: the words of the spec's "Words"; the
sign-in page's "Forgot your password?" is a `<p>` child of `c-auth` shown only when available. Both pages:
`no_store`, and `content_for :head` with `turbo-cache-control` `no-cache`; `layouts/brand_appbar`.

**Test cases:**
- `links to the request page from sign-in` and `shows one email field` (AC-1.1).
- `answers a user's address, in any case and spaced, and queues their job` (AC-1.2); `answers an unknown, blank or
  malformed address the same and queues a job with no user` — same status, location and flash (AC-1.3).
- `a known and an unknown address run the same queries and queue one job each` — with `spec/support/query_counting.rb`
  or the statement recorder; no mail built, no `generate_token_for`, no `BCrypt::Password.create` (AC-4.2).
- `sends a signed-in user to the collection and queues nothing` (AC-1.6).
- `over the address limit answers as usual and queues nothing, known and unknown alike` — 3 in 15 minutes; 10 in 24
  hours across windows with `travel`; another address still queues; letter case doesn't matter (AC-4.3).
- `refuses the eleventh in 3 minutes`; `refuses the twenty-first in an hour`, the twentieth accepted and the
  twenty-first the first of a fresh 3-minute window; `refuses the five hundred and first from everyone`, the five
  hundredth accepted and the next from a new client — each 429, nothing queued (AC-4.4).
- `a request a client or instance limit refuses does not count against the address` — each of the three.
- `counts an IPv6 /64 as one client`; `::ffff:203.0.113.9` and `::ffff:203.0.113.10` are two clients, and the first is
  the same client as `203.0.113.9`; an unparseable address is answered, not a 500 (AC-4.9).
- `answers an address over its limit with the same headers as an accepted one` — the same header names and the same
  values except `x-request-id` and the cookie's encrypted value; the cookie's name and attributes match.
- `states no run time` — `x-runtime` is `0` on the form, an accepted and a refused request (AC-4.10).
- `refuses a submission without the forgery token` — with `allow_forgery_protection` on, as
  `spec/requests/locations_spec.rb` does.
- `reads a parameter that is no string as blank` — `email_address[]=`.
- `fails alike for every address when the job cannot be queued`.
- `the emailed link ignores the request's Host header` — POST with `Host: evil.example`, perform, read the delivery
  (AC-3.4).
- `answers 404 with the feature off and shows no link` — `GET new`, `POST`, sign-in page, without the tag (AC-3.1).
- `is not stored, keeps no snapshot and loads nothing from elsewhere` (AC-4.6); `goes to sign-up on an empty instance`.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.6, AC-3.1, AC-3.4, AC-4.2, AC-4.3, AC-4.4, AC-4.6, AC-4.9, AC-4.10
**Depends on:** T3
**Wave:** 3

## Wave 4: Setting the password

### Task T5: The change and its page

**Files:**
- Create: `app/models/password_reset/change.rb`, `app/views/password_resets/edit.html.erb`,
  `spec/models/password_reset/change_spec.rb`, `spec/requests/password_resets_spec.rb`
- Modify: `app/controllers/password_resets_controller.rb`, `app/controllers/concerns/password_reset_limits.rb`

**Interfaces:**
- Consumes: `token_in`, `user_for`, `User#end_sessions!`, `CHANGE_BURST`.
- Produces: `PasswordReset::Change.new(token:, password:, password_confirmation:)`; `#save → :changed | :dead_link |
  :invalid`; `#user → User | nil` (holding the errors when `:invalid`); `#token → String`.
  `PasswordResetsController#edit, #update`.

**Notes:** `save` order (FR-2): find the user by the token (`:dead_link`, nothing hashed); a password that isn't a
String or is blank is `:invalid` with the length message (the setter ignores ""); set `password` and
`password_confirmation` (`to_s`, so a missing one is a mismatch) which hashes, outside any transaction; `valid?` and
return `:invalid` for errors on either; then `User.transaction`: `User.uncached { PasswordReset.user_for(token) }`
(`:dead_link` if nil), `update!(password_digest: user.password_digest)`, `end_sessions!`. A stored account that fails
another of `User`'s validations raises there, as any save of it would. Limit, `only: :update`: 10 in 3 minutes by
client (T4's method) and a keyed digest of the tidied token, 429, the form with the token and no password. Controller: `resume_session` before `edit`/`update`;
`:changed` → `terminate_session`, 303 to sign-in, "Your password is changed. Sign in with the new one."; `:dead_link`
→ 422 with "That link has expired or has already been used.", a link "Ask for a new link" and the form with an empty
field; `:invalid` → 422 with the field errors (`shared/field_errors`) and the token. The page: "Reset link" field
`name="token"`, `type="text"`, `autocomplete="off"`, `autocapitalize="none"`, `spellcheck="false"`, hint "Paste the
whole link from the email.", never `hidden` in the server's HTML; "Password" (hint "At least 12 characters.") and
"Confirm password", `autocomplete="new-password"`; "This signs you out on every device."; button "Set new password".

**Test cases:**
- Model: `changes the password and ends every session` (AC-2.3); `refuses a short, blank, missing, too long or
  unconfirmed password and keeps the link live` (AC-2.4); `refuses a dead link without hashing` for expired, altered,
  empty, used, deleted user, changed email, changed password (AC-2.5); `a password change that lands while the new one
  is hashed wins` — wrap `BCrypt::Password.create` to change the password first; result `:dead_link`, the other
  password stands (AC-2.6).
- Model, `:backup, :committed`: `writes the digest and ends the sessions in one transaction, hashed before it` — no
  transaction open at the hash; `UPDATE users` and `DELETE FROM sessions` between one begin and one commit (AC-4.8).
- Request: `signs out the browser and answers at sign-in` (AC-2.3); `takes a whole pasted link` with brackets and
  spaces (AC-2.2); `answers 422 with the field's message and keeps the token` (AC-2.4); `answers a dead link with a way
  to ask again` (AC-2.5); `signs out a browser signed in as someone else and leaves their password and other sessions`
  (AC-2.7); `changes nothing on a GET`; `refuses the eleventh submission of one token in 3 minutes, a live one included,
  and not the same client with another token` (AC-4.5); `refuses a submission without the forgery token`; `reads a
  token or password that is no string as blank`;
  `answers 404 on every route with the feature off, a live token included` (AC-3.1); `is not stored, keeps no snapshot
  and loads nothing from elsewhere` (AC-4.6).

**Implements:** FR-1, FR-2 | **Satisfies:** AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-2.6, AC-2.7, AC-3.1, AC-4.5, AC-4.6, AC-4.8, AC-4.9
**Depends on:** T4
**Wave:** 4

## Wave 5: The fragment

### Task T6: The script and the browser flow

**Files:**
- Create: `app/javascript/controllers/reset_link_controller.js`, `spec/system/password_reset_spec.rb`
- Modify: `app/views/password_resets/edit.html.erb`

**Interfaces:**
- Consumes: the page of T5.
- Produces: Stimulus `reset-link` with targets `field` (a `<div>` with no class around the whole `c-field`, because
  `.c-field` sets `display:flex`, which beats `hidden`; no new CSS) and `input`.

**Notes:** On `connect`: take what follows `#token=` from `window.location.hash`; fill the input only when it is empty;
remove the fragment with `history.replaceState(history.state, "", pathname + search)`; set `field.hidden` to whether
the input holds anything. No decoding in the script (the server tidies).

**Test cases:**

System specs, tagged `:password_reset`:

- `takes a person from sign-in to a new password` — Forgot your password?, send, perform the job, visit the emailed
  link's path and fragment; no "Reset link" field, `location.hash` empty; set the password; sign in with it (AC-2.1).
- `shows the link field when there is no fragment` — visit the page bare (AC-2.8).
- `keeps the token through a refused password` — a short password, then a good one, with no link pasted (AC-2.4).

**Also:** render both pages and the sign-in page at 1280 px and 390 px, light and dark; compare with `AuthPage`;
screenshots for the pull request.

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.4, AC-2.8
**Depends on:** T5
**Wave:** 5

## Wave 6: Nothing leaks

### Task T7: The log proof

**Files:**
- Create: `spec/requests/password_reset_logging_spec.rb`

**Interfaces:**
- Consumes: the whole flow and `FailingDelivery`.
- Produces: nothing.

**Notes:** Capture by `Rails.logger.broadcast_to` at debug. Each example has a positive control (the capture holds the
request line and the job's line) so an empty capture can't pass. Any leak found is fixed in the file that leaks, in
this task.

**Test cases:**
- `no log line holds the token, the link or the address through asking, sending, refusing and using` (AC-4.1).
- `no log line holds the address when the delivery method raises quoting it` — permanent and passing, retries
  included, `perform_enqueued_jobs`; the recorded error holds no address either (AC-4.1, AC-4.7).

**Implements:** FR-1, FR-2 | **Satisfies:** AC-4.1
**Depends on:** T6
**Wave:** 6

## Wave 7: Documents

### Task T8: README, area docs, design system, indexes

**Files:**
- Modify: `README.md`, `docs/releasing.md`, `docs/architecture/tenancy-and-accounts.md`,
  `docs/architecture/release-and-deploy.md`, `docs/design-system/components/AuthPage.md`, `CLAUDE.md`,
  `docs/specs/README.md`

**Interfaces:**
- Consumes: the built behaviour.
- Produces: nothing.

**Notes:** README: the variable table gains `WYRMS_HOARD_URL`; "Email" says what the app now sends, that password reset
needs SMTP and the address, to turn off the provider's click tracking and link rewriting, and that behind a proxy
missing from `WYRMS_HOARD_TRUSTED_PROXIES` every client shares one limit (20 asks an hour); Accounts keeps the
operator command for an instance without mail (AC-3.6). The area doc states the spec's accepted limits as written.
The root `README.md` says nothing of mail and is not changed. `releasing.md` Unreleased: an older `compose.yaml` passes no
`WYRMS_HOARD_URL`, an older image ignores it. Tenancy and accounts: the reset's rules, limits, open endpoints table,
the "no email" statements, constants, sources. Release and deploy: ten variables, the address's shape, the quiet
mailer logger. `AuthPage`: the two pages and the link field. `CLAUDE.md`: a sentence pointing at the area doc. Specs
index: the row for 126 and the supersessions, both directions (004, 112). Follow `.claude/rules/documentation.md`;
distillation itself runs at session end.

**Test cases:**
- `bin/rspec spec/design_system_files_spec.rb spec/image_publishing_spec.rb` stays green; the rest is verified by
  reading (AC-3.6).

**Implements:** FR-1 | **Satisfies:** AC-3.6
**Depends on:** T7
**Wave:** 7

## Wave 8: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 8

The session's own, not a subagent's:

- `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then (with a suite slot from the coordinator) the
  full `bin/ci`.
- Check every acceptance criterion against evidence in `verification.md`.
- A development boot with SMTP and no address shows the warn line; with both, the sign-in link.
