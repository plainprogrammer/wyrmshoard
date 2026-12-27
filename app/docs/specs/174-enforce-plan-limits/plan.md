# Implementation Plan: A Plan's Limits Are Enforced

**Goal:** A household past its plan's limits is told so, no way of adding takes it past the margin, a full household takes no one by code, and nothing else is restricted.
**Spec:** docs/specs/174-enforce-plan-limits/spec.md
**Decisions:** no ADR (spec decision 16)
**Created:** 2026-12-27

All paths are relative to `app/`. "The spec" is `spec.md` beside this file; its sentences are copied here verbatim and are the text to assert.

## Global Constraints

- Ruby 4.0.10, Rails 8.1.4, SQLite. No new gem, route or parameter.
- "Ask `Hosted.on?` first, loading nothing when it is off" (FR-1). With hosted mode off no page or write makes a query it did not make before, and no count is stored (AC-6.3).
- "Read the stored count to admit or refuse" is a Must-not (FR-1). Counts that judge are read inside the write, past the query cache.
- Core code names no collectible type.
- A refusal leaves the collection exactly as it was (FR-2). No refusal offers anything for sale or names a price or a paid plan.
- Never touch a household's `updated_at` for the count (FR-3).
- Sentences (decision 14): "You have" / "you would have" while households don't show (`Current.households_show?` false), "The household has" / "the household would have" while they show. Numbers are delimited (`number_with_delimiter`).
- Public methods under `app/models/`, `app/helpers/`, `app/*/concerns/`, `lib/` and `spec/support/` carry a YARD summary (`.claude/rules/code-documentation.md`).
- Specs: explicit `type:`, `:aggregate_failures` for several expectations, hosted mode only through the `:hosted` tag or `in_both_hosted_modes`. One test run at a time in the worktree.
- Tests run with `bin/rspec <files>`; the gate is `bin/ci` (needs a suite slot from the coordinator). Expected: 0 failures.
- Permission prompts to avoid: `bin/rails console`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, `bin/rails runner` against production, `bundle add`/`update`, `bin/importmap pin`/`unpin`, `sqlite3`, `RAILS_ENV=production`, `curl`/`wget` that sends data, any `kamal` command, edits to `Dockerfile`, `config/deploy*.yml`, `.github/workflows/`, `.claude/settings*.json`, anything that skips or moves git hooks.
- Never read or edit `config/master.key`, `config/credentials/*.key`, `.kamal/secrets*`, `.env*`, `storage/`, `tmp/local_secret.txt`, any `*.sqlite3`, `*.pem`, `*.key`, or the root `deploy/`.
- Commits: Conventional Commits per `docs/git-convention.md`, one per task, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call. No push, no rebase.

## Review Focus

1. **The gate judged on a stale or cached read.** Two adds at once must not both pass. Pinned in T1: test case "admits one of two different new printings added at once at 549".
2. **A nested transaction losing the refusal's rollback.** A refused number-entry line or scan must leave no list or sitting; a refused Got it must leave the earlier Got it usable. Pinned in T3: test cases "opens no list for a refused first line", "opens no sitting for a refused first scan" and "leaves an earlier Got it undoable".
3. **Import's count after the file.** Removals must be subtracted and another member's printings kept. Pinned in T4: test case "applies a file that removes 100 printings and adds 10 to a household at 600".
4. **A query on a self-hosted instance.** Pinned in T8: test case "runs no query that names households on an add or a page with hosted mode off".
5. **The stored count left wrong after a write.** Pinned in T2: test case "stores the count that the database holds after every way of adding and removing".

## Wave 0: Contracts and Stubs

Wave 0 is the only place fenced code is allowed: real interface stubs and failing contract tests that every later wave builds against.

### Task T0: Migration, margin and the two new contracts

**Implements:** FR-1
**Files:**
- Create: `db/migrate/20261227120000_add_entry_counts.rb`, `app/models/household/entry_count.rb`, `app/models/household/entry_limit.rb`
- Modify: `app/models/household/plan.rb`, `db/schema.rb` (by running `bin/rails db:migrate`), `script/upgrade/seeds/next.rb`, `spec/migrations/create_households_and_memberships_spec.rb`, `spec/support/household_helpers.rb`
- Create: `spec/support/entry_limit_helpers.rb` (`fill_printings(account, n)`: n distinct new printings owned, by `insert_all`)
- Test: `spec/migrations/add_entry_counts_spec.rb`, `spec/models/household/plan_spec.rb`, `spec/models/household/entry_count_spec.rb`, `spec/models/household/entry_limit_spec.rb`

**Interfaces:**
- Consumes: `Household::Plan`, `Household#plan`, `Household#limits`, `Hosted.on?`, `Account#household_id`.
- Produces: the signatures in the stubs below.

**Test cases:**
- `adds both columns and reverses without losing a row` — Given households with members, codes and a bulk removal, when the migration goes down and up (as `spec/migrations/add_plan_key_to_households_spec.rb` does, `:backup, :committed`), then every row of `households`, `memberships`, `accounts`, `household_invitations` and `bulk_removals` is as before and both columns are nullable integers with no default. A second `up` changes nothing.
- `gives Free a margin of 50 and a ceiling of 550, and no ceiling to a plan without a limit` — `Household::Plan.find("free").limits.margin == 50`, `.ceiling == 550`; `find("family").limits` has `margin` nil and `ceiling` nil; `UNLIMITED.ceiling` nil.
- Existing specs: append `2026_12_27_120000` to `versions` in `create_households_and_memberships_spec.rb`, with its comment, add `entry_count` to the expected `households` columns (line 75), and reset `BulkRemoval`'s columns in its `around`; `plan_spec.rb`'s `UNLIMITED.to_h` gains `margin: nil`.
- `join_household` keeps working in hosted examples once a full household takes no one (T6): when `Hosted.on?`, it puts the joined household on "family" with `update_columns` for the join and then puts its key back, so `updated_at` and the plan under test are as before. Examples that need a Free household of several set the plan after the join.
- `counts distinct printings across every account of the household` — Given a household of two with a shared account, the same printing in all three, one more in the member's own, quantity 7, two finishes, a wish and a proxy of other printings, then `live` is 2. Borrowed copies of a third printing make it 3 (still one when lent).
- `says whether a printing is held` — true for a printing any member holds, false for a wished or proxied one and for another household's.

**Depends on:** nothing
**Wave:** 0

```ruby
# db/migrate/20261227120000_add_entry_counts.rb
# Spec 174: a household's count of its different printings, kept for showing, and the count before a bulk removal, which
# its Undo is judged against. Both nullable: nothing means not counted. Going down is SQLite's DROP COLUMN, never Rails'
# `remove_column`, which would copy `households` and fire the cascade on every invitation code.
class AddEntryCounts < ActiveRecord::Migration[8.1]
  def up
    add_column :households, :entry_count, :integer, if_not_exists: true
    add_column :bulk_removals, :entries_before, :integer, if_not_exists: true
  end

  def down
    execute "ALTER TABLE households DROP COLUMN entry_count"
    execute "ALTER TABLE bulk_removals DROP COLUMN entries_before"
  end
end

# app/models/household/plan.rb — Limits becomes
  Limits = Data.define(:members, :entries, :margin, :ai_quota) do
    # The most different printings an addition may leave the household with; nil for no limit.
    #
    # @return [Integer, nil]
    def ceiling = entries && entries + margin
  end
# `initialize(key:, name:, members:, entries:, ai_quota:, margin: nil)`; only "free" passes `margin: 50`; UNLIMITED has margin: nil.

# app/models/household/entry_count.rb
class Household
  # How many different printings a household holds across all its accounts, quantities, wishes and proxies not counted
  # (spec 174 Terms), and the copy of that figure kept for showing (`households.entry_count`, decision 6).
  module EntryCount
    # The lots of every account of a household.
    def self.lots_of(household_id) = Lot.where(account_id: Account.where(household_id:).select(:id))

    # The count now, past the query cache. One query.
    def self.live(household_id) = ActiveRecord::Base.uncached { lots_of(household_id).distinct.count(:catalog_entry_id) }

    # Whether the household holds the printing now, past the query cache. One query.
    def self.holds?(household_id, catalog_entry_id) = ActiveRecord::Base.uncached { lots_of(household_id).exists?(catalog_entry_id:) }

    # T2: standing, refresh!, forget!, recount!, recount_all!
  end
end

# app/models/household/entry_limit.rb
class Household
  # The printing limit of a limited household, asked inside the write it judges (spec 174 FR-1).
  class EntryLimit
    # A refused addition. +count+ is the figure the refusal names: what is held now for an add, what would be held
    # afterwards for an import or an Undo. Not an `ActiveRecord::RecordInvalid`, which callers answer as the lot cap.
    class Reached < StandardError
      attr_reader :count, :limits, :plan_name

      def initialize(count:, limits:, plan_name:)
        @count, @limits, @plan_name = count, limits, plan_name
        super("over the plan's limit at #{count}")
      end
    end

    # nil with hosted mode off (loading nothing) and for a household with no printing limit.
    def self.for(account)
      raise NotImplementedError
    end

    def admit!(entry) = raise(NotImplementedError)
    def refused_import(removing:, adding:) = raise(NotImplementedError)
    def refused_undo(adding:, before:) = raise(NotImplementedError)
  end
end
```

The contract tests for `EntryLimit` are T1's, T4's and T5's cases; write `spec/models/household/entry_limit_spec.rb` with T1's cases now and see them fail. In `script/upgrade/seeds/next.rb` give Grace's household `entry_count: 0` beside `plan_key: "family"` and the seeded `BulkRemoval` `entries_before: 1`, each with a comment naming spec 174.

Run the new specs and confirm that the `EntryLimit` ones fail and the rest pass. Commit: `test(174): add contract tests, columns and margin`.

## Wave 1: The gate and the stored count

### Task T1: The gate, in `Lot.add!`

**Files:**
- Modify: `app/models/household/entry_limit.rb`, `app/models/lot.rb`
- Test: `spec/models/household/entry_limit_spec.rb`, `spec/models/household/entry_limit_racing_spec.rb`

**Interfaces:**
- Consumes: `Household::EntryCount.live`, `.holds?`; `Household#plan`; `Household::Plan::Limits#ceiling`.
- Produces: `Household::EntryLimit.for(account) → EntryLimit | nil` (only when `Hosted.on?`: one uncached `Household.joins(:accounts).find_by(accounts: { id: account.id })`, never `account.household_id`, which was loaded with the session and can predate a join or departure; nil when no household is found); `EntryLimit#admit!(entry) → nil`, raising `Reached` (with the live count) when the household does not hold `entry` and the live count is at least the ceiling. `Lot.add!` calls `Household::EntryLimit.for(account)&.admit!(entry)` inside its transaction, only when the lot it found is a new record.

**Test cases:**
- `admits a new printing at 500 and 549 and refuses it at 550 and 560` — `:hosted`, Free; `Lot.add!` at each count; a refusal raises `Reached` with `count` the live count and `plan_name` "Free" and writes no row. (Make counts with `insert_all` of distinct entries, not 550 calls of `add!`; a helper in `spec/support/entry_limit_helpers.rb`: `fill_printings(account, n)`.)
- `admits a held printing at any count` — same printing in another finish, condition, price or place, and a printing only another member's own collection holds, added to the shared account at 600.
- `never refuses a plan without a limit, a key the registry lacks, or with hosted mode off` — and with hosted mode off `add!` runs no statement naming `households`.
- `never reads the stored count` — `entry_count` set to 0 at a live 550 still refuses; set to 9999 at a live 10 still admits.
- `admits one of two different new printings added at once at 549` — `:hosted, :backup, :committed` in the racing spec (`:backup` brings `clear_instance!`, as `crossing_spec.rb` does): thread A, on its own connection (`ActiveRecord::Base.connection_pool.with_connection`), opens a transaction, calls `add!`, then signals and holds the transaction for a short while; only after that signal does thread B call `add!` for another printing. Exactly A's succeeds, B raises `Reached` (not a busy error), the count is 550. The spec must fail if the gate is moved outside the transaction.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-2.7, AC-2.8, AC-2.13
**Depends on:** Wave 0
**Wave:** 1

## Wave 2: The stored count

### Task T2: The stored count, its upkeep and `households:recount`

**Files:**
- Modify: `app/models/household/entry_count.rb`, `app/models/household.rb` (`admit!`), `app/models/user.rb` (`remove_an_empty_household`), `app/controllers/application_controller.rb`
- Create: `app/controllers/concerns/keeps_entry_count.rb`, `lib/tasks/households.rake`
- Test: `spec/models/household/entry_count_spec.rb`, `spec/requests/entry_count_spec.rb`, `spec/tasks/households_rake_spec.rb` (as `spec/tasks/catalog_rake_spec.rb` does)

**Interfaces:**
- Consumes: T0's `EntryCount`.
- Produces, all on `Household::EntryCount`:
  - `Standing = Data.define(:count, :limits, :plan_name)`
  - `standing(household_id) → Standing | nil` — callers ask `Hosted.on?` first. One read of `plan_key` and `entry_count`; nil for an unlimited plan; when the stored count is nil it runs one `UPDATE … SET entry_count = (count) WHERE id = ? AND entry_count IS NULL` and reads again (spec decision 6). A busy database (`ActiveRecord::StatementTimeout` or `SQLite3::BusyException`) skips the store, logs, and returns the live count. A household that is gone gives nil.
  - `refresh!(household_id) → void` — one read giving `plan_key`, `entry_count` and, for a limited plan key only (`CASE WHEN plan_key IN (…)`), the live count. Limited and different: one `UPDATE households SET entry_count = (count subquery) WHERE id = ?`, which counts and writes together. Not limited and stored: one update to NULL. `ActiveRecord::ActiveRecordError` and `SQLite3::BusyException` are logged and swallowed, so a committed write is never answered 500.
  - `forget!(*household_ids) → void` — nothing with hosted mode off.
  - `recount!(household_id) → void`, `recount_all! → Integer` — one household per statement.
  - All writes are `update_all` with SQL strings, so `updated_at` is untouched.
- `KeepsEntryCount`: `after_action` for every request that is not GET or HEAD, when `Hosted.on?`, the controller `acts_on_collection?`, and `Current.session` and `Current.account` are present: `refresh!(Current.account.household_id)`. Included in `ApplicationController` after `DrawnForCollection`.
- `bin/rails households:recount` prints "Recounted N households.".

**Test cases:**
- `stores the count that the database holds after every way of adding and removing` — `:hosted` request spec: after each of add a copy, quick add, number entry, a lot's removal, a bulk removal, its Undo and an import apply, the household's `entry_count` equals `EntryCount.live`.
- `forgets the count of an unlimited household after its write` and `writes nothing when the count is unchanged` (`write_statements_to("households")` is empty).
- `forgets both households' counts on a join, a leave, a removal and a deleted user` — `:hosted`; with hosted off none of them writes the column.
- `counts and stores on first read, only while nothing is stored` — and leaves `updated_at` as it was.
- `skips the write on a busy database and logs it` — stub `Household.where(...).update_all` to raise `ActiveRecord::StatementTimeout` through a small seam, not Active Record internals; the request still succeeds.
- `recounts every household and says how many` — wrong stored counts and a nil one; output "Recounted 2 households."; `updated_at` unchanged; no other column changes.

**Implements:** FR-3 | **Satisfies:** AC-5.1, AC-5.3, AC-6.3
**Depends on:** T1
**Wave:** 2

## Wave 3: Each way of adding answers

### Task T3: The sentences and the six adds

**Files:**
- Create: `app/helpers/entry_limit_helper.rb`
- Modify: `app/controllers/lots_controller.rb`, `app/controllers/catalog/quick_adds_controller.rb`, `app/controllers/collections/number_entries/lines_controller.rb`, `app/controllers/scanner/sittings/entries_controller.rb`, `app/models/scanner/sitting.rb` (comment on `add!` only), `app/controllers/wishes/acquisitions_controller.rb`, `app/controllers/decks/proxies/copies_controller.rb`, `app/controllers/application_controller.rb`
- Test: `spec/requests/entry_limit_adds_spec.rb`, `spec/requests/entry_limit_ways_spec.rb`, `spec/helpers/entry_limit_helper_spec.rb`

**Interfaces:**
- Consumes: `Household::EntryLimit::Reached` (`count`, `limits`, `plan_name`), `Lot.add!`.
- Produces:
  - `EntryLimitHelper#entry_limit_refusal(reached) → String`: "Nothing was added. You have N different printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan."
  - `#entry_limit_import_refusal(reached) → String`: "This file can't be applied: you would have N different printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan."
  - `#entry_limit_undo_refusal(reached) → String`: "Nothing restored. You would have N different printings, and the Free plan takes no new one past 550."
  - `ApplicationController`: `rescue_from Household::EntryLimit::Reached` → `redirect_back_or_to(collection_path, allow_other_host: false, alert: helpers.entry_limit_refusal(error), status: :see_other)`.

Where each says it (422 everywhere): Add a copy, Got it and Add a new copy put it in the form's `quantity` errors (`@form.errors.add(:quantity, …)`), Got it with `shown: write.seen`, Add a new copy with `@shown_quantity` from the reloaded proxy; the quick add answers as its cap refusal does (turbo stream into `status`, else the card page with `flash.now[:alert]`); the scanner through `refuse`; number entry through `flash.now[:alert]` and `render_page`. No model rescues the error: every transaction rolls back.

**Test cases:**

All `:hosted` on Free unless said, household counts made with `fill_printings`.

- For each of the six, `adds a new printing at 549 and refuses it at 550 with 422 and the sentence`, and `adds a held printing at 600`; plus `adds at 500` in one shared example. A refusal writes nothing to `lots`, `number_entries`, `number_entry_lines`, `scanner_sittings`, `wishes`, `wish_acquisitions`, `deck_proxies`.
- `draws the add form again with what was typed`; `draws the card page with the sentence without scripting`; `keeps the scanner's selection open with the sentence`; `answers a replayed reading as before at 600`; `opens no sitting for a refused first scan`; `opens no list for a refused first line`; `never refuses a wishlist line`; `leaves the wish as it was`; `leaves an earlier Got it undoable`; `keeps the proxy's count`.
- `leaves the stored count equal to the live one after every way` — driven from the same table as the ways above, plus the scanner's and number entry's undo and Got it's undo (AC-5.1).
- `says the household has when households show` (household of two, on Free by `update!(plan_key: "free")`).
- `refuses nothing with hosted mode off` for each of the six at 600 on stored key "free" (`hosted: false`).
- `entry_limit_ways_spec`: a guard listing the files of `app/` that call `Lot.add!(` (`lots_controller`, `quick_adds_controller`, `number_entry`, `wish/got_it`, `scanner/sitting`, `deck/proxy/add_copy`, `bulk_removal`), failing on a new caller with a message that says to add its refusal and its row; and `answers a refusal no way handled with the page it came from`, driven through an anonymous controller spec or a request whose own rescue is absent.

**Implements:** FR-2 | **Satisfies:** AC-2.1 to AC-2.7, AC-2.13, AC-5.1, AC-6.1
**Depends on:** T1, T2
**Wave:** 3

## Wave 4: The import

### Task T4: The import's verdict

**Files:**
- Modify: `app/models/household/entry_limit.rb` (`refused_import`), `app/models/collection_import.rb`, `app/models/collection_import/apply.rb`, `app/controllers/collections/imports_controller.rb`, `app/controllers/collections/import_previews_controller.rb`, `app/views/collections/import_previews/show.html.erb`, `docs/design-system/components/ImportPreview.md`
- Test: `spec/requests/entry_limit_import_spec.rb`, `spec/models/household/entry_limit_spec.rb`

**Interfaces:**
- Consumes: `EntryLimit.for`, `EntryCount.lots_of`, `entry_limit_import_refusal`.
- Produces: `EntryLimit#refused_import(removing: Array<lot id>, adding: Array<entry id>) → Reached | nil` — one read, `lots_of(household).pluck(:id, :catalog_entry_id)`; refused only when `adding` has a printing the household does not hold now **and** the distinct printings afterwards (kept lots' plus `adding`) exceed the ceiling. `CollectionImport#entry_limit_refusal(plan = self.plan) → Reached | nil` (passes `plan.removed_lots.map(&:id)` and the added rows' `entry_id`). `Apply::Result` gains `over_limit` (nil unless given: an `initialize` with that default, and the private `result` helper takes the keyword) and the outcome `:over_limit`, judged after `:nothing_to_change` and before the stale and unconfirmed checks; it removes the stored upload.

The preview answers 200, stores no upload, shows the sentence as an alert in place of "This file can be applied…" and no Apply; apply's `:over_limit` is a new `when` in `respond_to_result` that calls `render_preview(result.import, nil, :unprocessable_content)`, never `preview`, which would say the sentence twice. The page's `@over_limit` holds the `Reached`.

**Test cases:**
- `previews a file that would reach 560 with the sentence, no Apply and no stored upload` (AC-2.9), and the rest of the preview as before.
- `refuses an apply whose household grew since the preview` — 422, no row applied, currency and places unchanged, upload gone (AC-2.10).
- `applies a file that reaches exactly 550`; `applies a file adding no new printing at 600`; `applies a file that removes 100 printings and adds 10 to a household at 600`; `refuses a file that removes ten and adds ten new ones at 600` (AC-2.11).
- `counts every account of the household for an import into the household collection` — a printing another member holds is not new, and their printings stay in the total (AC-2.12).
- `previews and applies as before with hosted mode off and on a plan without a limit`, with no query naming `households` when off.

**Implements:** FR-2 | **Satisfies:** AC-2.9 to AC-2.12
**Depends on:** T3
**Wave:** 4

## Wave 5: Undo, members and the banner

### Task T5: Undo of a bulk removal, and nothing else restricted

**Files:**
- Modify: `app/models/household/entry_limit.rb` (`refused_undo`), `app/models/bulk_removal.rb`, `app/controllers/collections/bulk_removals/undos_controller.rb`
- Test: `spec/requests/entry_limit_undo_spec.rb`, `spec/requests/entry_limit_unrestricted_spec.rb`

**Interfaces:**
- Consumes: `EntryLimit.for`, `EntryCount.live`, `entry_limit_undo_refusal`.
- Produces: `EntryLimit#refused_undo(adding: Array<entry id>, before: Integer | nil) → Reached | nil` — nil when `before` is nil (no query); one read of the held printing ids; refused when the union's size exceeds both twice the ceiling and `before`. `BulkRemoval.remove!` records `entries_before: EntryCount.live(household)` inside its transaction, before destroying, when `Hosted.on?` (any plan). `undo!` raises the `Reached` before writing anything; the controller answers with `refuse(entry_limit_undo_refusal(error))`.

**Test cases:**

All `:hosted`.

- `restores every lot when the household was within its ceiling, whatever was added since` (AC-3.6); `restores to exactly 1,100` (AC-3.7); `refuses at 1,101 with 422, the sentence and nothing changed, and keeps the record` (AC-3.8); `restores a household that held 3,000, and refuses 3,001` (AC-3.9). Use `insert_all` helpers; keep these fast.
- `records the count before the removal on any plan, and none with hosted mode off`; `guards no Undo whose record has no count`.
- `entry_limit_unrestricted_spec`, Free at 600: edit a lot's quantity, finish, condition, price and location; Move copies; bulk move and bulk condition; a lot, a selection and a deck moved to the household and back; borrow, return, mark returned; create a deck, change its format, add free copies and a proxy, swap a proxy for an owned copy, check and remove it; remove a lot and a selection, undo a number-entry line, a scanner entry and a Got it; export holds everything and the words "plan" and "limit" are not in it (AC-3.1 to AC-3.5). Each asserts success, not only the absence of the sentence.

**Implements:** FR-2 | **Satisfies:** AC-3.1 to AC-3.9
**Depends on:** T4
**Wave:** 5

### Task T6: A full household takes no one

**Files:**
- Modify: `app/models/household.rb` (`full?`), `app/models/household/joining.rb`, `app/controllers/concerns/join_answers.rb`, `app/controllers/concerns/shows_household.rb`, `app/controllers/households/invitations_controller.rb`, `app/views/households/_invitation.html.erb`, `app/views/households/show.html.erb`, `app/helpers/households_helper.rb`, `docs/design-system/components/HouseholdPage.md`, `spec/requests/admin/users_plans_spec.rb`
- Test: `spec/requests/entry_limit_members_spec.rb`, `spec/models/household/joining_spec.rb`, `spec/models/household/plan_reading_spec.rb`

**Interfaces:**
- Consumes: `Household#limits`, `Household#plan`.
- Produces: `Household#full?(members = nil) → Boolean` — false with no query when there is no member limit; else `(members || memberships.count) >= limits.members`. `Joining#check`/`join!` also return `:full`, judged after `:own_household`. `JoinAnswers::CODE_ERRORS[:full] = "That household is full. Ask its manager."`. `HouseholdsHelper#full_household_sentence(plan) → String`: "The Free plan allows 1 member, so nobody can join. Ask whoever runs this site for a larger plan." ("6 members" for Family). The partial gains `full_plan:` (nil when not full).

**Test cases:**

All `:hosted` unless said.

- `shows the sentence in place of the create button, and answers a send of it 303 with that alert and no code` (AC-4.1); the lead "Create a code and pass it on yourself." goes too.
- `refuses a join at both steps with 422 under the field, changing neither household and keeping the code` (AC-4.2); `refuses a confirmation of a household that filled meanwhile` (AC-4.3); a refused join counts toward the attempt limit like any step.
- `shows a live code and Withdraw beside the sentence` (AC-4.4); `removes nobody from a household over its limit` (AC-4.5); `joins as before when there is room, whatever the printing counts` (AC-4.6); `lets a member leave, a manager remove and an admin delete as before` (AC-4.7).
- `says That code is for your own household. before it says full`.
- Existing specs: `joining_spec.rb`'s "takes an eighth member" (line 314) becomes `hosted: false` with a hosted refusal beside it; in `users_plans_spec.rb` the join by a real request (`join_and_rename_with_a_plan`) needs an owner on Family, so that example's `every_key` expectation changes. Then run every spec that both is `:hosted` and joins: `users_plans_spec.rb`, `users_plan_column_spec.rb`, `drawn_for_forms_spec.rb`, `spec/system/admin_users_plans_spec.rb` (targeted files need no suite slot).
- `joins and draws the household page as before with hosted mode off` (AC-6.2).

**Implements:** FR-4 | **Satisfies:** AC-4.1 to AC-4.7, AC-6.2
**Depends on:** Wave 0
**Wave:** 5

### Task T7: The banner

**Files:**
- Modify: `app/helpers/entry_limit_helper.rb`, `app/views/layouts/application.html.erb`, `docs/design-system/components/StatusMessage.md`
- Test: `spec/requests/entry_limit_banner_spec.rb`, `spec/system/entry_limit_banner_spec.rb`

**Interfaces:**
- Consumes: `EntryCount.standing`, `ApplicationHelper#collection_page?`, `Current.account.household_id`, `Current.households_show?`.
- Produces: `EntryLimitHelper#entry_limit_notice → String | nil` — nil unless `Hosted.on?` (asked first), `collection_page?`, not `content_for?(:focused)`, and the standing's count is past `limits.entries`. Below the ceiling: "You have N different printings. The Free plan includes 500 and takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan." At or past it: "You have N different printings. The Free plan includes 500, so no new printing can be added. Everything already here can still be viewed, edited, moved and exported. Remove some, or ask whoever runs this site for a larger plan."

The layout draws it after the collection switch and before `#status`, as an inline notice outside the live region: `<div class="c-status"><p id="entry_limit" class="c-status__message c-status__message--alert">…</p></div>`. No new CSS; the design system's StatusMessage doc names this use.

**Test cases:**
- `shows the first sentence at 501 and 549 and the second at 550 and 600` on the collection, card search, card page, decks, places, wishlist, number entry, import and More (AC-1.1, AC-1.2).
- `says The household has in both collections when households show` (AC-1.3).
- `shows none at 500, for a plan without a limit at 600, or to a visitor` (AC-1.4); `shows none on an admin page, the household page, the licences page or a scanner page` (AC-1.5); `goes once removals bring the count to 500` (AC-1.6); `shows none with hosted mode off` (AC-6.1).
- `shows each household's count as it is now on its next page` — after a join, a leave, a removal, a deleted user, and a set plan followed by a write (AC-5.2).
- `reads no lot for the banner when the count is stored` (AC-5.4): the statements of a page with a stored count include none that counts `lots` for the household.
- System spec `:hosted`: with `entry_count: 123_456` and one lot, at 360px and 375px (`open_in_viewport_frame`), in both themes (`data-theme`), the page fits sideways and the whole sentence is visible (AC-1.7).

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.1 to AC-1.7, AC-5.2, AC-5.4
**Depends on:** T2, T3
**Wave:** 5

## Wave 6: Budget, wording and docs

### Task T8: Query budget, wording checks and docs

**Files:**
- Create: `spec/requests/entry_limit_queries_spec.rb`
- Modify: `spec/requests/household_result_lines_spec.rb`, `spec/requests/household_wording_spec.rb`, `docs/architecture/tenancy-and-accounts.md`, `docs/architecture/collection-and-lots.md`, `docs/architecture/data-portability.md`, `docs/architecture/scanner.md`, `.claude/rules/multi-tenancy.md`, `README.md` ("Hosted mode"), `CLAUDE.md` (the Project Status phrase "with nothing enforced yet"), `docs/specs/README.md`

**Interfaces:**
- Consumes: everything above.
- Produces: nothing new.

**Test cases:**
- `runs no query that names households on an add or a page with hosted mode off` (AC-6.3), and stores no count.
- `stays within the spec's budget` — the extra statements of a page and of an add, hosted and limited, against the same request hosted off, match the Performance table (at most). Record the measured figures in the spec's `verification.md`.
- The result-line spec gains the hosted refusals said in the household collection; the wording sweep gains one hosted, limited, over-limit state, so the banner's and refusals' sentences are judged.

Docs: the area docs state the current rules with "(spec 174 AC-…)" inline and add #394 to their Sources; `tenancy-and-accounts.md` loses "There is no member limit, with hosted mode on or off" and gains the household count in its list of cross-account reads; keep edits to `CLAUDE.md` and the specs README small and local; `.claude/rules/multi-tenancy.md` says the count is read across a household's accounts, a count and a yes or no, nothing of a lot.

**Implements:** FR-1, FR-3 | **Satisfies:** AC-6.3
**Depends on:** T2, T4, T5, T6, T7
**Wave:** 6

## Wave 7: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 7

- `bin/ci checks`, then `bin/ci` with a suite slot from the coordinator; 0 failures.
- Every acceptance criterion checked against evidence, in `verification.md`, with the measured query counts.
- Screenshots of the banner and a refusal at phone and wide widths in both themes, made-up data only.
- Commit: `docs(174): record verification`.
