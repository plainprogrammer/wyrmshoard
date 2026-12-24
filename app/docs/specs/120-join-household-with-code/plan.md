# Implementation Plan: Join a Household with an Invitation Code

**Goal:** A manager creates an invitation code, a person who is alone joins with it, every member sees the household, and deleting, restoring and upgrading stay safe.
**Spec:** docs/specs/120-join-household-with-code/spec.md (approved at Gate A; P1 to P7 pending)
**Decisions:** docs/adr/0030-a-household-is-a-group-of-accounts.md (no new ADR)
**Created:** 2026-12-24

## Global Constraints

- Every path and command is relative to `app/`. Test-first: each task writes its failing examples, sees them fail, implements, sees them pass, runs `bin/rubocop -a` on its files, `ruby script/yard/comment_ratchet.rb` and `ruby script/old_name/check.rb`, and commits once.
- Run only targeted examples (`bin/rspec <files>`), one run at a time: the test database is shared. Never `bin/ci`, `bin/ci rspec` or all of `spec/system/`. Never add `--no-verify`; never push.
- Never use: `bin/rails console`/`c`, `bin/rails dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or a method, `kamal deploy|rollback|setup`, edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**` or `.claude/settings*.json`. Use `bin/rails runner` (development or test) for one-off checks.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file or the repository's `deploy/`.
- Every public class, module and method added or changed gets a summary comment saying why (`.claude/rules/code-documentation.md`); no `{…}` in comments.
- User-facing words are the spec's, verbatim. Say "household", "member", "manager", "invitation code" (design system README, Households).
- No new CSS and no new token: `c-household`, `c-members`, `c-code`, `c-confirm`, `c-tag`, `c-form`, `c-field`, `c-section`, `c-btn` exist.
- A request never names a household, membership or user (spec decision 11). A plain member's manager request is a 404.
- One git operation per shell call. Commit messages: `feat(120): …` (or `test`/`docs`), ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.
- Where a pending ruling is named (P2, P3, P4, P6, P7), keep it in the one place the task states, so another ruling changes only that.

## Review Focus

1. **The household changes between the check and the join.** A joiner who gained a member would be moved out, leaving it with no manager. Pinned in T3: "refuses a joiner who gained a member after the check".
2. **A join that stops part way.** Membership, account and household must move together. Pinned in T3: "leaves everything as it was when a step fails".
3. **The code in a log.** It is a credential. Pinned in T1: "keeps the code out of inspect and logged SQL" and T5: "keeps the code out of the request log".
4. **The confirmation page in a real browser.** A 200 answer to a form is dropped by Turbo; request specs can't see that. Pinned in T8: "joins through the browser".
5. **An admin deleting a household's only manager.** Today `destroy!` would raise. Pinned in T7: "refuses with words and deletes nothing".

## Complexity notes

- No Wave 0: the tasks run one after another on one test database, so stubs with failing contract tests would only leave the branch red between batches. Each task's Interfaces carry the exact signatures instead.

## Batches

Implementer batches: T1–T2, T3–T4, T5–T6, T7–T8; T9 by itself.

## Wave 1: The code

### Task T1: The invitation table and model

**Files:**
- Create: `db/migrate/20261224150120_create_household_invitations.rb`, `app/models/household/invitation.rb`, `spec/models/household/invitation_spec.rb`, `spec/migrations/create_household_invitations_spec.rb`, `spec/factories/household_invitations.rb`
- Modify: `db/schema.rb` (by `bin/rails db:migrate` in development; commit only the new table and version), `app/models/household.rb`, `config/initializers/filter_parameter_logging.rb`, `script/upgrade/seeds/next.rb`

**Interfaces:**
- Consumes: `Household` (`app/models/household.rb`), whose `before_destroy :refuse_while_held, prepend: true` must stay first.
- Produces: table `household_invitations` (`household_id` not null, foreign key `on_delete: :cascade`, unique index; `invitation_code` string not null, unique index; `expires_at` datetime not null; timestamps), created with `if_not_exists: true` in a reversible `change`.
- Produces: `Household::Invitation < ApplicationRecord` (table name is inferred), `belongs_to :household`; constants `LIFETIME = 7.days` (P2), `CODE_LENGTH = 8`, `ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"`; `.live → ActiveRecord::Relation` (`expires_at` later than now); `.normalize(text) → String | nil` (drop every character that is not a letter or digit, upcase, `O`→`0`, `I`/`L`→`1`; nil unless then 8 characters of `ALPHABET`); `.find_live(text) → Household::Invitation | nil` (nil without a query when `normalize` is nil; the one deliberate read across households, with a comment saying so); `.create_or_keep!(household) → Household::Invitation` (in one `transaction`, so two creates can't both insert; keeps a live one, destroys an expired one and creates anew, else creates, with `SecureRandom.alphanumeric(CODE_LENGTH, chars: ALPHABET.chars)`; `previously_new_record?` is true only when made); `#live? → Boolean`; `#formatted_code → String` (`"XXXX-XXXX"`).
- Produces: `Household#invitation` (`has_one :invitation, class_name: "Household::Invitation", dependent: :delete`).
- Produces: factory `:household_invitation` (association `household`, a generated code, `expires_at` of `LIFETIME.from_now`). An example that checks the household invariants passes a user's household, since the factory's own household has no member.
- `:invitation_code` is added to `filter_parameters`, which Rails also applies to `inspect` and logged SQL binds.
- `script/upgrade/seeds/next.rb` calls `Household::Invitation.create_or_keep!(grace.membership.household)` after the users are made.

**Test cases:**
- `makes a code of the alphabet that lasts seven days` — Given a household and frozen time, when `create_or_keep!`, then 8 characters of `ALPHABET` and `expires_at` 7 days on.
- `keeps a live code and replaces an expired one` — Given a live code, when `create_or_keep!`, then the same row and `previously_new_record?` false; given time 7 days on (the instant itself is expired), then a new code, one row and `previously_new_record?` true.
- `reads what is typed forgivingly` — Given `"k7qm 4tob"`, `"K7QM4T0B\n"`, `"K7QM–4T0B"` (en dash), `"K7QM 4T0B"` with a no-break space, when `normalize`, then `"K7QM4T0B"`; given `""`, 7 or 9 characters, or a `U`, then nil, and `find_live` runs no query.
- `finds only a live code` — Given an expired and a live invitation, when `find_live` with each, then nil and the record.
- `goes with its household` — Given a household of one with a code, when its user is deleted, then the household and the code are gone; a bypassing delete of the household row cascades.
- `holds one code per household and one household per code` — Given a row, when a second is inserted with the same household or code, then the database refuses.
- `keeps the code out of inspect and logged SQL` — Given the SQL log captured at debug, when a code is created and looked up, then neither the log nor `inspect` holds it.
- `creates the table and reverses` (migration spec, `:committed`, after the pattern of `spec/migrations/add_decks_spec.rb`) — Given the migrations, when this one is rolled back and run again, then the table goes and returns with the same indexes and foreign key.
- Existing: `spec/script/upgrade/seeds_spec.rb` passes with no seed exception; `spec/migrations` passes (the older households migrations roll back with the new table present).

**Implements:** FR-1 | **Satisfies:** AC-1.2, AC-2.4, AC-2.11 (model part), AC-4.4
**Depends on:** nothing
**Wave:** 1

## Wave 2: Restore and the upgrade proof

### Task T2: A restore ends every code

**Files:**
- Modify: `lib/wyrms_hoard/backup/snapshot.rb`, `lib/wyrms_hoard/backup/restore.rb`, `script/upgrade/rules.rb`, `script/upgrade/harness.rb`, `spec/lib/wyrms_hoard/backup/snapshot_spec.rb`, `spec/lib/wyrms_hoard/backup/restore_spec.rb`, `spec/script/upgrade/expected_changes_spec.rb`, `script/upgrade/compare.rb`, `spec/script/upgrade/compare_spec.rb`, `spec/script/upgrade/harness_spec.rb`

**Interfaces:**
- Consumes: table `household_invitations` (T1).
- Produces: `Snapshot#end_invitations! → void`: deletes every row of `household_invitations` in rollback-journal mode; does nothing when the file has no such table (a backup from before this release would otherwise read as damaged). Called in `Restore`'s `prepare`, after `end_sessions!`.
- Produces: the restore report gains the sentence "Household invitation codes are gone too." on every restore; its other sentences are unchanged.
- Produces: `Upgrade::ExpectedChanges::RESTORE_ENDS_INVITATIONS = %w[household_invitations]` and `.restore_empties → Array<String>` (the sessions' list plus it); `restore_effects` covers `restore_empties`, each entry with its own reason; the harness passes `emptied: ExpectedChanges.restore_empties`. `RESTORE_ENDS_SESSIONS` is unchanged. `Compare`'s "not emptied" words no longer say every table is emptied by ending sessions: they say a restore empties this table. The backup format version stays 2.

**Test cases:**
- `removes every invitation code` — Given a copy holding two codes, when `end_invitations!`, then the table is empty and every other table is as before.
- `leaves a file from before the table alone` — Given a copy with the table dropped, when `end_invitations!`, then nothing is raised.
- `restores with no code and says so` — Given a backup holding a live code, when restored, then the restored table is empty and the report includes the sentence.
- `restores a backup made before invitation codes` — Given a backup whose primary lacks the table and its migration version, when restored, then it succeeds.
- `fails when a restore leaves an invitation behind` (harness_spec, after the sessions example) — Given a restored database that kept an invitation row, then the backup leg fails naming the table; given it removed, then it passes.
- `says a restore empties the table` (compare_spec) — the difference's words name no session.
- `lists the tables a restore empties` — `restore_effects` tables equal the sessions' list plus `household_invitations`, all `rows_removed`; the existing guard that `RESTORE_ENDS_SESSIONS` matches the cascades from `sessions` passes unchanged.
- Existing: `bin/rspec spec/lib/wyrms_hoard/backup spec/script spec/backup_guards_spec.rb` passes.

**Implements:** FR-4 | **Satisfies:** AC-4.3, AC-4.5 (the allowance)
**Depends on:** T1
**Wave:** 2

## Wave 3: Joining

### Task T3: The join

**Files:**
- Create: `app/models/household/joining.rb`, `spec/models/household/joining_spec.rb`
- Modify: `app/models/membership.rb` (its header comment: joining is the one place a membership is replaced), `script/upgrade/seeds/next.rb`, `spec/script/upgrade/seeds_spec.rb`

**Interfaces:**
- Consumes: `Household::Invitation.find_live(text)` (T1); `User#membership`, `User#account`; `expect_household_invariants!` (`spec/support/household_invariants.rb`).
- Produces: `Household::Joining.open_to?(user) → Boolean`: whether this person may join another household, the one home of P4; `check`, `join!` and the household page all ask it.
- Produces: `Household::Joining.new(user:, code:)`; `#check → :ready | :not_alone | :invalid | :own_household` (read only); `#join! → :joined | :not_alone | :invalid | :own_household`; `#household → Household | nil` (the inviting household after `:ready` or `:joined`).
- Order in both: `open_to?` (no other membership in the user's household), then the code (`find_live`), then whether it is their own household's.
- `join!` reads all three again inside one `transaction` (SQLite's IMMEDIATE serializes writers), reading the membership from the database, not the association cache. It runs no precondition query outside that transaction and wraps its reads in `ActiveRecord::Base.uncached`: a request has the query cache on, which would otherwise answer a repeated read from before another process's commit. It then: keeps the old household's record; deletes the membership without callbacks; creates `Membership` (the inviting household, the user, role `member`); `update!`s the account's household; `destroy!`s the old household (raises and rolls back if anything is still in it); destroys the invitation (P3: that one line). It resets the user's `membership` association afterwards. The `users` row is not saved.
- `next.rb`: a third user (`"Mary"`, `mary@upgrade.example`) joins Ada's household with a code from `create_or_keep!` through `join!`; Grace's code (T1) stays. The facts line is unchanged.

**Test cases:**
- `moves a person who is alone into the inviting household` — Given two households of one and a live code, when `join!`, then `:joined`; role `member`, `created_at` now; the account in it; the old household gone; the code gone; invariants hold.
- `changes only the account's household and update time` — Given a joiner with a lot, a place, a deck with a proxy, a wish, a scanner sitting, a session and EUR, when `join!`, then each of those rows and the `users` row are identical, the `accounts` row differs only in `household_id` and `updated_at`, and `CollectionExport`'s output is equal but for its timestamp.
- `refuses a joiner whose household has another member` — Given a plain member, and a manager with a member, when `check` and `join!` with a live, a wrong and an own code, then `:not_alone`, nothing written, code kept.
- `refuses a joiner who gained a member after the check` — Given `check` answered `:ready`, when another user then joins the joiner's household and `join!` runs, then `:not_alone` and nothing moves.
- `reads past the query cache` (tagged `:backup, :committed`) — Given, inside `ActiveRecord::Base.cache`, `check` answered `:ready` and a member is then added to the joiner's household through a separate `SQLite3::Database` connection, when `join!`, then `:not_alone`.
- `answers invalid for a code that is blank, unknown, expired, withdrawn or used` — each gives `:invalid` and writes nothing.
- `answers own_household for the joiner's own code` — `:own_household`, code kept.
- `lets one of two joiners use a code` — Given both checked, when each `join!`s in turn, then `:joined` then `:invalid`.
- `answers a mutual join as no longer alone` — Given A and B hold each other's codes, when A joins then B, then `:joined` then `:not_alone`, and A's code is gone.
- `leaves everything as it was when a step fails` — Given a failure after the membership is replaced (the joiner's account made invalid with `update_column(:currency, "XXX")`, so `update!` raises) and from the old household's `destroy!` (a second account in it, `create(:account, household: old)`), then memberships, accounts, households and codes are as before. No Active Record internal is stubbed.
- `takes an eighth member, hosted or not` (`in_both_hosted_modes`) — Given 7 members, when another joins, then `:joined`.
- `gives the next seed a household of two` (seeds_spec, replacing the household-of-one example) — Given `next.rb`, then `Membership.count == User.count`, one household has two members with one manager, and one invitation exists.
- Existing, updated: seeds_spec's currency example ("gives one account a currency other than the default") asserts Grace's EUR by email address, since a third user is now seeded.

**Implements:** FR-2 | **Satisfies:** AC-2.2, AC-2.3, AC-2.7, AC-2.8, AC-2.9, AC-2.13, AC-4.5, AC-4.7
**Depends on:** T1
**Wave:** 3

## Wave 4: The page

### Task T4: The household page and the code's buttons

**Files:**
- Create: `app/controllers/households_controller.rb`, `app/controllers/concerns/shows_household.rb`, `app/controllers/households/invitations_controller.rb`, `app/helpers/households_helper.rb`, `app/views/households/show.html.erb`, `app/views/households/_invitation.html.erb`, `app/views/households/_members.html.erb`, `app/views/households/_join_form.html.erb`, `spec/requests/households_spec.rb`
- Modify: `config/routes.rb`, `spec/routing/routes_spec.rb` (only if it lists resources by name)

**Interfaces:**
- Consumes: `Household::Invitation.create_or_keep!`, `.live`, `#formatted_code`; `Household#invitation`; `User#membership`, `Membership#manager?`; `Household::Joining.open_to?(user)` (T3).
- Produces routes: `resource :household, only: :show` with, under `scope module: :households`, `resource :invitation, only: %i[create destroy]`, `resource :join_confirmation, only: :create`, `resource :membership, only: :create` (helpers `household_path`, `household_invitation_path`, `household_join_confirmation_path`, `household_membership_path`). The last two controllers come in T5, so the join form leads nowhere until then.
- Produces: concern `ShowsHousehold` with private `load_household_page → void` (sets `@membership`, `@household`, `@memberships` ordered by `created_at, id` with users preloaded, `@alone` for the title and members, `@can_join` from `Joining.open_to?` for the join form (P4), and `@invitation`: the live code, only for a manager) and `render_household_page(status: :ok, code_error: nil, code: nil) → void` (calls `no_store`, loads, renders `households/show`).
- Produces: `Households::InvitationsController#create` (303 to the page; "Created an invitation code." only when a code was made) and `#destroy` (deletes any code, 303, "Withdrew the invitation code."); both 404 unless `Current.user.membership.manager?`.
- Produces: `HouseholdsHelper#invitation_expiry_sentence(invitation)` → "Works once, until 31 December 2026 at 14:05 UTC." (P2, P3: the words), `#member_joined_on(membership)` → "joined 12 December 2026".
- Page: `main.c-main.c-page.c-household`; `render "layouts/appbar", section: nil` and the tabbar; `content_for :head` a `turbo-cache-control` `no-cache` meta. Markup as `docs/design-system/components/HouseholdPage.md`, states 1, 3 and 4 as the spec's decision 11 table (no Leave, menus or Rename; P5). The join form shows when `@can_join`. Alone: title "Household", the lead "Your collection is private. In a household, each person keeps their own.", "Invite someone" (with "Create a code and pass it on yourself." above the create button) and "Join a household". Otherwise: the household's name as `h1` and title, "2 members", Members, and for a manager "Invitation code".
- Join form: posts to `household_join_confirmation_path` with `data: { turbo: false }`; one text field `id` and `name` `invitation_code`, `autocomplete="off"`, `autocapitalize="characters"`, `autocorrect="off"`, `spellcheck="false"`, its value `code`, and `code_error` under it through `shared/field_errors` with `c-field--invalid` and `field_error_describedby`; submit "Join".

**Test cases:**
- `shows a household of one only how to invite and how to join` — Then title "Household · Wyrm's Hoard", the lead, the button, the field; no household name, "Members" or tag.
- `creates a code and shows it with its expiry` — 303, notice, `XXXX-XXXX` in `.c-code`, the sentence, "Withdraw code".
- `keeps a live code without a result line` and `offers a new code once it expired`, whose create shows "Created an invitation code.".
- `withdraws the code, twice alike`.
- `shows a manager of two the members and the code` — name as heading and title, "2 members", rows in join order with "(you)", tags and dates; no join field, Leave, Rename or menu.
- `shows a plain member no invitation section and never the code` and `answers 404 to a plain member's create and withdraw` (an admin who is a plain member too).
- `shows no other household's members and no email address`.
- `ignores a household id in the request`.
- `sends a visitor to sign in` for `GET /household` and `POST` and `DELETE /household/invitation` (the two join routes are T5's).
- `is not stored` — `Cache-Control: no-store` and the `turbo-cache-control` meta.
- `runs as many queries for three members as for two` (`spec/support/query_counting.rb`).

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.1, AC-1.3, AC-1.4, AC-1.5, AC-1.6, AC-1.7, AC-1.8, AC-3.2, AC-3.3, AC-3.4, AC-3.5
**Depends on:** T1, T3
**Wave:** 4

## Wave 5: The two join steps

### Task T5: Entering and confirming a code

**Files:**
- Create: `app/controllers/concerns/join_attempt_limit.rb`, `app/controllers/concerns/join_answers.rb`, `app/controllers/households/join_confirmations_controller.rb`, `app/controllers/households/memberships_controller.rb`, `app/views/households/join_confirmations/create.html.erb`, `spec/requests/household_joining_spec.rb`
- Modify: `spec/support/authentication_helpers.rb`

**Interfaces:**
- Consumes: `Household::Joining` (T3); `ShowsHousehold#render_household_page` and the routes (T4).
- Produces: `JoinAttemptLimit` — `USER_LIMIT = 10`, `ADDRESS_LIMIT = 30`, `WINDOW = 3.minutes`; two `rate_limit` calls on `create` with `scope: "household_join"` (one count across both controllers) and names `"address"` (by `request.remote_ip`, declared first) and `"user"` (by `Current.user.id`), `store: Rails.application.config.x.sign_in_rate_limit_store || Rails.cache`; refused: the household page, status 429, `flash.now[:alert]` "Too many attempts. Try again in a few minutes.".
- Produces: `JoinConfirmationsController#create`: `no_store`; `:ready` renders the confirmation (200); `:not_alone` 303 to the page with alert "Nothing was changed. You're already in a household with other members."; `:invalid` the page, 422, "That code isn't valid. Ask for a new one."; `:own_household` 422, "That code is for your own household.".
- Produces: `MembershipsController#create`: `:joined` 303 with notice "You joined <household name>."; the other outcomes as above. Both read only `params[:invitation_code].to_s`. The words for the two errors and the alert are defined once, in the concern `JoinAnswers` that both controllers include.
- Confirmation page: `main.c-main.c-page.c-household` > `section.c-confirm`, `h1.c-pagehead__title` "Join <name>?", "Your collection comes with you and stays private.", a form to `household_membership_path` with the code in a hidden `invitation_code` field and a `c-btn--primary` "Join household", a `c-btn--secondary` "Cancel" link to the page; detail appbar with `back_path: household_path`; title "Join household · Wyrm's Hoard"; the `no-cache` meta.
- `authentication_helpers.rb`: the limit's store is cleared before `type: :system` examples too.

**Test cases:**
- `asks before joining and writes nothing` — 200, the heading and sentence, only the household's name of it, no rows changed.
- `joins and says so` — 303, notice on the page, members listed.
- `answers each bad code alike at both steps` — blank, unknown, expired, withdrawn, used → 422 with the field error; withdrawn between the steps → 422.
- `answers your own household's code` — 422, code still live.
- `refuses a person in a household with others at both steps, whatever they type` — 303 with the alert, code unused.
- `answers a resent join with the alert` — the same POST twice: the second changes nothing.
- `ignores a role, household or user in the request`.
- `refuses the eleventh attempt of a user across both steps` — 429, no statement that filters on the `invitation_code` column (statement recorder; the page still reads the manager's own code by household), nothing written; `travel` 3 minutes and a code is read again.
- `refuses the thirty-first attempt from one address` — across four users.
- `keeps the code out of the request log` — Given the log captured during both steps, then the code is absent.
- `sends no email` — `ActionMailer::Base.deliveries` stays empty across create, join and withdraw.
- `still gives the inviting household 404 for the joiner's records` — Given a joiner with a lot, a place, a deck and a wish, when they have joined and the manager requests each, then 404.
- `is not stored` and `sends a visitor to sign in`.

**Implements:** FR-2 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.5, AC-2.6, AC-2.7, AC-2.10, AC-2.11, AC-2.12, AC-2.14
**Depends on:** T3, T4
**Wave:** 5

## Wave 6: The way in

### Task T6: "Household" in the menu and More, and the guard

**Files:**
- Modify: `app/views/layouts/_appbar.html.erb`, `app/views/mores/show.html.erb`, `spec/requests/admin/navigation_spec.rb`, `spec/requests/shell_spec.rb`, `spec/requests/number_entries_spec.rb`, `spec/requests/locations_spec.rb`
- Rename: `spec/requests/households_invisible_spec.rb` → `spec/requests/households_reads_spec.rb`

**Interfaces:**
- Consumes: `household_path` (T4).
- Produces: `link_to "Household", household_path, class: "c-menu__item"` first in the collector's account menu; `<li><%= link_to "Household", household_path %></li>` in More between Wishlist and Currency. No query is added to any page.

**Test cases:**
- `says household only in the links to it` — Given the collection (grid and table), the admin users list, More and catalog search, for an admin and a collector, then removing the anchors to `household_path` leaves no "household" in the body, and no statement matches `\b(households|memberships|household_invitations)\b`.
- `shows no signed-out page the word` — sign-in and sign-up: no word, no statement (kept as it is).
- `lists users as before` (kept, with the same stripping).
- `shows no switch or working line in a household of two` — on the collection, a card page, Decks, Locations, the Wishlist, More and the household page: no `.c-scope`, no "Working in:", no "Move to household" and no "Move to my collection" (the Move to… between locations stays).
- Existing, run by file: `spec/system/menu_tab_bar_clearance_spec.rb`, `spec/system/number_entry_spec.rb` and `spec/system/wishlist_spec.rb`, which open the menu or More, pass.
- Existing navigation examples, updated: Household first in the menu and after Wishlist on More (`nth-child` positions move by one).

**Implements:** FR-3 | **Satisfies:** AC-3.1, AC-3.6, AC-3.8
**Depends on:** T3, T4
**Wave:** 6

## Wave 7: Deleting

### Task T7: An admin can't strand a household

**Files:**
- Modify: `app/models/user.rb`, `app/controllers/admin/users_controller.rb`, `app/controllers/admin/users/deletions_controller.rb`, `app/helpers/households_helper.rb`, `spec/helpers/households_helper_spec.rb`, `app/views/admin/users/deletions/new.html.erb`, `spec/models/user_spec.rb`, `spec/requests/admin/users_spec.rb`

**Interfaces:**
- Consumes: `Membership#last_manager?`; `Household::Joining` in specs to make a household of two.
- Produces: `User#members_stranded_by_delete → Array<User>`: the other members, in membership order, when this user is the only manager of a household that has others; else empty. `keep_a_manager_for_the_others` uses it.
- Produces: `HouseholdsHelper#stranded_household_sentence(user, others) → String` (P7, the one place): "Ada is the only manager of a household with Sam, and a household needs a manager." with "Sam and Noor" for two and "Sam, Noor and 1 other" / "… 3 others" beyond.
- `destroy`: self-delete refusal as now; else `if @user.destroy` the notice; else, when `members_stranded_by_delete` has anyone, 303 to the users list with that sentence as the alert; else raise `ActiveRecord::RecordNotDestroyed` as `destroy!` did.
- The deletions controller reads the stranded members; the view runs no query. `app/helpers/admin_helper.rb` is not touched: it is the catalog pages', under `spec/admin_catalog_core_spec.rb`.
- Removal page: when others are stranded, `main.c-main.c-page.c-household` with `h1` "Ada can't be deleted yet", the sentence and a `c-btn--secondary` "Back to users"; no delete button and no copy count.

**Test cases:**
- `refuses with words and deletes nothing` — Given Ada manages a household Sam joined, when the removal page is opened and when DELETE is sent, then the words, no button, a 303 with the alert, and both users, accounts and the household remain.
- `names one, two, and more` — the helper with 1, 2, 3 and 5 others.
- `deletes a plain member and keeps the household` — Sam goes; the household, its name and Ada stay; then Ada can be deleted, and the household and its code go.
- `deletes a user alone as before` — existing examples pass.

**Implements:** FR-4 | **Satisfies:** AC-4.1, AC-4.2, AC-4.7
**Depends on:** T3
**Wave:** 7

## Wave 8: The browser

### Task T8: Joining in the browser, and narrow widths

**Files:**
- Create: `spec/system/households_spec.rb`

**Interfaces:**
- Consumes: `system_sign_in_as`, `open_in_viewport_frame`, `page_fits_sideways?`, `within_narrow_frame`, `Household::Invitation.create_or_keep!`, `Household::Joining`.
- Produces: nothing.

**Test cases:**
- `joins through the browser` — Given a manager who creates a code on the page and another user who is alone, when the second reaches Household from the account menu, types the code in lower case without the hyphen and presses "Join", then the confirmation is drawn; "Join household" lands on the page with "You joined …" and both members.
- `shows a wrong code's error on the page` — the field error is drawn.
- `fits 345px and 361px with long names and a code` — Given 100-character unbroken household and member names, for the manager's page with a code, the household of one's page with a code, and the confirmation: no sideways scroll, and the viewport is the one asked for. The confirmation is a POST's answer with no address: for it, open the household page in the frame, submit the code inside `within_narrow_frame`, wait for `.c-confirm`, then check the frame's `clientWidth` and `page_fits_sideways?`.

**Implements:** FR-3 | **Satisfies:** AC-2.1, AC-2.2, AC-3.7
**Depends on:** T5, T6
**Wave:** 8

## Wave 9: Documents

### Task T9: Documents

**Files:**
- Modify: `docs/architecture/tenancy-and-accounts.md`, `docs/architecture/release-and-deploy.md`, `docs/architecture/data-portability.md`, `docs/export-format/README.md`, `docs/backup-restore.md`, `docs/releasing.md`, `docs/design-system/README.md`, `docs/design-system/components/HouseholdPage.md`, `docs/design-system/components/AppHeader.md`, `docs/design-system/components/MorePage.md`, `docs/design-system/previews/HouseholdPage.html`, `docs/design-system/previews/HouseholdPagePhone.html`, `docs/specs/README.md`, `README.md`, `.claude/rules/multi-tenancy.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: the behaviour of T1 to T8 as built.
- Produces: nothing.

**Test cases:**
- `reads true against the code` — every statement added cites the spec's decision or criterion; no RSpec over prose (`.claude/rules/testing.md`); `ruby script/old_name/check.rb` and `bin/rspec spec/export_format_document_spec.rb spec/design_system_files_spec.rb` pass.
- Contents: the tenancy doc (glossary, invariants, states, cross-account reads with the code lookup, the delete refusal, the guard's new file name, accepted limits); release-and-deploy (restore ends codes, the proof's two allowances); `backup-restore.md` (the manual steps also delete the codes); `releasing.md` (an Upgrade note: one new table; and P6's hold paragraph, marked pending, naming #382); the export format (codes and households are not in the file); the design documents (the page is live for #381: the code's format, lifetime and expiry words, the alone-only alert, the shortened lead until #384); the specs index's "Superseded by" notes on rows 090, 030, 031 and 113; `CLAUDE.md`'s accounts sentence in Project Status; `README.md`'s restore paragraph (a restore also ends invitation codes); `.claude/rules/multi-tenancy.md`'s instance-level line gains `household_invitations`; the two previews follow `HouseholdPage.md` (the parameter `invitation_code`, the shortened lead, the expiry words).

**Implements:** FR-1, FR-2, FR-3, FR-4 | **Satisfies:** AC-4.6
**Depends on:** T1 to T8
**Wave:** 9

## Wave 10: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 10

- `spec/system/menu_tab_bar_clearance_spec.rb`, `number_entry_spec.rb` and `wishlist_spec.rb` pass by file.
- `bin/ci checks` passes; `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` passes; the households system specs pass by file.
- Every acceptance criterion is checked against evidence in `verification.md`, with AC-4.4's "no existing row changes" read from the upgrade proof in CI.
- The full `bin/ci` runs under a system-suite slot from the coordinator, before the push, and not before P1 to P7 are ruled.
