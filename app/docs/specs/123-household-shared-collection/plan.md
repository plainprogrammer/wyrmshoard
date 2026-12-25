# Implementation Plan: Work in the Household's Shared Collection (pull request A)

**Goal:** A household of two or more has a collection every member works in, chosen per session, with the drawn-for rule, per-member working state, export and import, and nothing crossing between collections.
**Spec:** docs/specs/123-household-shared-collection/spec.md (1.0.0)
**Decisions:** docs/adr/0036-a-session-works-in-one-collection.md, 0030, 0017
**Created:** 2026-12-24

## Global Constraints

- Every command runs from `app/` of this worktree. One git operation per shell call. Commit with `git commit -F <file>` as its own call, message ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. Never `--no-verify`, never push, never rebase.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, or anything under the repository's `deploy/`.
- Never run (they prompt and stall the worker): `bin/rails console`/`c`, `bin/rails dbconsole`, `bin/rails db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or a method, `kamal`; no edit to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**`, `.claude/settings*.json`. Use `bin/rails runner` (development or test); prove a migration reverses in a spec.
- One test run at a time in the worktree. Per task: `bin/rspec <the task's spec files and the neighbours it names>` and `bin/rubocop -a <changed files>`; expected `0 failures`, no offences. After T3, T7, T9 and T12: `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, expected `0 failures`. Never `bin/ci`, `bin/ci rspec` or all of `spec/system/` (needs a slot from the coordinator).
- Read `.claude/rules/` (multi-tenancy, sqlite-and-migrations, code-documentation) before writing. New or changed public code has a comment (the why). Core files name no collectible.
- A new or changed view uses `c-*` classes and token variables only; invoke the `wyrms-hoard-design-system` skill before view or copy work; words are spec 113's and spec 123's, verbatim.
- Released migrations are never edited. A table whose rows cascade is never rebuilt inside a transaction.
- "Its own words" come from the spec; where this plan and the spec differ, the spec wins and the difference is reported.

- Native mode: one task at a time, in the order T0 to T12, then T14, then T13 (documents last), whatever wave a task names.

**Pending rulings, each isolated:** Q2 (every member edits) needs no code. Q3 and Q4 are Task T11 only. Q5 is Task T4 only. Q6 is Task T6 only; if it is ruled "shared", T6 is dropped and replaced by a refusal of an apply whose upload is not the one previewed (spec, Q6). Nothing later may depend on their internals beyond the signatures below.

## Review Focus

1. **A session resolving to a collection its user is not a member of.** Stale flag after removal, a move, a later join. Pinned in T2: "never resolves to another household's collection"; T3: "a join resets the choice of every member's sessions" and "a joiner is reset when the inviting household already has a collection".
2. **A session-held record writing across after a membership change.** Bulk selection and Undo are per session. Pinned in T5: "a selection made in the household collection is not shown once the session no longer works in it".
3. **A write form with no `kind` once households show.** Pinned in T8: "every write form of every collection page carries the collection".
4. **A migration cascading rows away.** `sessions`, `scanner_sittings`, `number_entries`. Pinned in T1 and T6: "reversing keeps every session, selection and line".
5. **A household collection that holds something destroyed by a join or a delete.** Pinned in T3 and T4: "nothing is written".

## Wave 0: Contracts and Stubs

### Task T0: Test helpers

**Implements:** FR-1
**Files:** Modify `spec/support/household_helpers.rb`
**Interfaces:**
- Consumes: `join_household(user, of:)` (exists).
- Produces: `household_of_two(name: "Sam") -> [User, User]` (an owner and a joined member, owner first, with the household collection made: a join makes it only from T3 on; the cases of T3 and of the backfill that test its making use `join_household` itself), `household_collection_of(user) -> Account`, `use_household_collection(user) -> void` (sets every session of the user; call after `sign_in_as`), `use_own_collection(user) -> void`, `drawn_for_household -> Hash`, `drawn_for_own -> Hash` (the `kind` a form of that collection sends; every write in a T2, T3, T5 or T6 spec for a household of two merges one in from the start, ignored until T7 and needed after it).

**Test cases:** none of its own; T1 and T2 use them.

**Depends on:** nothing
**Wave:** 0

```ruby
# A household of two made as people make one: the second joins with the first's code.
def household_of_two(name: "Sam")
  owner = create(:user)
  member = join_household(create(:user, name:), of: owner)
  owner.membership.reload.household.ensure_shared_account!
  [ owner, member ]
end

# The household's shared account, read through the membership.
def household_collection_of(user) = Account.shared.find_by!(household_id: Membership.find_by!(user:).household_id)

# Puts every session of +user+ in the household collection, as the switch does; call it after sign_in_as.
def use_household_collection(user) = Session.where(user:).update_all(shared_collection: true)
def use_own_collection(user) = Session.where(user:).update_all(shared_collection: false)

# The field a form drawn for that collection sends (spec 123 decision 7).
def drawn_for_household = { kind: "shared" }
def drawn_for_own = { kind: "personal" }
```

Commit: `test(123): household helpers for the shared collection` (with T1's first commit if the column doesn't exist yet).

## Wave 1: The data and the resolution

### Task T1: The household collection's data

**Files:**
- Create: `db/migrate/<ts>_add_shared_collections.rb` (unique index, `sessions.shared_collection`), `db/migrate/<ts+1>_backfill_shared_accounts.rb`, `spec/migrations/add_shared_collections_spec.rb`, `spec/migrations/backfill_shared_accounts_spec.rb`
- Modify: `db/schema.rb` (through `bin/rails db:migrate` in development; keep only this feature's changes), `app/models/account.rb`, `app/models/household.rb`, `spec/models/account_spec.rb`, `spec/models/household_spec.rb`, `spec/support/household_invariants.rb`, `script/upgrade/households.rb`, `spec/script/upgrade/households_spec.rb`, `app/models/user.rb`, `spec/models/user_spec.rb`, `spec/migrations/create_households_and_memberships_spec.rb` (its `versions` gain the two new migrations, which it must take down before `accounts.kind` can go, and its literal index list of `accounts` gains the partial index), `spec/migrations/drop_session_client_columns_spec.rb` (its `versions` gain the first new migration, or its column-order comparison fails in some orders once `sessions` has a later column)

**Interfaces:**
- Consumes: T0.
- Produces:
  - `Household#shared_account -> Account | nil`
  - `Household#ensure_shared_account! -> Account` (idempotent; call inside the caller's transaction; when it **makes** the account it sets `shared_collection: false` on every session of every member, so any maker of a collection resets, spec decision 2)
  - `Account#holds_something? -> Boolean` (a lot, a location of any kind, or a wish)
  - `Account#holdings -> Hash{Symbol => Integer}` with `:copies, :decks, :places, :wishes`
  - column `sessions.shared_collection` boolean, null false, default false
  - Account validation: a shared account has no user; `User` validation: a user's account is personal (checked when the account is loaded, as the membership check is)

**Notes:** the upgrade proof needs no entry in `expected_changes.yml` unless a release holding spec 120's households of two is tagged before this merges, which adds `accounts` rows (then one `rows_added` entry). The index is `add_index :accounts, :household_id, unique: true, where: "kind = 'shared'", name: "index_accounts_on_household_id_shared"`. `add_column` for the sessions flag is SQLite `ADD COLUMN` (no rebuild); its reversal is `execute "ALTER TABLE sessions DROP COLUMN shared_collection"`, never `remove_column` (a rebuild would cascade selections and Undo records). The backfill is plain SQL, idempotent, `disable_ddl_transaction!`, shaped as `db/migrate/20261113120002_backfill_households.rb`; currency from the same setting a new account reads (`Rails.configuration.x.default_currency.code`, validated at boot). Its `down` deletes shared accounts that hold nothing, with their `active_storage_attachments` for import uploads, and raises `ActiveRecord::IrreversibleMigration` naming the household when one holds a lot, location or wish.

**Test cases:**
- `refuses a second household collection, in the database` — Given a household with a shared account, when another `kind: shared` row is inserted for it, then `ActiveRecord::RecordNotUnique`.
- `refuses a user on a shared account` — Given a shared account, when a user is assigned, then the account and the user are both invalid.
- `making a collection resets every member's sessions`.
- `holds something` — Given accounts with a lot, an empty place, a deck with only a proxy, a wish, and nothing, then true, true, true, true, false; `holdings` counts copies 3, decks 1, places 1, wishes 1 for a seeded account.
- `backfill makes one for a household of two or more only` (AC-1.2) — Given households of one and of two, when the migration runs twice, then exactly one shared account exists, for the second, with the default currency, and no other row changed.
- `reversing keeps every session, selection and line` — Given sessions with a bulk selection and a removal, when the first migration is reversed and re-run, then their rows are still there.
- `invariants name a shared account with a user, and two in one household` — Given such a snapshot, `Upgrade::Households.problems` lists each.

**Implements:** FR-1 | **Satisfies:** AC-1.2, AC-1.3
**Depends on:** T0
**Wave:** 1

### Task T2: The working collection and when households show

**Files:**
- Modify: `app/models/current.rb`, `app/models/session.rb`, `app/models/user.rb`, `app/models/collection_import.rb`, `app/models/collection_import/apply.rb`, `app/controllers/collections/import_previews_controller.rb`, `app/controllers/collections/imports_controller.rb`, `spec/models/collection_import_spec.rb`, `spec/models/collection_import/apply_spec.rb`, `spec/requests/households_reads_spec.rb` (its "no query names a household table" expectations; see note)
- Create: `spec/models/current_spec.rb`, `spec/requests/working_collection_spec.rb`

**Interfaces:**
- Consumes: T1.
- Produces:
  - `User#household_collection -> Account | nil` (one query joining `memberships` on the user's id, `eager_load(:household)` so the bar's household name costs no more; never through the `membership` association)
  - `Session#working_account -> Account` (`shared_collection && user.household_collection` else `user.account`)
  - `Current.account -> Account | nil` (memoised in a `CurrentAttributes` attribute, cleared when `Current.session=` is assigned; never an instance variable, which survives a reset)
  - `Current.households_show? -> Boolean` (memoised likewise; true when `Current.account.shared?`, else one query: the user's household has a shared account and two or more memberships or that account holds something)
  - `Current.reset_collection -> void` (drops both memos, for the switch and the join)
  - an account with no user works in import: `CollectionImport.new(account:, file:, user: account.user)` and `CollectionImport::Apply.new(..., user: account.user)`, both controllers passing `user: Current.user`; `view_change` is nil for a shared account and `Apply` writes `collection_view` only when `@account.personal?`; `other_name` and `other_email_address` still compare a person's file with the signed-in user, in either collection (decision 13; no ruling touches this, the household file's form is T11)

**Test cases:**
- `works in the own collection by default` — Given a member of two, when signed in, then `Current.account` is `user.account`.
- `works in the household collection when the session says so` — Given the flag set, then the shared account.
- `never resolves to another household's collection` — Given the flag set and a membership moved to another household with no shared account, then the own account; with a shared account there (flag still set by hand), then that one and never the old (AC-2.6).
- `households show` — table: household of one with no shared account → false; of two → true; back to one with an empty shared account → false; back to one holding a wish → true; flag set and empty → true (AC-2.5).
- `asks at most two queries` — Given a shared session, resolving account and households_show? twice runs ≤ 2 queries; a personal session runs 1; a visitor runs 0 and households don't show.
- `a preview and an apply work in an account with no user` — Given the household collection, when a person's file is previewed and applied, then the page renders, the lots are replaced and no user's view, name or email changes.
- `a member of the same household gets 404 for the other's records` (AC-4.1, first slice) — lot, location, deck, wish edit of the other member's own collection, from own and from household collection.
- Note for `households_reads_spec`: a page may now name `memberships` and `accounts` for the predicate; keep the assertions that a household of one's pages don't say "household" outside the links, and replace `expect(seen).to be_empty` with: every seen statement is the predicate's (no `households` or `household_invitations` table). The "household of two shows no switch" example is replaced in T10.

**Implements:** FR-1 | **Satisfies:** AC-2.5, AC-2.6, AC-4.1 (part), AC-4.3
**Depends on:** T1
**Wave:** 1

## Wave 2: The household's life

### Task T3: Joining, and the household page

**Files:**
- Modify: `app/models/household/joining.rb`, `app/controllers/concerns/join_answers.rb`, `app/controllers/concerns/shows_household.rb`, `app/views/households/show.html.erb`, `app/views/households/_members.html.erb` (only if needed), `app/views/households/join_confirmations/create.html.erb`, `app/helpers/households_helper.rb`, `spec/models/household/joining_spec.rb`, `spec/requests/household_joining_spec.rb`, `spec/requests/households_spec.rb`, `config/routes.rb`, `app/models/user.rb`, `spec/models/user_spec.rb`, `spec/requests/admin/users_spec.rb`
- Create: `app/views/households/_not_empty.html.erb` (or a template the concern renders), `app/controllers/working_collections_controller.rb` (an empty action; T10 fills it)

**Interfaces:**
- Consumes: `Household#ensure_shared_account!`, `Account#holds_something?`, `#holdings`, `Current.households_show?`.
- Produces:
  - `Household::Joining#check`/`#join!` may answer `:not_empty` (checked after `:not_alone`, before the code is read; re-read inside the write)
  - `HouseholdsHelper#holdings_sentence(holdings) -> String` — "It still holds 312 copies, 2 decks, 1 place and 1 wish. Move or remove them before you join another household." listing only what is held
  - `join!` effects: the joiner's old household's empty shared account is destroyed through the model before the household; the inviting household gets `ensure_shared_account!` (which resets the members' sessions when it makes one, T1); the joiner's sessions get `shared_collection: false` always (spec decision 2)
  - `User`'s `after_destroy` destroys an empty shared account before the household it was the last to leave (spec decision 11, last sentence; not Q5)

**Notes:** the refusal is a page, status 422, with "The household collection isn't empty", the sentence, a plain switch form (T10 provides the route; until then render the button posting to `household_path` is **not** allowed — render the form with `working_collection_path`, so T3 declares the route `resource :working_collection, only: :create` and an empty controller action that T10 fills) and "Back". Page states and lines are spec decision 10 and spec 113 decision 6, state 2.

**Test cases:**
- `makes one household collection, once` (AC-1.1) — a second join makes it (empty, default currency); a third makes no second.
- `a join resets the choice of every member's sessions when it makes the collection` — Given the inviter's session flagged by hand, when someone joins, then false.
- `a joiner is reset when the inviting household already has a collection` (AC-2.6) — Given J working in their own household's empty collection (the other member deleted), when J joins a household that already has one, then J's sessions are false.
- `deleting the members one by one leaves no household and no account` (AC-6.4, second half) — `spec/requests/admin/users_spec.rb`'s AC-4.2/4.7 example stays green.
- `an empty household collection goes with the household a join removes` (AC-6.3).
- `refuses when the household collection holds something, before the code is read` (AC-6.2) — both steps; the invitation is still live; nothing is written; the page lists 312 copies, 2 decks, 1 place, 1 wish.
- `what changed between the two steps is refused inside the write` — a lot added after `check`, then `join!` answers `:not_empty`.
- `the household page counts what it holds` (AC-6.1) — two members with 312 copies: "2 members · 312 copies in the household collection", the lead "… everyone shares one more."; one member whose households show: name, "1 member · …", invitation, Join, no Leave; household of one: no name, role or count.
- `the confirmation says what joining gives` — "You will see and change the household collection with its members."

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-6.1, AC-6.2, AC-6.3, AC-6.4 (empty), AC-2.6 (join half)
**Depends on:** T1, T2
**Wave:** 2

**Before starting:** `git fetch`; if spec 122 is on `origin/main`, merge it first (`git merge origin/main`, then `bin/ci fast`), because T3 and T4 edit `joining.rb`, `user.rb` and the household views that it changes too.

### Task T4: The admin's delete (pending Q5)

**Files:**
- Modify: `app/models/user.rb`, `app/controllers/admin/users_controller.rb`, `app/controllers/admin/users/deletions_controller.rb`, `app/views/admin/users/deletions/new.html.erb`, `app/helpers/households_helper.rb`, `spec/models/user_spec.rb`, `spec/requests/admin/users_spec.rb`

**Interfaces:**
- Consumes: `Account#holds_something?`.
- Produces: `User#household_collection_stranded_by_delete? -> Boolean` (true when this user is the household's only member and its shared account holds something). `before_destroy ..., prepend: true` aborts on it (an unprepended guard runs after the membership is deleted and can't see "only member").

**Test cases:**
- `refuses to delete the only member of a household whose collection holds something` (AC-6.4, AC-9.3) — the page reads "Ada can't be deleted yet", "Ada is the only member of a household whose household collection isn't empty.", "Back to users", offers no delete button; a sent DELETE writes nothing and says the sentence.
- `user.destroy answers false and writes nothing` — model-level.
- `a delete with other members keeps the collection`.
- `an admin's users page lists users only` (AC-1.4).

**Implements:** FR-1 | **Satisfies:** AC-1.4, AC-6.4 (refusal), AC-9.3
**Depends on:** T3
**Wave:** 2

### Task T5: What a session holds

**Files:**
- Modify: `app/models/bulk_selection.rb`, `app/models/bulk_removal.rb` (comment only unless needed), `app/controllers/concerns/bulk_selected.rb`, `app/controllers/concerns/collection_listing.rb`, `app/controllers/concerns/bulk_mode_shortcut.rb`, `app/controllers/collections/selections_controller.rb`, `app/controllers/collections/bulk_removals/undos_controller.rb`, `spec/models/bulk_selection_spec.rb`
- Create: `spec/requests/collection_session_records_spec.rb`

**Interfaces:**
- Consumes: `Current.account`, T0 helpers.
- Produces:
  - `BulkSelection.for(session, account = session.working_account) -> BulkSelection` (the session's selection for that account; one made for another account is destroyed first; the default keeps the dozen spec and seed callers as they are)
  - `BulkSelection.of(session, account) -> BulkSelection | nil` (read only)
  - the Undo finds `Current.session.bulk_removals.where(account: Current.account).find(...)`
  - `BulkRemoval.supersede!(session)` unchanged: one undoable removal per session

**Test cases:**
- `a selection made in the household collection is not shown once the session no longer works in it` (AC-3.5) — bulk table and Set condition / Move to / Remove pages redirect with "Select at least one item."; a POST writes nothing.
- `an Undo from the other collection restores nothing` (AC-3.4, AC-9.2) — Given the membership moved by hand, so households don't show, then 404 with no `kind` and with `kind=personal`; in a household of two, after a switch, 404 with `kind=personal`; back in the right collection it works.
- `starting a selection replaces the other collection's`.
- `a Got it's Undo is scoped the same way` (already scoped: keep it proved).

**Implements:** FR-1 | **Satisfies:** AC-3.4, AC-3.5, AC-9.2 (lookup half)
**Depends on:** T2
**Wave:** 2

## Wave 3: Working state (pending Q6)

### Task T6: One list, sitting and upload per member and collection

**Files:**
- Create: `db/migrate/<ts>_add_member_to_working_state.rb`, `db/migrate/<ts+1>_backfill_working_state_members.rb`, `spec/migrations/add_member_to_working_state_spec.rb`
- Modify: `db/schema.rb`, `app/models/account.rb`, `app/models/user.rb`, `app/models/number_entry.rb`, `app/models/scanner/sitting.rb`, `app/models/import_upload.rb`, `app/models/collection_import/apply.rb`, `app/models/collection_import/working_state.rb`, `app/controllers/concerns/scanner_sitting.rb`, `app/controllers/concerns/number_entry_page.rb`, `app/controllers/concerns/active_storage_gate.rb`, `app/controllers/scanner/sittings_controller.rb`, `app/controllers/scanner/sittings/entries_controller.rb`, `app/controllers/scanner/sittings/entries/undos_controller.rb`, `app/controllers/scanner/sittings/endings_controller.rb`, `app/controllers/collections/number_entries/lines_controller.rb`, `app/controllers/collections/number_entries/lines/undos_controller.rb`, `app/controllers/collections/number_entries/endings_controller.rb`, `app/controllers/collections/import_previews_controller.rb`, `app/controllers/collections/imports_controller.rb`, `script/upgrade/seeds/next.rb`, `spec/migrations/add_condition_to_scanner_sittings_spec.rb` (line 40 asserts the unique index on `account_id` alone), `spec/models/import_upload_spec.rb` (line 13), their specs
- Create: `spec/requests/working_state_members_spec.rb`

**Interfaces:**
- Consumes: T2.
- Produces:
  - column `user_id` on `number_entries`, `scanner_sittings`, `import_uploads`; unique `[account_id, user_id]`
  - `belongs_to :user` on the three, defaulted by `before_validation` from `account.user` and required (so a personal-account caller that names no member keeps working, and a shared one fails loudly)
  - `Account#scanner_sitting(member = user)`, `#number_entry(member = user)`, `#import_upload(member = user) -> record | nil`, over `has_many :scanner_sittings, :number_entries, :import_uploads, dependent: :destroy`
  - `Scanner::Sitting.add!(..., user: account.user)`, `.choose!(account:, user: account.user, **choices)`, `NumberEntry.add!(..., user: account.user)`, `ImportUpload.store!(account:, user: account.user, bytes:, plan:)`, `Apply` (which has `user:` from T2) finds its upload by account and user; every controller passes `user: Current.user`
  - `User` `before_destroy` (declared after the `prepend`ed guards) destroys their rows of all three through the models
  - `User#discard_working_state_in(account) -> void` (for a departure, T12)

**Notes:** the first migration adds the column with `ALTER TABLE … ADD COLUMN user_id integer REFERENCES users (id)` (no table copy; restrict, so a path that forgets the model removal fails rather than orphaning a stored file), an index on `user_id` for each, and swaps the unique index; the second backfills `user_id` from `users.account_id` (a schema change and a backfill are separate migrations). The reversal deletes shared accounts' working rows, with the attachment rows of their import uploads so the sweep releases the files, and removes the columns outside a transaction (`disable_ddl_transaction!`, as `20261105100001_add_location_to_scanner_sittings.rb`), each step guarded. `drop_if_pointless!` and `has_one` comments change with it. `ActiveStorageGate` also requires `record.user_id == Current.user.id` when the record responds to `user_id`. `WorkingState.clear!` destroys every member's sitting and list of the account.

**Test cases:**
- `existing rows get their account's user; reversing keeps every line and entry` (migration).
- `each member sees only their own list, sitting and preview` (AC-3.6) — one setting a place or ending changes nothing of the other's; every added card is the household's; the other's line Undo, sitting-entry Undo, previewed apply and stored file by URL are 404 and change nothing.
- `switching shows the member's working state of that collection` (AC-3.3).
- `an apply ends every member's list and sitting of that collection`.
- `deleting a member removes their working state and stored file from every collection` (AC-3.7) — blob gone, delete succeeds, the other's stays.
- `the own collection behaves as before` — the existing number-entry, scanner and import request and system specs pass unchanged; the two specs named above change only in the index they assert.

**Implements:** FR-1 | **Satisfies:** AC-3.3, AC-3.6, AC-3.7 (delete half)
**Depends on:** T2, T4
**Wave:** 3

## Wave 4: A write lands where it was drawn

### Task T7: The landing table and the check

**Files:**
- Create: `app/controllers/concerns/collection_landing.rb`, `app/controllers/concerns/drawn_for_collection.rb`, `spec/requests/drawn_for_spec.rb`
- Modify: `app/controllers/application_controller.rb`, `app/controllers/{sessions,registrations,households,licences}_controller.rb`, `app/controllers/households/*.rb`, `app/controllers/admin/**` (through `AdminOnly`), `app/controllers/scanner/measurements/*` (the writes under it; `scanner/measurements_controller.rb`, the page, stays a collection controller so its sitting forms carry `kind`), the `working_collections_controller.rb` stub, `app/controllers/collections/exports_controller.rb`

**Interfaces:**
- Consumes: `Current.account`, `Current.households_show?`, `User#household_collection`.
- Produces:
  - `CollectionLanding#collection_landing(address, account:) -> String` — spec 113 decision 4's table over `Rails.application.routes.recognize_path` of a `url_from`-checked address; a record named by the address is read through `account` (the collection the page was drawn for, or being left); anything unrecognised, foreign or nil → `collection_path`
  - `DrawnForCollection` — `class_attribute :acts_on_collection`; class methods `acts_on_no_collection` and `drawn_for_reads(*actions)` (GETs that are checked too); included in `ApplicationController` after `Authentication`, its `before_action` resolves the session with `authenticated?` (some controllers resume it in a later callback of their own) and refuses when a signed-in request on a checked controller has `params[:kind]` other than `Current.account.kind`, or none while `Current.households_show?` or the account is shared
  - `refuse_drawn_for(message) -> void` (default: `redirect_to collection_landing(request.referer, account: <the drawn kind's account, else Current.account>), status: :see_other, alert: message`; overridden by the scanner in T9)
  - `DrawnForCollection.message(account) -> String` — "Nothing was changed. This page was for the household collection, and you're now in your collection." / the reverse; with no `kind`, "Nothing was changed. Reload the page and try again."
  - `Collections::ExportsController`: `drawn_for_reads :show`

**Test cases:**
- `refuses a write drawn for the other collection and lands on its page` (AC-5.1) — for a lot add from a card page, a place add, a deck rename, a wish removal, a bulk set-condition, a currency change: no row changes; location and alert per the table, both directions.
- `looks up no record before the check` — a PATCH to the household lot with `kind=shared` from the own collection answers the redirect, not 404.
- `refuses a write with no collection once households show` (AC-5.3) — both collections; a household of one writes as before.
- `the export refuses a mismatch and sends no file`.
- `an Undo with no kind in a household of two is refused and restores nothing` (AC-9.2).
- `ignores account_id, household_id and user_id` (AC-4.3).
- `lands every row of the table` — a unit-like request spec per table row, a foreign host and an unrecognised address → the collection.
- `leaves the household, admin, session and measurement pages unchecked`.

**Implements:** FR-2 | **Satisfies:** AC-4.3, AC-5.1, AC-5.3, AC-2.3 (table)
**Depends on:** T2
**Wave:** 4

### Task T8: Every form carries its collection

**Files:**
- Create: `app/helpers/drawn_for_helper.rb`, `spec/requests/drawn_for_forms_spec.rb`
- Modify: `app/views/layouts/_appbar.html.erb`, `app/views/mores/show.html.erb`, `app/views/collections/import_previews/_apply.html.erb` (all the export links; the last is drawn only by a POST), `spec/requests/edit_many_spec.rb`, `spec/requests/deck_bulk_shortcut_spec.rb`, `spec/requests/location_bulk_shortcut_spec.rb` (they list a POST form's fields)

**Interfaces:**
- Consumes: `acts_on_collection?`, `Current.account`.
- Produces:
  - `DrawnForHelper#token_tag(token = nil, form_options: {})` — `safe_join([ super, drawn_for_tag ])` (super returns a plain `""` with forgery protection off, and `+` would escape the field in tests only), so `form_with`, `form_tag` and `button_to` carry it (Action View 8.1.4 calls `token_tag` for every non-GET form, with forgery protection off too)
  - `#drawn_for_tag -> ActiveSupport::SafeBuffer` — a hidden `kind` for a signed-in request of a collection controller, else empty
  - `#collection_export_link -> String` — `collection_export_path(kind: Current.account.kind)`

**Test cases:**
- `every write form of every collection page carries the collection` (AC-5.2) — crawl each page of spec decision 5 with data of every kind, in both collections, in a household of one and of two: each non-GET form has `input[name=kind]` with the working kind, and each export link `?kind=`.
- `the household and admin pages' forms carry none`.
- `the import preview, drawn by a POST, carries it in both collections`, the export link included.
- `no view calls collection_export_path but through the helper` — a guard over `app/views`.
- `a form submitted as drawn writes` — for three of them, submit the parsed form's fields.

**Implements:** FR-2 | **Satisfies:** AC-5.2
**Depends on:** T7
**Wave:** 4

### Task T9: The scanner

**Files:**
- Modify: `app/controllers/scanner/readings_controller.rb`, `app/controllers/scanner/printings_controller.rb`, `app/controllers/scanner/sittings_controller.rb`, `app/controllers/scanner/sittings/entries_controller.rb`, `app/controllers/scanner/sittings/entries/undos_controller.rb`, `app/controllers/scanner/sittings/endings_controller.rb`, `app/javascript/controllers/card_reader_controller.js`, `app/views/scanners/_scanner.html.erb`, `app/views/scanners/_panel.html.erb`, `app/views/scanners/_more_panel.html.erb`, `app/helpers/scanners_helper.rb`
- Create: `spec/requests/scanner/drawn_for_spec.rb`, `spec/system/scanner_household_spec.rb`

**Interfaces:**
- Consumes: `refuse_drawn_for`, `drawn_for_reads`.
- Produces: `scanner_printings_path(... kind:)` from the panel links; the reading's `FormData` carries `kind` from `data-card-reader-kind-value` on the `c-scan` element; each controller's `refuse_drawn_for` per the spec's "The scanner's refusals" table.

**Test cases:**
- `each scanner request drawn for the other collection writes nothing and answers in its place` (AC-5.4) — one example per row of the table: status, target region, sentence, no row changed.
- `a scanner page's requests carry its collection` — the reading value, the All printings link, the forms.
- `a stale scanner tab says the sentence` (system): switch in another session row by hand, capture by "Use a photo" or a stubbed reading, then the pane shows the alert. Run only this file.

**Implements:** FR-2 | **Satisfies:** AC-5.4
**Depends on:** T8
**Wave:** 4

## Wave 5: The switch and the words that orient

### Task T10: The switch

**Files:**
- Modify: `app/controllers/working_collections_controller.rb`, `config/routes.rb`, `app/views/layouts/application.html.erb`, `app/views/layouts/_appbar.html.erb`, `app/views/mores/show.html.erb`, `app/views/collections/show.html.erb`, `app/helpers/application_helper.rb`, `app/helpers/scanners_helper.rb`, `app/views/scanners/_destination_sheet.html.erb`, `app/views/scanners/_sitting_bar.html.erb`, `config/third_party_licences.yml`, `spec/requests/households_reads_spec.rb`
- Create: `app/views/layouts/_collection_switch.html.erb`, `app/views/icons/_house.html.erb`, `spec/requests/collection_switch_spec.rb`, `spec/system/collection_switch_spec.rb`

**Interfaces:**
- Consumes: `CollectionLanding`, `Current.households_show?`, `Current.reset_collection`.
- Produces:
  - `POST working_collection_path` with `kind` and `return_to`: sets `Current.session.shared_collection` (only to shared when households show), destroys the session's bulk selection, redirects per the table (303)
  - `ApplicationHelper#page_title -> String` — the layout's title; in the household collection, on a collection page, " · Household" goes before " · Wyrm's Hoard" (not on `collections#show`, whose title is "Household collection · Wyrm's Hoard")
  - `ApplicationHelper#collection_switch?  -> Boolean` — signed in, households show, the controller acts on a collection and the page is not focused
  - `ScannersHelper#scanner_destination` prefixes "My collection · " or "Household · " when households show

**Notes:** the switch is a plain `<form method="post">` with `authenticity_token` (not `form_with`, whose `token_tag` would add a second `kind`), markup of `CollectionSwitch.md` exactly; `return_to` is `request.fullpath` for a GET, else the referer's path. The bar is rendered in the layout between the app bar and `#status`. The account menu's first line is `c-menu__note`. The house icon's paths are spec 113 decision 13's (lucide-static 1.72.0); add `_house.html.erb` to the Lucide entry's `files` and note it in `source`. The switch form is the one collection-page form with no hidden `kind` (its buttons are the `kind`), so T8's crawl in `drawn_for_forms_spec.rb` is changed here to leave it out by its class, `c-scope__form`.

**Test cases:**
- `shows the bar, the menu line and the own collection to a new session` (AC-2.1).
- `switches, and every later page works there until switched back` (AC-2.2) — heading "Household collection", the household's name and note.
- `lands by the table and drops a bulk selection; a foreign return_to lands on the collection` (AC-2.3).
- `nothing of it when households don't show, and a hand-made switch changes nothing` (AC-2.4).
- `titles and the scanner's value name the household`, and the destination sheet shows the read-only Collection line (AC-2.7);
- `a household of one whose collection holds something keeps the switch` (AC-9.4, first half) — after the admin deletes the only other member while the collection holds a copy, Ada's pages carry the switch and the household page shows the one-member state.
- `a collection page in the household collection costs at most two queries more than the same page for a user alone`.
- `admin, household and licence pages keep their titles and have the menu line` (AC-2.8).
- `replaces spec 120 AC-3.8`: a household of two shows the switch on those pages; a household of one does not.
- system: the bar at 390px and 1280px switches by keyboard, nothing scrolls sideways.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.7, AC-2.8
**Depends on:** T7, T8
**Wave:** 5

## Wave 6: Taking it out, bringing it in

### Task T11: Export and import of the household collection (Q3, Q4)

**Files:**
- Modify: `app/models/collection_export.rb`, `app/models/collection_import.rb`, `app/views/collections/import_previews/show.html.erb`, `app/helpers/import_previews_helper.rb`, `app/models/export_format/v5.schema.json`, `docs/export-format/v5.schema.json` (if it is a separate copy), `docs/export-format/README.md`, `spec/support/export_format_rules.rb` (its sameness rule slices `household_name` with the person's fields), `docs/export-format/examples/problems.json`, their specs
- Create: `docs/export-format/examples/valid/household.json`, `docs/export-format/examples/invalid/profile-both-forms.json` (`household_name` beside `name` only, so it has exactly one problem), `docs/export-format/examples/comparison/household-base.json` and `household-different-name.json`, `spec/requests/household_export_import_spec.rb`

**Interfaces:**
- Consumes: `Account#shared?`, `Household#name`, the userless-account handling of T2.
- Produces:
  - shared profile `{ "household_name" => String }`, filename `collector-export-household-<date>.json` (all of Q3 and Q4 is in `CollectionExport#to_h`, `#filename`, the schema and the document)
  - schema: `profile` uses `if: {required: ["household_name"]}` / `then` (the other three are `false`) / `else` (required as today), so every existing invalid example keeps its one problem
  - `CollectionImport#household_name -> String | nil` (the file's); `#view_change` also nil when the file is a household's; `#other_name`/`#other_email_address` nil for a household's file

**Test cases:**
- `the household collection's file holds it and no member` (AC-7.1) — valid against the schema; no member's name or address anywhere in the bytes.
- `round trips into an empty household collection` (AC-7.2).
- `a file of either kind applies to either collection` (AC-7.3) — replaces only the working one; view changes only in the own; no name or email ever; the preview says "This file holds your collection. Applying it replaces the household collection." or "… holds a household collection. Applying it replaces your collection.", and "This file holds a household collection, “Ada's household”."
- `both or neither profile form is not well-formed; every earlier example reads as before` (AC-7.4).
- `two household files with different names are not the same collection` (the comparison example).

**Implements:** FR-4 | **Satisfies:** AC-7.1, AC-7.2, AC-7.3, AC-7.4
**Depends on:** T2, T10
**Wave:** 6

## Wave 7: Departures, proofs, documents

### Task T12: The privacy proofs

**Files:** Create: `spec/requests/household_privacy_spec.rb`; change only what a failing case shows is wrong.

**Interfaces:**
- Consumes: T0 helpers and everything before it.
- Produces: nothing new.

**Test cases:**
- `private stays private` (AC-4.1, AC-4.2) — every record kind of another member and of another household is 404 or absent, with sessions in either collection.
- `every write of a household session is the household's, and the other member changes them` (AC-3.1, AC-3.2).

**Implements:** FR-1 | **Satisfies:** AC-3.1, AC-3.2, AC-4.1, AC-4.2
**Depends on:** T3, T5, T6, T10
**Wave:** 7

### Task T14: What spec 122 owes (only if spec 122 is in `origin/main`)

**Files:** first `git fetch`, then `git merge origin/main` (unless T3 already did). Then, before anything else: every controller spec 122 added under the household's pages is `acts_on_no_collection`, with a case for each in `spec/requests/drawn_for_spec.rb` (decision 7: they are unchecked, and checked they would refuse their own forms); spec 122's specs are changed only where a shared account made by a join changes a count or a line; and `PARALLEL_TEST_PROCESSORS=2 bin/ci fast` passes. Modify: `app/models/household/leaving.rb`, `app/models/user.rb`, `app/controllers/application_controller.rb`, `app/views/layouts/application.html.erb`, `app/controllers/households/memberships_controller.rb`, the leave and remove confirmation views spec 122 added under `app/views/households/`. Create: `app/controllers/concerns/working_collection_notice.rb`, `spec/requests/household_departures_spec.rb`.

**Interfaces:**
- Consumes: `Household::Leaving#leave_household_collection(user:, household:)` (spec 122, private and empty, the named place), `Session#shared_collection`, `Account#holdings`, and T6's `User#discard_working_state_in(account)` (if Q6 is ruled "shared", T6 is dropped and there is nothing to discard).
- Produces:
  - `leave_household_collection` discards the departed user's working state in the household collection
  - `WorkingCollectionNotice`, shaped as spec 122's `HouseholdRemovalNotice`: a session whose flag is set and no longer resolves shows "You're now in your collection." once, on a page with a status line, claimed by one conditional update of the flag (not on a prefetch, frame or scanner)
  - the leaver's notice and the two confirmations' sentences (spec 113 decision 8)

**Test cases:** AC-9.1, AC-9.4, AC-9.5, AC-9.6 and the departure half of AC-3.7, one example each as the spec writes them, plus `a join or a new household collection before the next page drops the sentence`.

**If spec 122 has not merged when T13 is done:** nothing here is built; spec 122, merging second, takes these rules. Record it in the spec's changelog (a PATCH naming the handover), in `verification.md` and in the pull request body.

**Implements:** FR-1 | **Satisfies:** AC-9.1, AC-9.4, AC-9.5, AC-9.6, AC-3.7 (departure half)
**Depends on:** T6, T10
**Wave:** 7

### Task T13: Documents

**Files:** `docs/architecture/tenancy-and-accounts.md`, `data-portability.md`, `collection-and-lots.md`, `scanner.md`, `release-and-deploy.md`, `.claude/rules/multi-tenancy.md`, `docs/design-system/components/CollectionSwitch.md` and `HouseholdPage.md` (what is now built), `CLAUDE.md` (Project Status, Row-level tenancy), `docs/releasing.md` (upgrade note: the migrations, and that working-state rows an old container writes between a migration and the switch of containers carry no member and are never read again), comments that became false (`config/routes.rb`, `households_controller.rb`, `join_answers.rb`, `account.rb`)

**Interfaces:** none; the documents describe the signatures of T1 to T12.

**Test cases:** `bin/ci checks` passes (YARD, comment ratchet, old-name check, licences).

**Implements:** FR-3, FR-4 | **Satisfies:** the spec's "Area docs this changes"
**Depends on:** all above
**Wave:** 7

## Wave 8: Integration Verification

**Implements:** All FRs | **Satisfies:** AC-1.1 to AC-7.4, AC-9.2, AC-9.3, and AC-9.1/9.4/9.5/9.6 if T14 ran (AC-8.x is spec 127's)
**Depends on:** All earlier waves
**Wave:** 8

- `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then the feature's system specs by file. Expected: `0 failures`.
- Check every acceptance criterion against evidence into `verification.md`.
- Merge `origin/main` before the push (it brings the coordinator's fix for the spec 116 example that times out on slow runners; do not patch that example here).
- The full `bin/ci` runs in the push hook, after the rulings and a slot.
