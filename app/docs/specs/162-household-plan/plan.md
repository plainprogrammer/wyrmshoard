# Implementation Plan: A Household Has a Plan

**Goal:** Every household stores a plan key, a registry says what each plan allows, and in hosted mode an admin sets a household's plan.
**Spec:** docs/specs/162-household-plan/spec.md
**Decisions:** none new (spec decision 11); [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md), [ADR 0038](../../adr/0038-one-write-may-cross-between-two-collections.md) (the stamp's shape)
**Created:** 2026-12-26

**Blocking review finding, closed:** the ruled names Collector and Collector Plus fail `script/old_name/check.rb`, which forbids the app's old name; spec decision 12 (P9) closes it with two pattern exclusions for the plan names only (task T1).

## Global Constraints

- Every command runs from `app/`. One test run at a time in this worktree. Targeted specs: `bin/rspec <files>`; checks: `bin/ci checks` (expected: every step passes). A full `bin/ci` needs a system-suite slot from the coordinator.
- Hosted mode is asked only through `Hosted.on?`, at run time: never in a class body, initializer or at route-draw time. Specs use `:hosted`, `hosted: false` or `in_both_hosted_modes` and never set the configuration key; the two examples that compare both modes in one example stub `Hosted.on?` (T1, AC-3.4; T3, AC-1.11).
- The capitalised words `Collector` and `Collector Plus` appear only in `app/models/household/plan.rb` and `spec/models/household/plan_spec.rb`. Everywhere else under `app/` (comments, other specs' names and examples, `CLAUDE.md`, CSS) say the key (`collector`, `collector_plus`) or read `Household::Plan.find("collector").name`. In the two excused files they appear only as double-quoted literals, `"Collector"` and `"Collector Plus"`: no `%w[]`, no single quotes, and no bare name in a comment, YARD line or example description.
- Registry: keys `free`, `collector`, `family`, `collector_plus`, `family_plus`; members 1, 1, 6, 1, 6; entries 500 then `nil` ×4; AI quota 0, 0, 0, `nil`, `nil`. No price.
- Nothing is refused, warned about or counted (#394). No page a collector sees names a plan.
- An admin sees no collection contents. A request names a user, never a household id.
- Admin copy, verbatim: "Change plan…", "Change plan", "Plan", "Unknown", "Unknown plan", "Choose a plan.", "Changed <household> to the <Name> plan.", "That household changed after the page was opened, so nothing was changed.", "The stored plan isn't one this version knows, so this household has no limits."
- Every new or changed public class and method has a YARD summary (`bin/ci checks`, comment ratchet).
- Never edit a released migration. Never run `db:rollback`, `db:migrate:down`, `rails console` or `sqlite3`.
- Test-first: write the named examples, see them fail for the stated reason, then implement. One commit per task, `<type>(162): …`, ending with `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The down migration must not rebuild `households`.** The SQLite adapter's `remove_column` copies the table and drops the old one, and inside the migration's transaction foreign keys stay enforced, so `household_invitations` rows are cascade-deleted. Pinned in T0: "adds free to every household and reverses without losing a row".
2. **A save lands on another household.** The user moved between the page and the save. Pinned in T2: "changes nothing when the user has since left the household".
3. **Hosted surface leaks with the mode off.** A route, column or menu item shows on a self-hosted instance. Pinned in T2 "answers 404 with hosted mode off" and T3 "shows no plan with hosted mode off".
4. **An unknown stored key blocks unrelated saves or crashes a page.** Pinned in T1: "lets a household with an unknown key be renamed".
5. **The old-name check.** A plan name outside the two excused files fails the pre-push gate. Pinned in T1: `ruby script/old_name/check.rb` passes (step of the task).

## Wave 0: Contracts and Stubs

### Task T0: The `households.plan_key` column

**Implements:** FR-2 | **Satisfies:** AC-3.1
**Files:**
- Create: `db/migrate/20261226130000_add_plan_key_to_households.rb`
- Create: `spec/migrations/add_plan_key_to_households_spec.rb`
- Modify: `db/schema.rb` (by `bin/rails db:migrate`; the diff is the column and the version only)
- Modify: `spec/migrations/create_households_and_memberships_spec.rb`, which this column would otherwise break, and which would then leave the test database without it: append `2026_12_26_130000` to `versions` (and say in its comment that the plan column comes down with the table it is on), add `plan_key` to the end of the expected `households` column names, and add `Household.reset_column_information` beside `Account.reset_column_information` in the `around`
- Modify: `script/upgrade/seeds/next.rb` (after Grace's invitation: `grace.membership.household.update!(plan_key: "family")`, with a comment that it makes the next release's upgrade proof carry the column)

**Interfaces:**
- Consumes: nothing.
- Produces: `households.plan_key` string, `null: false`, `default: "free"`; no index, no check constraint.

**Test cases:**
- "adds free to every household and reverses without losing a row": Given two households, one of two members with its household collection and a live invitation code, When the Migrator goes down and up, Then down removes only the column and every row of `households`, `memberships`, `accounts` and `household_invitations` is unchanged; up gives each household `free`.
- "runs again with nothing left to do": `described_class.new.migrate(:up)` on a migrated database raises nothing.

**Depends on:** nothing
**Wave:** 0

The migration. Up is SQLite's in-place `ADD COLUMN`: the adapter only rebuilds for a primary key, or for `null: false` with no default. Down is SQLite's own `DROP COLUMN`, never `remove_column`, which rebuilds the table.

```ruby
# The plan a household is on (spec 162, #393): a key of `Household::Plan`, "free" until the operator of a hosted instance
# sets another. Additive: no existing value changes, and a self-hosted instance never reads it. No check constraint, so a
# new plan needs no migration.
#
# Going down is SQLite's own DROP COLUMN and never Rails' `remove_column`: that copies `households` to a new table and drops
# the old one, and inside the migration's transaction, where foreign keys stay enforced, the drop runs `ON DELETE CASCADE`
# and deletes every invitation code.
class AddPlanKeyToHouseholds < ActiveRecord::Migration[8.1]
  def up
    add_column :households, :plan_key, :string, null: false, default: "free", if_not_exists: true
  end

  def down
    execute "ALTER TABLE households DROP COLUMN plan_key"
  end
end
```

The migration spec, in the shape of `spec/migrations/add_removed_from_household_to_users_spec.rb`:

```ruby
require "rails_helper"
require Rails.root.join("db/migrate/20261226130000_add_plan_key_to_households")

# Spec 162 AC-3.1: the migration adds one column to `households` and reverses without copying the table, which inside the
# migration's transaction would delete every invitation code through its cascade. The examples commit their rows.
RSpec.describe AddPlanKeyToHouseholds, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.column_exists?(:households, :plan_key)
    Household.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_26_130000).tap { Household.reset_column_information }

  def up = context.run(:up, 2026_12_26_130000).tap { Household.reset_column_information }

  def rows
    %w[households memberships accounts household_invitations].to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a.map { it.except("plan_key") } ]
    end
  end

  it "adds free to every household and reverses without losing a row", :aggregate_failures do
    owner = create(:user)
    join_household(create(:user), of: owner)
    Household::Invitation.create_or_keep!(owner.membership.reload.household)
    create(:user)
    before = rows
    expect(before.transform_values(&:size)).to eq("households" => 2, "memberships" => 3, "accounts" => 4, "household_invitations" => 1)

    down
    expect(connection.column_exists?(:households, :plan_key)).to be(false)
    expect(rows).to eq(before)

    up
    expect(connection.columns(:households).find { it.name == "plan_key" }).to have_attributes(type: :string, null: false, default: "free")
    expect(connection.select_values("SELECT plan_key FROM households")).to eq(%w[free free])
    expect(rows).to eq(before)
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
```

Steps: write the spec, see it fail (no migration file); add the migration; `bin/rails db:migrate`; `bin/rspec spec/migrations spec/script/upgrade/seeds_spec.rb` passes. **Mutation check:** change `down` to `remove_column :households, :plan_key`, run the spec, see it fail on `household_invitations`, restore, and record the failure in `verification.md`. Commit: `feat(162): give every household a plan key`.

## Wave 1: The registry and the reading

### Task T1: `Household::Plan` and a household's plan and limits

**Files:**
- Create: `app/models/household/plan.rb`, `spec/models/household/plan_spec.rb`, `spec/models/household/plan_reading_spec.rb`
- Modify: `app/models/household.rb`, `script/old_name/check.rb`

**Interfaces:**
- Consumes: `households.plan_key` (T0), `Hosted.on?`.
- Produces:
  - `Household::Plan` with readers `key` (String), `name` (String), `limits` (`Household::Plan::Limits`)
  - `Household::Plan::Limits = Data.define(:members, :entries, :ai_quota)` (Integer or nil each)
  - `Household::Plan::UNLIMITED` (`Limits` of three nils), `Household::Plan::ALL` (frozen Array of the five, in order)
  - `Household::Plan.find(key) -> Household::Plan | nil` (exact string match; nil for anything else)
  - `Household#plan -> Household::Plan | nil` (nil when `Hosted.on?` is false or the key is unknown)
  - `Household#limits -> Household::Plan::Limits` (`UNLIMITED` whenever `plan` is nil)
  - validation: `plan_key` must be a registry key **only when it changes** (`if: :plan_key_changed?`)
- `script/old_name/check.rb` gains two `Exclusion` rows, `path: "app/models/household/plan.rb"` and `path: "spec/models/household/plan_spec.rb"`, each `pattern: /"Collector(?: Plus)?"/`, `reason: "a plan's name (spec 162 decision 12)"`. Never a nil pattern.

**Test cases:**
- "lists the five plans in order with their limits" (AC-2.1): Given the registry, Then keys, names and the three limits per plan equal the Global Constraints table, names written as literals here.
- "finds a plan by its exact key": `find("family").key == "family"`; `find("Family")`, `find(" family")`, `find("")`, `find(nil)`, `find(["family"])` are nil.
- "answers the stored plan's limits when hosted" (AC-2.2, `:hosted`): default household is `free` with members 1, entries 500; after `plan_key: "family"`, members 6, entries nil.
- "is on no plan and unlimited when not hosted" (AC-2.3, `hosted: false`): for `free`, `family` and an unknown key stored with `update_column`, `plan` is nil and `limits` is `UNLIMITED`.
- "treats an unknown key as no plan" (AC-2.4, `:hosted`): stored "gold" via `update_column` → `plan` nil, `limits` UNLIMITED.
- "lets a household with an unknown key be renamed" (AC-2.4): `update(name: "New")` returns true and the key stays "gold".
- "refuses a change to a key the registry lacks" (AC-2.6): `update(plan_key: "gold")`, `update(plan_key: nil)` return false; the stored key is unchanged.
- "reads plan and limits with no query and no request" (AC-2.5, `:hosted`): on a loaded household `count_queries { household.plan; household.limits }` is 0 (WebMock blocks any request).
- "keeps the stored key across a switch of the mode" (AC-3.4): one example with `plan_key: "family"` and `allow(Hosted).to receive(:on?).and_return(true)`, then `false`, then `true`: Family's limits, `UNLIMITED`, Family's limits; `plan_key` and `updated_at` unchanged.

The reading's spec file describes a string with `type: :model` (as `spec/models/collection_import/round_trip_spec.rb` does), not `Household`, for `RSpec/SpecFilePathFormat`; so does T2's.

**Steps:** specs red (`uninitialized constant Household::Plan`), implement, then `git add` the new files (the old-name check reads tracked files, and an exclusion that matches none of them fails as stale), then `bin/rspec spec/models/household spec/models/household_spec.rb spec/script/old_name/check_spec.rb spec/hosted_reads_spec.rb` and `ruby script/old_name/check.rb`, both passing. Commit: `feat(162): add the plan registry`.

**Implements:** FR-1, FR-2 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5, AC-2.6, AC-3.4
**Depends on:** T0
**Wave:** 1

## Wave 2: The admin's plan page

### Task T2: Setting a plan

**Files:**
- Create: `app/controllers/admin/users/plans_controller.rb`, `app/views/admin/users/plans/edit.html.erb`, `spec/models/household/plan_change_spec.rb`, `spec/requests/admin/users_plans_spec.rb`
- Modify: `config/routes.rb`, `app/models/household.rb`, `app/helpers/households_helper.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/requests/drawn_for_spec.rb` (add `Admin::Users::PlansController` to the list of unchecked controllers, in sorted order), `spec/routing/routes_spec.rb` (the user administration routes) and `spec/requests/drawn_for_forms_spec.rb` (the plan page among the admin paths, in a `:hosted` example)

**Interfaces:**
- Consumes: T1's `Household#plan`, `Household::Plan.find`, `Household::Plan::ALL`; `HouseholdsHelper#members_list(members)`.
- Produces:
  - `Household#plan_stamp -> String`: hex HMAC-SHA256 of the id under `Rails.application.key_generator.generate_key("household/plan")`
  - `Household.set_plan_of(user, plan_key:, stamp:) -> Household | nil`: inside `ActiveRecord::Base.uncached { transaction }` reads `Membership.find_by(user_id: user.id)`; returns nil, writing nothing, when there is none or `stamp` is not a String equal (`secure_compare`) to that household's `plan_stamp`; else returns the household, with `errors[:plan_key] == ["Choose a plan."]` and nothing written when `Household::Plan.find(plan_key)` is nil (checked even when the key equals the stored one), else saved with `update(plan_key:)`
  - Routes, inside `resources :users` of the `admin` namespace, wrapped in `constraints(->(_request) { Hosted.on? }) do … end`: `resource :plan, only: %i[edit update], module: :users` (helpers `edit_admin_user_plan_path(user)`, `admin_user_plan_path(user)`)
  - `HouseholdsHelper#plan_limits_sentence(limits) -> String`: "1 member, 500 different catalog entries", "1 member, unlimited catalog entries", "up to 6 members, unlimited catalog entries" (numbers through `number_with_delimiter`)
- Controller: `include AdminOnly`; `before_action` sets `User.find(params[:user_id])`; `edit` sets `@household = @user.membership.household`; `update` calls `set_plan_of(@user, plan_key: params[:plan_key], stamp: params[:household_stamp])`: nil → 303 to `edit_admin_user_plan_path(@user)` with the stale alert; errors → render `:edit`, 422; else 303 to `admin_users_path` with the changed notice.
- View: `main.c-main.c-page.c-household`; `c-pagehead` with `h1` "Change plan" and a stats line "<household name> · <members_list>", members ordered by membership `created_at`, `id`; `form_with url: admin_user_plan_path(@user), method: :patch, class: "c-form"` holding hidden `household_stamp`; the unknown-key sentence when `@household.plan` is nil; `fieldset.c-choices.c-pick` with legend "Plan" (class `c-field__label`), one `label.c-check` per plan: `radio_button_tag :plan_key, plan.key, plan == @household.plan, required: true`, the name, then `span.is-muted` "· <limits sentence>"; the error wired as `app/views/deck_additions/new.html.erb` wires its radios: `aria-describedby: field_error_describedby("plan-error", messages)` and `c-field--invalid` on the fieldset, with `render "shared/field_errors", messages:, id: "plan-error"` inside it; "Save" (`c-btn c-btn--primary`) and "Cancel" (`c-btn c-btn--secondary`) to `admin_users_path`. `appbar` and `tabbar` with `section: nil`; title "Change plan · Wyrm's Hoard". No price, no AI quota, no count, place, deck, wish or card.
- CSS: a "Household plan (spec 162)" block in `additions.css`, before the reduced-motion block (which stays last): `.c-household .c-pick .is-muted { color:var(--ink-muted); }` and, under `@media (pointer: coarse)`, `.c-household .c-pick .c-check { min-height:var(--touch-floor); }` (design system: every touch target at least 44px).

**Test cases:** (request spec; `:hosted` unless said)
- "shows the household, its members and the five plans with the stored one chosen" (AC-1.3): Ada, Sam, Noor; from Sam's page: stats line "Ada's household · Ada, Sam and Noor", five radios in registry order with their limit sentences, `free` checked; `main` has no "$" and no "quota".
- "shows nothing a collection holds" (AC-1.10): household collection with a lot, a named place, a named deck and a wish: none of those names or counts in `main`.
- "sets the plan and says so" (AC-1.4): PATCH `family` with the page's stamp → redirect to users, flash "Changed Ada's household to the Family plan.", only `households.plan_key`/`updated_at` of that row changed (compare `attributes` of households, accounts, users, memberships, sessions' household rows before and after).
- "writes nothing when the plan is the one it had" (AC-1.5): same notice, `updated_at` unchanged.
- "refuses no plan or an unknown one" (AC-1.6): no `plan_key`, `""`, "gold", `["family"]` → 422 with "Choose a plan.", nothing written.
- "ignores ids and roles in the body" (AC-1.6): `user_id`, `household_id`, `account_id`, `role` naming another household change nothing but the path user's household.
- "changes nothing when the user has since left the household" (AC-1.7): take the stamp, `Household::Leaving.new(user: sam).leave!`, PATCH → 303 to Sam's plan page with the stale alert; both households' keys unchanged.
- "changes nothing without the page's stamp" (AC-1.7): missing, wrong and `Household::Crossing.stamp(shared)` values.
- "answers a manager who is not an admin with 404" (AC-1.8): GET and PATCH 404, key unchanged; "sends a visitor to sign in" (AC-1.8).
- "answers an id no user has with 404" (AC-1.9): unknown and deleted id, GET and PATCH.
- "shows an unknown stored key and stores a known one over it" (AC-1.13): stored "gold": the sentence, no radio checked; PATCH `collector` stores it.
- "answers 404 with hosted mode off" (AC-4.2, `hosted: false`): GET and PATCH by an admin → 404, nothing written.
- "takes a plan key from no other write" (AC-3.5): `plan_key: "family"` (top level and nested) sent with `PATCH household_path` (rename), `POST household_membership_path` (join), `POST registration_path` (sign-up, sign-up open), `POST admin_users_path` and `PATCH admin_user_path` → every household's key still `free`.
- "gives every new household Free" (AC-3.2, `in_both_hosted_modes`): sign-up, admin create, `User::Command.call`, a leave and a removal (`Household::Leaving`) → new households' `plan_key` is `free`; the household left keeps `family`.
- "takes the joined household's plan, and Free on leaving" (AC-3.3, `:hosted`): `set` family on the joiner-to-be and `collector_plus` on the owner's; after joining, `limits` are collector_plus's; after leaving, `free`.
- Model spec: `set_plan_of` returns nil for a stale stamp and for a user with no membership. "sets nothing for a user moved since the membership was read" (tagged `:backup, :committed`, in the shape of the `rename_by` examples in `spec/models/household_spec.rb`): inside `ActiveRecord::Base.cache`, read the membership, move it with `sqlite(instance_database) { it.execute("UPDATE memberships SET household_id = ? WHERE user_id = ?", …) }` (a write through Active Record would clear the cache and prove nothing), then call with the old stamp → nil.

**Steps:** specs red (routing error), implement, `bin/rspec spec/requests/admin spec/models/household spec/requests/drawn_for_spec.rb spec/requests/drawn_for_forms_spec.rb spec/routing spec/requests/households_reads_spec.rb spec/design_system_files_spec.rb spec/hosted_reads_spec.rb`. Commit: `feat(162): let an admin set a household's plan`.

**Implements:** FR-3, FR-2 | **Satisfies:** AC-1.3 to AC-1.10, AC-1.13 (plan page), AC-3.2, AC-3.3, AC-3.5, AC-4.2
**Depends on:** T1
**Wave:** 2

## Wave 3: The users page

### Task T3: The Plan column and the row action

**Files:**
- Create: `spec/system/admin_users_plans_spec.rb`, `spec/requests/admin/users_plan_column_spec.rb`
- Modify: `app/views/admin/users/index.html.erb`, `app/helpers/households_helper.rb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `docs/design-system/components/AdminUsers.md`

**Interfaces:**
- Consumes: `Household#plan`, `Hosted.on?`, `edit_admin_user_plan_path(user)` (T2).
- Produces: `HouseholdsHelper#plan_name(household) -> String`: the plan's name, or "Unknown" when `household.plan` is nil.
- View, only when `Hosted.on?`: `<th class="is-opt">Plan</th>` after "Household"; `<td class="is-opt">` with `plan_name`; the `c-table__sub` line ends " · <name> plan" or " · Unknown plan"; the row menu has "Change plan…" (`c-menu__item`) after "Edit", on every row. With the mode off the markup is as today's.

**Test cases:**
- "names each user's plan" (AC-1.1, `:hosted`): households on `free` and `family`: the "Plan" cells and the sub lines' endings; the headers are Name, Email, Role, Household, Plan, Copies, Actions.
- "offers Change plan on every row, the admin's included" (AC-1.2, AC-1.3, `:hosted`): each row's link is `edit_admin_user_plan_path` of that row's user.
- "shows a changed plan on every member's row" (AC-1.4, `:hosted`): a household of three, PATCH `family` from one member's page, then the users page shows Family on all three rows.
- "shows Unknown for a key the registry lacks" (AC-1.13, `:hosted`): cell "Unknown", sub line "Unknown plan".
- "shows no plan with hosted mode off" (AC-4.1, `hosted: false`): stored `family` and "gold", every user named in the example (the factory's default names would match a plan name): no "Plan" header, no "Change plan", no plan name in `main`.
- "runs no more queries for plans, however many households" (AC-1.11): one GET first (it makes the instance's settings row); `count_queries` for one household and for four households of several is equal with `Hosted.on?` stubbed true, and equal to the count with it stubbed false.
- "says nothing of a plan in an export or on the household page" (AC-4.3, `in_both_hosted_modes`): with `family_plus` stored, the own export, the household collection's export and `GET /household` include neither `plan_key`, `family_plus` nor the plan's name.
- System (`:hosted`, AC-1.12): names of 100 characters; `open_in_narrow_frame` fits for the users page at 360, 375, 700, 900, 1000, 1280 and the plan page at 360, 375; at 360 each radio label's name and limits are visible.

**Steps:** specs red (no "Plan" header), implement, `bin/rspec spec/requests/admin spec/system/admin_users_plans_spec.rb spec/system/admin_users_households_spec.rb spec/system/narrow_admin_pages_spec.rb spec/design_system_files_spec.rb`. If a word breaks or the page scrolls between 900 and 1100px, give the hosted table a modifier class `c-admin__users--plans` and widen only its narrow-layout container range; say which in the commit body. `AdminUsers.md` gains the Plan column, the row action and the plan page's markup. Commit: `feat(162): show each household's plan on the users page`.

**Implements:** FR-3 | **Satisfies:** AC-1.1, AC-1.2, AC-1.3, AC-1.4, AC-1.11, AC-1.12, AC-1.13, AC-4.1, AC-4.3
**Depends on:** T2
**Wave:** 3

## Wave 4: Documents

### Task T4: Operator and agent documents

**Files:**
- Modify: `README.md` (the `WYRMS_HOARD_HOSTED` table row and the "Hosted mode" section: an admin can now see and set each household's plan from "Users and sign-up"; nothing is enforced and nothing is billed; existing and new households are on Free), `docs/export-format/README.md` (to the paragraph that starts "`households` has neither": "A household's plan is the instance's to set and is not in any file."), `docs/architecture/tenancy-and-accounts.md` (the plan and its registry, the reading, switching, unknown keys, the admin pages, the stamp, the old "no household action is on the page" sentence, sources and a distillation row), `CLAUDE.md` (one short sentence in Project Status, naming no plan), `docs/specs/README.md` (the row for 162 and the supersessions on the 102 and 131 rows)

**Interfaces:**
- Consumes: the behaviour of T0 to T3.
- Produces: nothing for code.

**Test cases:**
- "documents pass the checks": Given the edited documents, When `bin/ci checks` runs, Then every step passes (old name, YARD, licences included).
- "the export document still matches the database": `bin/rspec spec/export_format_document_spec.rb` passes unchanged.

**Implements:** FR-1, FR-2, FR-3 | **Satisfies:** AC-4.3 (documents)
**Depends on:** T3
**Wave:** 4

## Wave 5: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** all earlier waves
**Wave:** 5

- Ask the coordinator for a system-suite slot; run `bin/ci`; release the slot with the SHA and the result.
- Screenshots (headless Firefox, phone width in a frame, wide at 1280px, light and dark, `data-theme` set) of the users page and the plan page with hosted mode on, the unknown-key state, and the users page with hosted mode off, in `docs/specs/162-household-plan/screenshots/`.
- Write `verification.md`: each AC with its evidence, the mutation check of T0, the screenshots, what was not verified.
- Implementation review by a read-only Opus subagent, recorded under `## Implementation review`.
- Commit: `docs(162): record the verification`.
