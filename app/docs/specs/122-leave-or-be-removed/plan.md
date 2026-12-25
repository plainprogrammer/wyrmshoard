# Implementation Plan: Leave a Household, or Be Removed from It

**Goal:** A member leaves a household or a manager removes them, each keeps their own collection in a new household of one, and a removed member is told once.
**Spec:** docs/specs/122-leave-or-be-removed/spec.md (approved at Gate A; O3's admin refusal pending)
**Decisions:** docs/adr/0030-a-household-is-a-group-of-accounts.md (no new ADR)
**Created:** 2026-12-24

## Global Constraints

- Every path and command is relative to `app/`. Test-first: each task writes its failing examples, sees them fail, implements, sees them pass, runs `bin/rubocop -a` on its files, `ruby script/yard/comment_ratchet.rb` and `ruby script/old_name/check.rb`, and commits once.
- Run only targeted examples (`bin/rspec <files>`), one run at a time: the test database is shared. Never `bin/ci`, `bin/ci rspec` or all of `spec/system/`. Never push; never `--no-verify`.
- Never use: `bin/rails console`/`c`, `bin/rails dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or a method, `kamal deploy|rollback|setup`, edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**` or `.claude/**`. Use `bin/rails runner` (development or test) for one-off checks.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file or the repository's `deploy/`.
- One git operation per shell call. Write the commit message to a file and run `git commit -F <file>` alone. Messages: `feat(122): …` (or `test`/`docs`), ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.
- Every public class, module and method added or changed gets a summary comment saying why (`.claude/rules/code-documentation.md`); no `{…}` in comments.
- User-facing words are the spec's, verbatim (spec decisions 4, 5 and 7).
- Use the existing `c-household`, `c-members`, `c-menu`, `c-confirm`, `c-section`, `c-status__message` and `c-btn` classes; no new class or token; one new rule only (T5).
- No request names a household or a membership. A member is a user's id looked up in the signed-in user's own household.
- Stay out of session scope, `Current.account` resolution and the export format's version (spec 123's).

## Review Focus

1. **A household left without a manager.** Two managers leave at once. Pinned in T2: "refuses the second of two managers who leave".
2. **A removal that reaches someone it must not.** Pinned in T4: "answers 404 for every id that is not a plain member of one's own household".
3. **The migration's reverse copying `users`** would delete every membership. Pinned in T1: "reverses without copying users".
4. **The alert used up by a page nobody saw.** Pinned in T5: "keeps the alert for a page the person is shown".
5. **A departure that stops part way.** Pinned in T2: "leaves everything as it was when a step fails".

## Complexity notes

- No Wave 0: the tasks run one after another on one test database (as spec 120's plan did); each task's Interfaces carry the exact signatures.

## Batches

Implementer batches: T1–T2, T3–T4, T5–T7. The `.claude/rules` line of T7 is made by the controller, not an implementer.

## Wave 1: Data and models

### Task T1: The column

**Files:**
- Create: `db/migrate/20261224170000_add_removed_from_household_to_users.rb`, `spec/migrations/add_removed_from_household_to_users_spec.rb` (after `spec/migrations/add_destination_to_number_entry_lines_spec.rb`, the precedent for a column: `around` puts the column back and both directions are followed by `User.reset_column_information`; rows are read with `select_all` while it is down)
- Modify: `db/schema.rb` (by `bin/rails db:migrate` in development; commit only the new column and version), `docs/export-format/README.md` (one Coverage row, beside the other `users` columns), `spec/export_format_document_spec.rb` (`users.removed_from_household` in the left-out list)

**Interfaces:**
- Consumes: nothing.
- Produces: column `users.removed_from_household` (string, null). The migration has `up` (`add_column`) and `down` that executes `ALTER TABLE users DROP COLUMN removed_from_household`: Rails' `remove_column` copies the table, and inside the migration's transaction that deletes every membership through `ON DELETE CASCADE`. The comment says so.
- Coverage row: `users.removed_from_household`, "Left out", "The name of a household the user was removed from, kept until they are told: a fact about a group, not about the collection."

**Test cases:**
- `reverses without copying users` (`:backup, :committed`) — Given two users with sessions and memberships, when the migration goes down, then the column is gone and every `users`, `memberships` and `sessions` row (ids and values) is still there; when it goes up, the column is back and null.
- `runs again with nothing left to do` — Given the column, when the migration's `up` runs again, then nothing is raised (`add_column` with `if_not_exists: true`, as the households migrations are written).
- Existing: `spec/export_format_document_spec.rb`, `spec/migrations` pass.

**Implements:** FR-3 | **Satisfies:** AC-4.4 (the migration), AC-4.5
**Depends on:** nothing
**Wave:** 1

### Task T2: Leaving and removal

**Files:**
- Create: `app/models/household/leaving.rb`, `spec/models/household/leaving_spec.rb`
- Modify: `app/models/household.rb`, `app/models/membership.rb` (`may_remove?`; the header comment), `app/models/household/joining.rb` (use `admit!`; the header comment), `app/models/user.rb` (`Household.of_one`), `script/upgrade/seeds/next.rb`, `spec/script/upgrade/seeds_spec.rb`, `spec/models/membership_spec.rb`, `spec/models/household_spec.rb`

**Interfaces:**
- Consumes: `users.removed_from_household` (T1); `Household.name_for(user_name)`; `Household::Joining`; `expect_household_invariants!`.
- Produces: `Household.of_one(user_name) → Household` (unsaved, named by `name_for`): the one place a household of one is built, used by `User#build_account_and_household` and by a departure.
- Produces: `Household#admit!(user, role:) → Household` — deletes the user's membership without callbacks, creates one here, moves the account (`user.account.reload.update!(household: self)`) and returns the household left. Writes; the caller holds the transaction. `Joining#move` uses it, so a membership is replaced in one method.
- Produces: `Membership#may_remove?(other) → Boolean`: `manager? && other.member? && other.household_id == household_id` (ruling P1, its one home).
- Produces: `Household::Leaving.new(user:)` (the signed-in person acting); `#check → :ready | :alone | :only_manager` (writes nothing); `#leave! → :left | :alone | :only_manager`; `#removable(member_id) → Membership` (`member_id` a String or an Integer, accepted only when `member_id.to_s.match?(/\A\d+\z/)`), raising `ActiveRecord::RecordNotFound` for any other id, no member of the actor's household, or one the actor `may_remove?` not; `#remove!(member_id) → User` (the removed user), same raise; `#household_name → String | nil`: the actor's household's name, set by `check` when it answers `:ready` or `:only_manager` (the leave page asks with it), and the left household's name after `leave!` answers `:left`, after `removable` and after `remove!`.
- `leave!` and `remove!` run in `ActiveRecord::Base.uncached { ActiveRecord::Base.transaction { … } }` and read memberships from the database inside it. Both part a person through one private method that reads the old household, calls `leave_household_collection(user:, household:)` (private, empty, its comment naming spec 122 O1 to O3 and #384), saves `Household.of_one(user.name)` and calls `admit!(user, role: :manager)`. `remove!` then `update!`s the removed user's `removed_from_household` (reset the `membership` association first). `leave!` does not save the `users` row. Both reset the parted user's `membership` association in an `ensure`, as `Joining#join!` does, so a rolled back write leaves no stale record.
- `next.rb`: after Mary, a fourth user `"Joan"` (`joan@upgrade.example`) joins Ada's household by a code and `Household::Leaving.new(user: ada).remove!(joan.id)` removes them. The facts line is unchanged.

**Test cases:**

In `leaving_spec.rb` (with `rows` as in `joining_spec.rb`) unless a case names another file:

- `moves a leaver into a household of one` — Given Ada's household with Sam and a live code, when Sam `leave!`s, then `:left`; Sam is manager of a new household named for Sam; the old keeps name, Ada and the code; `household_name` is the old name; invariants hold.
- `changes only the account's household and update time` — Given a leaver with a lot, place, deck with a proxy, wish, sitting, session and EUR, when `leave!`, then each row and the `users` row are identical, the `accounts` row differs only in `household_id` and `updated_at`, and the export is equal but for its timestamp.
- `lets a leaver join again` — Given Sam left, when Sam joins Ada's household with a new code, then `:joined`.
- `refuses the only manager` and `has nothing for a person alone to leave` — `check` and `leave!` answer `:only_manager` / `:alone`, rows unchanged.
- `refuses the second of two managers who leave` — Given two managers and no one else, when each `leave!`s in turn, then `:left` then `:alone`; with a member too, `:left` then `:only_manager`.
- `removes a plain member and keeps the notice` — Given Sam with `fill_collection`, when `remove!`, then it returns Sam; `removed_from_household` is the old name; the tables that changed are exactly `accounts`, `households`, `memberships` and `users`, the last in that column and `updated_at` only; Sam's export is equal but for its timestamp and names no household; invariants hold (AC-2.4, AC-4.5).
- `refuses a removal it must not make` — plain member actor, admin who is a plain member, self, another manager, another household's user, unknown id, `"12abc"`, `""`, nil, a member who has left, an actor demoted since: each raises `RecordNotFound`, rows unchanged.
- `reads past the query cache` (`:backup, :committed`, as `joining_spec.rb`) — Given a second manager seen inside `ActiveRecord::Base.cache` and then demoted through a separate `SQLite3::Database`, when `leave!`, then `:only_manager`.
- `reads past the query cache for a removal too` (`:backup, :committed`) — Given `removable` answered inside `ActiveRecord::Base.cache` and the actor then demoted through a separate connection, when `remove!`, then `RecordNotFound` (AC-2.8).
- `leaves everything as it was when a step fails` — a leaver whose account is made invalid with `update_column(:currency, "XXX")`, and a removed user made invalid with `update_column(:name, "")`: `ActiveRecord::RecordInvalid`, rows identical, no new household, and the parted user's `membership.household` is still the old one.
- `lets a manager remove a member and nobody else` (`membership_spec.rb`) — `may_remove?` is true for a manager and a plain member of one household; false for a member actor, another manager, themself and another household's member.
- `builds a household of one unsaved` (`household_spec.rb`) — `Household.of_one("Ada")` is new and named by `name_for`.
- `admits a user and keeps the household they left` (`household_spec.rb`) — `admit!` replaces the membership with one of the given role, moves the account, returns the household left and destroys no household.
- `gives the next seed an owed notice and keeps its household of two` (seeds_spec) — Given `next.rb`, then Joan alone has `removed_from_household`, one household has Ada and Mary, invariants hold.
- Existing: `joining_spec.rb`, `household_spec.rb`, `user_spec.rb`, `account_spec.rb`, `spec/script/upgrade` pass unchanged.

**Implements:** FR-1 | **Satisfies:** AC-1.3 to AC-1.5, AC-1.7 to AC-1.10, AC-2.4, AC-2.6, AC-2.8, AC-4.3, AC-4.4 (the seed)
**Depends on:** T1
**Wave:** 1

## Wave 2: Pages

### Task T3: Leaving from the page

**Files:**
- Create: `app/controllers/households/memberships/removals_controller.rb`, `app/views/households/memberships/removals/new.html.erb`, `app/views/households/_leave.html.erb`, `spec/requests/household_leaving_spec.rb`
- Modify: `config/routes.rb` (and its comment), `app/controllers/households/memberships_controller.rb`, `app/controllers/households_controller.rb` (its comment), `app/controllers/concerns/shows_household.rb`, `app/views/households/show.html.erb`, `app/helpers/households_helper.rb`, `spec/requests/households_spec.rb`, `spec/helpers/households_helper_spec.rb`

**Interfaces:**
- Consumes: `Household::Leaving#check`, `#leave!`, `#household_name` (T2); `Account#copies_count`; `render "layouts/appbar", section: nil, detail: true, back_path: household_path` at the top of a page and `render "layouts/tabbar", section: nil` at its end, as `households/join_confirmations/create.html.erb` writes them (`section` has no default).
- Produces: routes inside `resource :household … scope module: :households`: `resource :membership, only: %i[create destroy] do resource :removal, only: :new, module: :memberships end`. Helpers `new_household_membership_removal_path`, `household_membership_path`.
- Produces: `Households::MembershipsController#destroy` — `:left` → 303 `household_path`, notice "You left <name>."; `:only_manager` → 303 `new_household_membership_removal_path`; `:alone` → 303 `household_path`, no message. `JoinAttemptLimit` stays `only: :create`.
- Produces: `Households::Memberships::RemovalsController#new` — `:alone` → redirect to `household_path`; `:only_manager` → a branch of `new.html.erb` (as `admin/users/deletions/new.html.erb` branches), the page "You're the only manager" / "Make another member a manager before you leave." / link "Back to the household"; `:ready` → the confirmation: heading "Leave <household>?" from the check's `household_name`, `leave_sentence`, `button_to "Leave household", method: :delete` (`c-btn--danger`), "Cancel". `<title>` "Leave household · Wyrm's Hoard" or "You're the only manager · Wyrm's Hoard".
- Produces: `HouseholdsHelper#leave_sentence(copies) → String`: "You keep your own collection, 1,204 copies." ("1 copy"; with 0, "You keep your own collection.").
- Produces: `ShowsHousehold#load_household_page` sets `@may_leave = Household::Leaving.new(user: Current.user).check == :ready`; `show.html.erb` renders `households/leave` last, by its full path, when `@may_leave`.

**Test cases:**
- `shows a plain member a Leave section, last` — h2 ends with "Leave"; text "You keep your own collection."; link to the leave page (AC-1.1).
- `shows the only manager no Leave section and a household of one none` (AC-1.6, decision 6).
- `shows a manager beside another manager the Leave section`.
- `asks before leaving and writes nothing` — heading, sentence with "1,204 copies" (lots of 1,204), with 1, with 0; danger button; Cancel (AC-1.2).
- `leaves and says so` — 303, "You left Ada's household.", a household-of-one page, still signed in (AC-1.3, AC-1.4).
- `answers the only manager with the refusal` — the page's three lines, no button; DELETE → 303 to it, nothing written (AC-1.6, AC-1.7).
- `sends a person alone to the household page` — GET and DELETE, no message (AC-1.9).
- `sends a visitor to sign in` — both requests (AC-4.7).
- `ignores a household or account in the request`.
- `does not count against the join's attempts` — eleven `DELETE /household/membership` by the only manager all answer 303, and a join step afterwards is not 429.
- `lets a leaver join another household with its live code` — Sam leaves Ada's household, then sends a third household's code through both join steps and reads "You joined …" (AC-1.5).
- `keeps the old household's 404s` — the old manager still gets 404 for the leaver's records.
- Existing, updated: `households_spec.rb`'s plain-member example expects the "Leave" heading; the page's query count stays equal for two and three members. Run `spec/requests/household_joining_spec.rb` and `spec/system/households_spec.rb` too: both draw the changed page.

**Implements:** FR-2 | **Satisfies:** AC-1.1 to AC-1.4, AC-1.6, AC-1.7, AC-1.9, AC-4.7
**Depends on:** T2
**Wave:** 2

### Task T4: Removing from the page

**Files:**
- Create: `app/controllers/households/members_controller.rb`, `app/controllers/households/members/removals_controller.rb`, `app/views/households/members/removals/new.html.erb`, `spec/requests/household_removal_spec.rb`
- Modify: `config/routes.rb`, `app/views/households/_members.html.erb`, `app/helpers/households_helper.rb`, `spec/helpers/households_helper_spec.rb`, `spec/requests/households_spec.rb`, `spec/requests/admin/users_spec.rb`

**Interfaces:**
- Consumes: `Household::Leaving#removable`, `#remove!`, `#household_name`; `Membership#may_remove?` (T2); `member_joined_on(membership)`.
- Produces: routes: `resources :members, only: :destroy do resource :removal, only: :new, module: :members end`. Helpers `household_member_path(user_id)`, `new_household_member_removal_path(user_id)`.
- Produces: `Households::Members::RemovalsController#new` — `removable(params[:member_id])`; heading "Remove <name> from <household>?", `removal_sentence`, `button_to "Remove <name>", method: :delete` (`c-btn--danger`), "Cancel"; `<title>` "Remove <name> · Wyrm's Hoard"; a detail page back to the household page.
- Produces: `Households::MembersController#destroy` — `remove!(params[:id])`, 303 `household_path`, notice "Removed <name> from the household.".
- Produces: `HouseholdsHelper#removal_sentence(membership) → String`: "Sam keeps their own collection. Sam joined 12 December 2026."
- `_members.html.erb`: on a row for which `own.may_remove?(membership)`, a `details.c-menu[data-controller=menu]` with `summary.c-btn.c-btn--ghost.c-btn--sm.c-btn--icon[aria-label="Actions for <name>"]` holding `icons/more`, and `a.c-menu__item.c-menu__item--danger` "Remove from household" (HouseholdPage.md).

**Test cases:**
- `gives a manager a menu on each plain member's row only` — none on their own row, another manager's, or for a plain member (AC-2.1, AC-2.5).
- `asks before removing and states nothing of the member's collection` — Sam has lots; page holds no figure of them; rows unchanged (AC-2.2).
- `removes and says so` — 303, "Removed Sam from the household.", the code kept (AC-2.3).
- `answers 404 for every id that is not a plain member of one's own household` — another household's, own, another manager's, unknown, "12abc", one already removed; GET and DELETE; and every request of a plain member, admin or not (AC-2.5, AC-2.6).
- `ignores a household, role or account in the request` (AC-2.7).
- `sends a visitor to sign in` (AC-4.7).
- `lets an admin delete a manager once the others are removed` and `deletes a removed member, or a leaver, with their new household only` (users_spec; AC-4.1, AC-4.2), each followed by `expect_household_invariants!` (AC-4.3).
- `takes no removal notice from a request` (users_spec) — an admin's `PATCH` of a user carrying `user[removed_from_household]` leaves the column null.
- Existing, updated: in `households_spec.rb`'s "shows a manager the members and the code", the member rows' text now holds "Remove from household", and line 151 now asserts that `#invitation_code` is absent and that there is exactly one `.c-menu` in `main`, on Sam's row. Run `spec/requests/household_joining_spec.rb` and `spec/system/households_spec.rb` too.

**Implements:** FR-2 | **Satisfies:** AC-2.1 to AC-2.3, AC-2.5 to AC-2.7, AC-4.1, AC-4.2, AC-4.7
**Depends on:** T3
**Wave:** 2

## Wave 3: The alert, the browser and the documents

### Task T5: The removed member is told

**Files:**
- Create: `app/controllers/concerns/household_removal_notice.rb`, `app/views/shared/_household_removal.html.erb`, `spec/requests/household_removal_alert_spec.rb`
- Modify: `app/models/user.rb`, `app/controllers/application_controller.rb`, `app/views/layouts/application.html.erb`, `app/helpers/households_helper.rb`, `spec/helpers/households_helper_spec.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/models/user_spec.rb`, `spec/design_system_files_spec.rb`

**Interfaces:**
- Consumes: `users.removed_from_household`; `ApplicationController#prefetch?`; `turbo_frame_request?`; `Household::Leaving#remove!` (T2).
- Produces: `User#claim_household_removal → String | nil`: nil without a query when the attribute is blank; else one conditional `User.where(id:, removed_from_household: name).update_all(removed_from_household: nil)`, returning the name only when it changed one row, and clearing the attribute on the object without leaving it dirty (assign nil, then `clear_attribute_changes(%w[removed_from_household])`; `reload` and `restore_attributes` are wrong here). A busy database (`ActiveRecord::StatementTimeout`, `SQLite3::BusyException`) is logged and returns nil, as `Authentication#record_use_of` does. The comment says why it skips the model.
- Produces: `HouseholdRemovalNotice`, included in `ApplicationController`, with `helper_method`s `household_removal_alert → String | nil` (claims, once per request, only when `Current.user && request.get? && !request.head? && !prefetch? && !turbo_frame_request?`) and `household_removal_withheld? → Boolean` (`prefetch?` and `Current.user&.removed_from_household.present?`).
- Produces: `HouseholdsHelper#removed_from_household_sentence(name) → String`: "You're no longer in <name>."
- Layout: inside `div#status` (not on a focused page), before the flash message, an `if (name = household_removal_alert)` written inline in the layout's one line renders `shared/_household_removal` with `name:`, whose whole content is `p.c-status__message.c-status__message--alert[data-turbo-temporary]`. The `if` is never inside the partial: a partial with nothing to say still writes a newline, `.c-status:empty` then stops matching, and every page shows an empty strip. In `head`, `meta[name=turbo-prefetch][content=false]` when `household_removal_withheld?`.
- CSS: a block of its own headed "Household departures (spec 122)", after a blank line, between the Households (spec 113) block and the reduced-motion block: `.c-status__message + .c-status__message { margin-top:var(--space-2); }`. Its heading and comment cite no other spec: `spec/design_system_files_spec.rb` counts some.

**Test cases:**
- `claims the notice once` (user_spec) — two objects of one user: the first returns the name, the second nil; the column is null; `updated_at` unchanged; a blank one runs no query (AC-3.6, AC-3.8).
- `says it on the next page only` — Sam signs in, is then removed and is still signed in; GET shows the alert line with `data-turbo-temporary`; the next GET does not (AC-3.1).
- `says it after signing in` — removed while signed out; sign in asking for the scanner first: the scanner keeps it, the next page says it (AC-3.2).
- `keeps the alert for a page the person is shown` — HEAD, a `Turbo-Frame` request, the scanner, a redirecting GET and a form's 422 answer leave the column set (AC-3.3).
- `neither shows nor uses it on a prefetch, and turns prefetch off` — with `X-Sec-Purpose: prefetch`: no alert, the meta, column set; the next GET shows it and has no meta (AC-3.4).
- `stands above the page's own result line and its Undo` — after a bulk removal's redirect (see the bulk removal specs): the alert line first, then the message with its Undo, which works (AC-3.5).
- `says nothing to a leaver or anyone else` and `costs a person owed nothing no query` — no `UPDATE "users"` statement, no statement naming `households`, `memberships` or `household_invitations`; for a person owed nothing, no statement matching `removed_from_household` either, and on a page with no flash `html.at("#status").inner_html == ""` (AC-3.7, AC-3.8).
- `keeps the spacing rule in a block of its own, above the reduced-motion block` (design_system_files_spec, after the spec 101 example).
- Existing: `spec/requests/households_reads_spec.rb`, `spec/requests/shell_spec.rb`, `spec/system/design_system_households_spec.rb` pass unchanged.

**Implements:** FR-3 | **Satisfies:** AC-3.1 to AC-3.8
**Depends on:** T2
**Wave:** 3

### Task T6: In the browser

**Files:**
- Create: `spec/system/household_departures_spec.rb`
- Modify: what it finds (views or the T5 CSS block)

**Interfaces:**
- Consumes: the pages of T3 to T5; `system_sign_in_as`, `open_in_viewport_frame`, `narrow_frame_fits?`, `within_narrow_frame`, `page_fits_sideways?` as `spec/system/households_spec.rb` uses them.
- Produces: nothing other tasks use.

**Test cases:**
- `removes a member through the row menu` — manager opens "Actions for Sam", "Remove from household", "Remove Sam"; the result line shows (AC-2.1 to AC-2.3).
- `tells the removed member once` — Sam signs in before the removal (signing in loads a page, which would use the alert up); then Sam follows two nav links: the alert shows on exactly one of the two pages (the first may have been prefetched); then Sam follows one more link, which shows none, and goes Back twice to the page that showed it, which no longer does (AC-3.1).
- `leaves through the Leave section` — a plain member leaves and lands on the household-of-one page (AC-1.1 to AC-1.3).
- `fits at 345px and 361px with names of 100 characters and no space` — the manager's page with a row menu open, the removal confirmation, the leave confirmation and the only manager's refusal do not scroll sideways, through `open_in_viewport_frame` (AC-4.6).
- `fits a page with the alert at both widths` — Sam signs in before the column is set. `open_in_viewport_frame` cannot serve here, since it may load the page twice and the first load uses the alert up: the example opens with `open_in_narrow_frame` itself, sets the column again (`update_column(:removed_from_household, name)`) before every open (the corrective one for the scrollbar's width too), then asserts the frame's `clientWidth` is the viewport and `page_fits_sideways?` (AC-4.6).

**Implements:** FR-2, FR-3 | **Satisfies:** AC-4.6
**Depends on:** T4, T5
**Wave:** 3

### Task T7: The documents

**Files:**
- Modify: `docs/releasing.md`, `docs/design-system/components/HouseholdPage.md`, `docs/design-system/components/StatusMessage.md`, `docs/design-system/components/StatusAction.md`, `docs/design-system/README.md` (Households, "What is live"), `CLAUDE.md` (Project Status), `.claude/rules/multi-tenancy.md` (the controller's, not an implementer's)

**Interfaces:**
- Consumes: what T1 to T6 built. The area docs are distill-feature's, not this task's. The root's `../docs/roadmap.md` cites #382 too: by the root rules that is a pull request of its own, so it is noted for the coordinator and not edited.
- Produces: `releasing.md` without the hold paragraph, with an upgrade note naming `AddRemovedFromHouseholdToUsers`; HouseholdPage.md's #382 parts marked live, the only manager's missing Leave section and what #383 owes; StatusMessage.md and StatusAction.md saying a removed member's alert can stand above the page's line; the multi-tenancy rule's "name none in a request" amended for a household action on a member.

**Test cases:**
- Read against spec 122: no sentence still says leaving or removal is not live, and no hold remains (AC-4.8).
- `bin/rspec spec/design_system_files_spec.rb spec/export_format_document_spec.rb` and `ruby script/old_name/check.rb` pass.

**Implements:** FR-2 | **Satisfies:** AC-4.8
**Depends on:** T5
**Wave:** 3

## Wave 4: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 4

- `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then the full `bin/ci` with a system-suite slot (by the pre-push hook at the one push).
- Every acceptance criterion checked against evidence in `verification.md`; AC-4.4's upgrade half is `bin/upgrade-smoke` in CI's image job.
