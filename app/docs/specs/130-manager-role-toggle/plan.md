# Implementation Plan: Make a Member a Manager, or Stop Being One

**Goal:** A manager makes a plain member a manager and stops being one, from the household page, and a household never loses its last manager.
**Spec:** docs/specs/130-manager-role-toggle/spec.md
**Decisions:** docs/adr/0030-a-household-is-a-group-of-accounts.md
**Created:** 2026-12-25

## Global Constraints

- Every command runs from `app/`. One git operation per shell call. Commit: write the message to a file and run `git commit -F <file>` alone, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`; subject `<type>(130): <message>`. Never `--no-verify`, never push.
- Test first: each task's cases fail for the right reason before its code, except a case marked "(pin)", which already passes and holds behaviour the task must not break. Never two test runs at once (one shared test database). Run only targeted `bin/rspec <files>` and `bin/ci checks` (Wave 10 also runs `bin/ci fast`); never `bin/ci`, `bin/ci rspec`, or all of `spec/system/`.
- A `:committed` example is tagged `:aggregate_failures, :backup, :committed` (`:backup` brings `sqlite` and `instance_database`), builds every row in its own body, and sits in no group with a data-building `before` or `let!`: the tag empties the database in a hook that runs after the group's (`spec/support/backup_helpers.rb`). Follow `spec/models/household/leaving_spec.rb` "reads past the query cache".
- Never run: `bin/rails console`/`c`, `dbconsole`, `db:rollback`, `db:migrate:down`, `db:seed`, anything with `RAILS_ENV=production` or `-e production`, `bundle update`, `bundle add`, `bin/importmap pin|unpin`, the `sqlite3` CLI, `curl` with a body or method, `kamal deploy|rollback|setup`. Never edit `Dockerfile`, `config/deploy*.yml`, `.github/workflows/**` or `.claude/settings*.json`. Never answer a permission prompt or change permission settings; if a step needs any of these, stop and report.
- Never read `config/master.key`, `config/credentials/*`, `.env*`, `.kamal/secrets*`, `storage/**`, `tmp/local_secret.txt`, any `*.sqlite3*` file, or anything under the repository's `deploy/`.
- No migration, no new token or CSS class, no export-format change (spec Non-Goals).
- A role, household or account is never read from a request (FR-1). Household controllers say `acts_on_no_collection` (spec 123 decision 7).
- Public classes and methods added or changed carry a YARD summary (`.claude/rules/code-documentation.md`); a comment that a task makes false is fixed in that task.
- Siblings: do not edit the admin users page, its controllers, its views or the admin deletion confirmation (spec 131), or any household-collection sentence.
- UI copy is the spec's, word for word: sentence case, "you", no exclamation marks.
- P1, P2 and P3 were ruled by the maintainer, 2026-12-25, each as recommended (spec 130 "Rulings"). The code of each lives in one place: P1 in task T7 (`shows_household.rb`, and `_leave.html.erb` if the section ever states the refusal itself), P2 in `HouseholdsHelper#promotion_sentence` (T4), P3 in the `:only_manager` branch of the step-down page and write (T5). Tests and documents that follow a ruling: P1, T7's case, T8's hand-on-and-leave flow, T9's Leave paragraph, state 3 and the area doc's page table and leave paragraph; P2, T4's sentence assertions and T9's confirmations row and previews; P3, T5's refusal cases (AC-2.6, AC-2.8, AC-2.9), T8's step-down refusal and T9's refusals table and previews.

## Review Focus

1. **The delete reads a role cached by the request.** A household would be left with no manager. Pinned in T2: test case "decides the delete on the roles as committed, past the query cache".
2. **A manager stepped down by another process still promotes.** Pinned in T1: test case "refuses a promotion by an actor demoted since the request read them".
3. **A stepped-down manager still withdraws the code.** The old check sits outside the write. Pinned in T3: test cases "keeps the code of a manager who stepped down since they were read" (the model) and "answers 404 and keeps the code when the manager stepped down after the request read their role" (the controller).
4. **Two role writes at once, in either order, delete included.** Pinned in T2: test case "Ada <write>, then Bo <write>: the second is refused".
5. **The quiet answer to an already-promoted member leaks to a plain member.** A plain member naming a manager must get 404. Pinned in T4: test case "answers 404 to whoever isn't a manager".

## Wave 0: Contracts and Stubs

### Task T0: Contracts and stubs

**Implements:** FR-1
**Files:** `app/models/membership.rb`, `app/models/household/roles.rb`, `spec/models/household/roles_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: `Membership#may_promote?(other) -> Boolean`; `Membership#may_step_down?(memberships) -> Boolean`; `Household::Roles.new(user:)`, `#promotable(member_id) -> Membership | nil`, `#promote!(member_id) -> User | nil`, `#check_step_down -> :ready | :only_manager | :nothing`, `#step_down! -> :stepped_down | :only_manager | :nothing`.

**Test cases:**
- `makes a plain member a manager` — Given Ada's household with Sam, when Ada promotes Sam, then Sam's membership is a manager's.
- `refuses the only manager's stepping down` — Given the same, when Ada steps down, then `:only_manager` and Ada is still a manager.

**Depends on:** nothing
**Wave:** 0

Stubs (T1 writes the full comments):

```ruby
# app/models/membership.rb, beside may_remove?
# Whether the holder may make the holder of another membership a manager (spec 130 decision 2).
def may_promote?(other) = raise(NotImplementedError)

# Whether the holder may stop being a manager, given the household's memberships (spec 130 decision 3).
def may_step_down?(memberships) = raise(NotImplementedError)

# app/models/household/roles.rb
class Household
  # A role change in a household (spec 130): a manager makes a member a manager, or stops being one.
  class Roles
    # @param user [User] the person acting, who must be signed in as themselves
    def initialize(user:) = @user = user

    # The member the actor may make a manager (spec 130 decision 2).
    def promotable(member_id) = raise(NotImplementedError)

    # Makes a member a manager.
    def promote!(member_id) = raise(NotImplementedError)

    # What stepping down would answer now.
    def check_step_down = raise(NotImplementedError)

    # Stops the actor being a manager.
    def step_down! = raise(NotImplementedError)
  end
end
```

```ruby
# spec/models/household/roles_spec.rb
require "rails_helper"

RSpec.describe Household::Roles, type: :model do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  # No `before`: a later `:committed` example in this file must build its rows in its own body.
  def join_sam = join_household(sam, of: ada) # once per example
  def roles(user) = described_class.new(user:)
  def role_of(user) = Membership.find_by!(user_id: user.id).role

  it "makes a plain member a manager" do
    join_sam
    roles(ada).promote!(sam.id.to_s)
    expect(role_of(sam)).to eq("manager")
  end

  it "refuses the only manager's stepping down", :aggregate_failures do
    join_sam
    expect(roles(ada).step_down!).to eq(:only_manager)
    expect(role_of(ada)).to eq("manager")
  end
end
```

Run `bin/rspec spec/models/household/roles_spec.rb` and confirm both FAIL with `NotImplementedError`. Commit: `test(130): add contract tests`.

## Waves 1 to 3: The model

### Task T1: Who may promote and step down, and the writes

**Files:**
- Modify: `app/models/membership.rb`, `app/models/household/roles.rb`
- Test: `spec/models/household/roles_spec.rb`, `spec/models/membership_spec.rb`

**Interfaces:**
- Consumes: T0's signatures. `Household::Leaving` (`app/models/household/leaving.rb`) is the shape to follow: one private `write` that is `ActiveRecord::Base.uncached { ActiveRecord::Base.transaction(&) }`, preconditions read inside it, `@user.association(:membership).reset` in an `ensure`.
- Produces:
  - `may_promote?(other)`: the actor is a manager, `other` a plain member of the same household. Reads the two rows as loaded.
  - `may_step_down?(memberships)`: the holder is a manager and `memberships` (the household's) holds another manager. No query of its own.
  - `promotable(member_id)`: the membership of a member of the actor's household whom the actor may promote; `nil` when it names another manager of that household and the actor is a manager; raises `ActiveRecord::RecordNotFound` for everything else (actor not a manager, the actor themself, another household, unknown id, an id that isn't digits only). Writes nothing.
  - `promote!(member_id)`: asks `promotable` again inside the write; sets the role; returns the promoted `User`, or `nil` with nothing written for another manager. Raises as `promotable`.
  - `check_step_down`: `:nothing` for a plain member or a household of one; `:only_manager` for the only manager of a household with others; else `:ready`. Writes nothing.
  - `step_down!`: the same answers, read inside the write; on `:ready` sets the actor's role to member and returns `:stepped_down`.
- The `Membership` class comment says where a role is changed (`Household::Roles`).

**Test cases:**
- `lets a manager promote a plain member of their household and nobody else` — Given a manager, a plain member, a second manager and a stranger, when `may_promote?` is asked, then true for the plain member only, and false when the actor is a plain member.
- `lets a manager step down only beside another manager` — Given one manager then two, when `may_step_down?` is asked of the manager and of a plain member, then false, true, false.
- `answers nil for another manager and 404 for the rest` — Given Ada, Sam (member), Noor (manager), a stranger, when `promotable` is asked with Noor's id, Ada's own, the stranger's, 999999, "12abc", and by Sam naming Noor, then nil for the first and `RecordNotFound` for each other (AC-1.5, AC-1.6).
- `writes the role and nothing else` — Given a household with a code, when Ada promotes Sam an hour later, then of all `User`, `Account`, `Membership`, `Household`, `Household::Invitation` rows only Sam's membership differs, in `role` and `updated_at` (AC-1.3).
- `writes nothing for a second promotion` — Given Sam already promoted, when Ada promotes Sam again, then nil and no row differs.
- `refuses a promotion by an actor demoted since the request read them` — Tag `:aggregate_failures, :backup, :committed`; Given two managers Ada and Noor and a member Sam, when inside `ActiveRecord::Base.cache` Ada asks `promotable(sam)`, another connection (`sqlite(instance_database)`) sets Ada's role to member, and Ada calls `promote!`, then `RecordNotFound` and Sam is a member (AC-1.8, AC-2.10).
- `answers what stepping down would do` — a table: manager beside a manager `:ready`; only manager with a member `:only_manager`; alone `:nothing`; plain member `:nothing`.
- `steps down, writing the role and nothing else` — two managers; `:stepped_down`; only the actor's membership differs; a second call answers `:nothing`; the joined date is unchanged (AC-2.3, AC-2.7).
- `lets one of two managers step down at once` — both answer `:ready` to `check_step_down`, then `[ :stepped_down, :only_manager ]`, and `expect_household_invariants!` (AC-2.8).
- `refuses stepping down after the other left` — with a member `:only_manager`; with no one else `:nothing` (AC-2.9).
- `decides stepping down on the roles as committed` — Tag `:aggregate_failures, :backup, :committed`; the other manager demoted by another connection after `check_step_down` inside the query cache, then `step_down!` is `:only_manager` (AC-2.10).

**Implements:** FR-1 | **Satisfies:** AC-1.3, AC-1.5, AC-1.6, AC-1.8, AC-2.3, AC-2.7, AC-2.8, AC-2.9, AC-2.10
**Depends on:** T0
**Wave:** 1

### Task T2: An admin's delete reads the roles fresh

**Files:**
- Modify: `app/models/user.rb`
- Test: `spec/models/user_spec.rb`, `spec/models/household/roles_spec.rb`

**Interfaces:**
- Consumes: `Household::Roles#step_down!`, `Household::Leaving#leave!`, `User#destroy` (false when refused).
- Produces: `User#members_stranded_by_delete` unchanged in signature, now reading the user's membership with `Membership.find_by(user_id: id)` and the other memberships inside `self.class.uncached`, never from the `membership` association; its comment says why (spec 130 decision 8: a role cached by the request would let the last manager be deleted). `keep_a_manager_for_the_others` still records `@leaving_household` from the `membership` association: a role change moves no one between households, and its comment says that the role is read fresh by `members_stranded_by_delete`.

**Test cases:**
- `decides the delete on the roles as committed, past the query cache` — Tag `:aggregate_failures, :backup, :committed`, in `user_spec.rb` outside the `#members_stranded_by_delete` group, whose `before` joins members; Given two managers Ada and Sam, when inside `ActiveRecord::Base.cache` `ada.members_stranded_by_delete` answers `[]`, another connection demotes Sam, and `ada.destroy` is called, then it returns false and Ada remains (AC-4.6). This fails before the change.
- `lets either of two managers be deleted, and not the one left alone` (pin) — two managers and a member: `destroy` of one succeeds (two examples, one per manager); after one has stepped down, `destroy` of the remaining manager returns false and `members_stranded_by_delete` names the others (AC-4.2).
- `Ada <write>, then Bo <write>: the second is refused` (pin) — nine examples generated from the three writes (steps down, leaves, is deleted by `User.find(id).destroy`) on two managers Ada and Bo with a plain member, in every ordered pair, the same one twice included: results `[ true, false ]` and `expect_household_invariants!` (AC-4.1).

**Implements:** FR-1 | **Satisfies:** AC-4.1, AC-4.2, AC-4.6
**Depends on:** T1
**Wave:** 2

### Task T3: Withdrawing a code reads the role in its write

**Files:**
- Modify: `app/models/household/invitation.rb`, `app/controllers/households/invitations_controller.rb`
- Test: `spec/models/household/invitation_spec.rb`, `spec/requests/households_spec.rb`

**Interfaces:**
- Consumes: nothing new.
- Produces: `Household::Invitation.withdraw_by!(user) -> Boolean`, shaped like `create_or_keep_by!`: uncached, one transaction, reads `Membership.find_by(user_id:)`; false with nothing written unless it is a manager's; else destroys the household's invitation if any and returns true. `InvitationsController#destroy` raises `ActiveRecord::RecordNotFound` on false; `require_manager` runs for `create` only. Fix the two comments that give the person's own join as the only way to stop being a manager mid-request.

**Test cases:**
- `withdraws the manager's household's code, and answers true with none to withdraw` — Given a manager with and without a code, then true and no invitation.
- `keeps the code for a plain member and answers false` — Given a plain member, then false and the code is kept.
- `keeps the code of a manager who stepped down since they were read` — Tag `:aggregate_failures, :backup, :committed`; Given two managers, when inside the query cache Ada's membership is read with `Membership.find_by(user_id: ada.id)`, the statement the write runs, another connection demotes Ada, and `withdraw_by!(ada)` is called, then false and the code is kept (AC-2.11).
- `answers 404 and keeps the code when the manager stepped down after the request read their role` — a request case in `households_spec.rb`: two managers, Ada signed in, a live code; `allow(Household::Invitation).to receive(:withdraw_by!).and_wrap_original` demotes Ada by `Membership.where(user_id: ada.id).update_all(role: "member")` just before calling the original (the interleaving of `spec/models/password_reset/change_spec.rb`); `DELETE household_invitation_path` is 404 and the code is kept. It fails while the controller withdraws without calling `withdraw_by!`.
- `answers 404 to a plain member's create and withdraw, an admin's too` (pin), the existing request case.

**Implements:** FR-1 | **Satisfies:** AC-2.11
**Depends on:** T1
**Wave:** 3

## Wave 4 onwards: Pages

### Task T4: Make manager, its two steps

**Files:**
- Create: `app/controllers/households/members/promotions_controller.rb`, `app/views/households/members/promotions/new.html.erb`, `spec/requests/household_promotion_spec.rb`
- Modify: `config/routes.rb` (and its comment), `app/helpers/households_helper.rb`, `app/controllers/households_controller.rb` (comment), `spec/helpers/households_helper_spec.rb`, `spec/requests/drawn_for_spec.rb` (the list of unchecked controllers)

**Interfaces:**
- Consumes: `Household::Roles#promotable`, `#promote!`.
- Produces:
  - Routes, under `resources :members, only: :destroy`: `resource :promotion, only: %i[new create], module: :members`, giving `new_household_member_promotion_path(user_id)` and `household_member_promotion_path(user_id)`.
  - `Households::Members::PromotionsController < ApplicationController`, `acts_on_no_collection`; `new` renders, or redirects `:see_other` to `household_path` when `promotable` is nil; `create` redirects `:see_other` to `household_path` with notice "Sam is now a manager.", with no notice when `promote!` is nil.
  - `HouseholdsHelper#promotion_sentence(membership) -> String`: "A manager can create invitation codes, remove members and make other members managers. You stay a manager, and only Sam can give up the role. Sam joined 12 December 2026." (P2's one home.)
  - The page follows `households/members/removals/new.html.erb`: detail app bar back to the household, `main.c-main.c-page.c-household`, `section.c-confirm`, `h1.c-pagehead__title` "Make Sam a manager?", the sentence, `button_to "Make Sam a manager"` (`c-btn c-btn--primary`, POST), "Cancel" (`c-btn c-btn--secondary`), title "Make Sam a manager · Wyrm's Hoard", tab bar.

**Test cases:**
- `says what a manager can do, that only they can give it up, and since when` — helper spec for `promotion_sentence`.
- `asks before promoting and writes nothing` — GET: 200, title, heading, sentence, primary button, form posting to the promotion, Cancel and back arrow to the household page, no row changed (AC-1.2).
- `promotes and says so` — POST: 303, status line "Sam is now a manager.", Sam's row tag "Manager", the actor still a manager (AC-1.3).
- `answers 404 to whoever isn't a manager` — a plain member and an admin who is a plain member, naming a plain member and naming a manager, GET and POST: 404, nothing written (AC-1.5).
- `answers 404 to an id that names no member to promote` — another household's user, the actor, 999999, "12abc", a member who has left (AC-1.6).
- `sends a manager who names another manager to the page, quietly` — GET and POST: 303 to the household page, empty status line, nothing written (AC-1.6).
- `ignores a role, household or account in the request` — POST with `role`, `household_id`, `account_id`: only the named member's role changes (AC-1.7).
- `answers 404 once the actor is no longer a manager` — page drawn, actor demoted, POST: 404 (AC-1.8).
- `sends a visitor to sign in` — GET and POST: redirect to sign in, nothing written (AC-4.3).

**Implements:** FR-2 | **Satisfies:** AC-1.2, AC-1.3, AC-1.5, AC-1.6, AC-1.7, AC-1.8, AC-4.3
**Depends on:** T1
**Wave:** 4

### Task T5: Stop being a manager, its two steps

**Files:**
- Create: `app/controllers/households/memberships/demotions_controller.rb`, `app/views/households/memberships/demotions/new.html.erb`, `spec/requests/household_demotion_spec.rb`
- Modify: `config/routes.rb`, `spec/requests/drawn_for_spec.rb`

**Interfaces:**
- Consumes: `Household::Roles#check_step_down`, `#step_down!`; T4's routes (for AC-2.4).
- Produces:
  - Route, inside `resource :membership, only: %i[create destroy]`: `resource :demotion, only: %i[new create], module: :memberships`, giving `new_household_membership_demotion_path` and `household_membership_demotion_path`.
  - `Households::Memberships::DemotionsController`, `acts_on_no_collection`. `new`: `:nothing` redirects `:see_other` to `household_path`; `:only_manager` renders the refusal; `:ready` the confirmation. `create`: `:stepped_down` redirects `:see_other` with "You're no longer a manager."; `:only_manager` redirects `:see_other` to `new_household_membership_demotion_path`; `:nothing` redirects `:see_other` to `household_path` with no notice.
  - Confirmation: heading "Stop being a manager?", "You stay in the household as a member. The other managers can still manage it.", `button_to "Stop being a manager"` (primary, POST), "Cancel"; title "Stop being a manager · Wyrm's Hoard".
  - Refusal (P3's one home): "You're the only manager", "Make another member a manager before you stop being one.", "Back to the household"; title "You're the only manager · Wyrm's Hoard".
  - Both are detail pages whose back arrow goes to the household page, as `households/memberships/removals/new.html.erb`.

**Test cases:**
- `asks before stepping down and writes nothing` (AC-2.2).
- `steps down and says so` — 303, status line, the row says "Member", still signed in, the code and the other rows unchanged (AC-2.3).
- `leaves a stepped-down manager no manager's action` — the household page has no invitation section; POST and DELETE of the code, DELETE of a member and GET and POST of a promotion are 404 with nothing written (AC-2.4).
- `refuses the only manager with no button` and `sends the only manager's request to that page with nothing written` (AC-2.6).
- `sends a plain member and a person alone to the household page with no message` — GET and POST (AC-2.7).
- `lets one of two managers step down when both confirm` — two sessions (`open_session`, as `spec/requests/household_departures_spec.rb` does): the first steps down, the second's POST answers 303 to the refusal; one manager (AC-2.8).
- `refuses stepping down once the other manager has left` — two managers and a member: the other leaves through the app, the actor's POST answers 303 to the refusal and one manager remains (AC-2.9).
- `lets the only manager hand on and leave` (pin) — promote Sam through the app, then `DELETE household_membership_path`: "You left Ada's household.", Sam remains a manager (AC-3.2).
- `lets the only manager hand on and stay as a member` — promote, step down: Ada a member of the same household, its page with a Leave section (AC-3.3).
- `sends a visitor to sign in` (AC-4.3).

**Implements:** FR-2 | **Satisfies:** AC-2.2, AC-2.3, AC-2.4, AC-2.6, AC-2.7, AC-2.8, AC-2.9, AC-3.2, AC-3.3, AC-4.3
**Depends on:** T4
**Wave:** 5

### Task T6: The member rows' menus

**Files:**
- Modify: `app/views/households/_members.html.erb`, `spec/requests/household_removal_spec.rb`, `spec/requests/households_spec.rb`
- Create: `spec/requests/household_roles_page_spec.rb`

**Interfaces:**
- Consumes: `Membership#may_promote?`, `#may_remove?`, `#may_step_down?(memberships)`; T4 and T5's paths.
- Produces: each row's menu, drawn only when it has an item, in this order: "Stop being a manager" (own row, `c-menu__item`); "Make manager" (`c-menu__item`); `<div class="c-menu__sep"></div>` when both neighbours show; "Remove from household" (`c-menu__item c-menu__item--danger`). `may_step_down?` is asked with the memberships already loaded: no new query.

**Test cases:**
- `gives a manager a menu to promote or remove each plain member` — items, hrefs, classes and the separator; no menu on another manager's row (AC-1.1).
- `gives a promoted member the manager's page` — invitation section, both items on plain members, "Stop being a manager" on their own row, none on the other manager's (AC-1.4).
- `offers stepping down on the manager's own row beside another manager, alone there` (AC-2.1).
- `gives the only manager's own row no menu` (pin) (AC-2.5).
- `gives a stepped-down manager no row menu` (pin) (AC-2.4).
- `gives the stepped-down member's row both items again` — after a step-down, the remaining manager's page (AC-2.3).
- `draws a household of one with no menu` (pin) — with its collection showing and not (AC-3.4).
- `gives a plain member no menu` (pin).
- `runs as many queries for three members as for two` (pin) — with a second manager among them; `spec/requests/households_reads_spec.rb` (pin, unchanged; run it) holds that no other page reads a household table (AC-4.5).
- Update the two existing specs: the removal spec's `menu_of` and its "plain member's row only" example (the own row now has a menu beside another manager: supersedes spec 122 AC-2.1 in part), and the households spec's row texts.

**Implements:** FR-2 | **Satisfies:** AC-1.1, AC-1.4, AC-2.1, AC-2.3, AC-2.4, AC-2.5, AC-3.4, AC-4.5
**Depends on:** T5
**Wave:** 6

### Task T7: The only manager sees the Leave section (P1)

**Files:**
- Modify: `app/controllers/concerns/shows_household.rb`, `app/views/households/show.html.erb`, `app/views/households/_leave.html.erb` (comment), `spec/requests/household_leaving_spec.rb`, `spec/requests/households_spec.rb`

**Interfaces:**
- Consumes: `Household::Leaving#check -> :ready | :alone | :only_manager`.
- Produces: the Leave section is shown when `check` is not `:alone` (the ivar is named for what it decides, not `@may_leave`); the concern's comment says the only manager's link leads to the refusal (spec 130 decision 6). `Household::Leaving` itself is unchanged. This task alone implements P1.

**Test cases:**
- `shows the only manager the Leave section, whose link is refused` — replaces "is not shown to the only manager (AC-1.6)" of spec 122: last section "Leave", the sentence, the link; following it shows "You're the only manager" (AC-3.1).
- Update the households spec's "shows a manager the members and the code" (headings gain "Leave"; the text may include "Leave").

**Implements:** FR-2 | **Satisfies:** AC-3.1
**Depends on:** T6
**Wave:** 7

### Task T8: In a real browser

**Files:**
- Create: `spec/system/household_roles_spec.rb`

**Interfaces:**
- Consumes: the pages of T4 to T7; `system_sign_in_as`, `join_household`, `open_in_viewport_frame`, `within_narrow_frame`, `page_fits_sideways?`, `narrow_frame_fits?` (`spec/support/narrow_frame.rb`); follow `spec/system/household_departures_spec.rb`.
- Produces: nothing later tasks use.

**Test cases:**
- `promotes through the row menu` — "Actions for Sam", "Make manager", button, status line (AC-1.1 to AC-1.3).
- `steps down through the row menu` (AC-2.1 to AC-2.3).
- `lets the only manager hand on and leave` — "Leave household", refusal, "Back to the household", promote, leave (AC-3.1, AC-3.2).
- `fits at 345px and 361px with names of 100 characters and no space` (AC-4.4), as separate examples with their own fixtures: (a) two managers and a member: the household page with the own row's menu open, then with the member's open, each menu found by its `summary[aria-label=…]` and its own `.c-menu__list` measured for a left edge at or right of 0; both confirmations; (b) one manager and a member: both refusals (leave and step down); (c) the two result lines, reached by pressing the button inside the frame (the landing page may gain or lose a scrollbar, so assert its `document.documentElement.clientWidth` there and reopen with the measured scrollbar if it differs, as `spec/system/household_departures_spec.rb` does), with the roles put back by the model (`Membership#update!`) before the second width. A part that does not fit is a defect to report, not a style to add without saying so.

**Implements:** FR-2 | **Satisfies:** AC-4.4
**Depends on:** T7
**Wave:** 8

### Task T9: Documents

**Files:**
- Modify: `docs/design-system/components/HouseholdPage.md`, `docs/design-system/previews/HouseholdPage.html`, `docs/design-system/previews/HouseholdPagePhone.html`, `docs/design-system/README.md`, `spec/system/design_system_households_spec.rb`, `docs/architecture/tenancy-and-accounts.md`, `.claude/rules/multi-tenancy.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: the built behaviour of T1 to T7.
- Produces: the current rules in prose, each statement with its source inline (spec 130 decision or criterion), written per `.claude/rules/documentation.md`.

**Test cases:**
Documents are checked by reading, not by RSpec (`.claude/rules/testing.md`).
- `the household pattern says what is live` — `HouseholdPage.md`: #383's parts are live (the issue table, the "Until the later issues build them" line, the Leave section paragraph, the refusal paragraph, the Make manager row of the confirmations table with its new sentence, the step-down refusal in the refusals table, titles).
- `the previews draw the built states` — both previews: the new Make manager sentence; no removal on another manager's row (spec 122 ruling P1); the step-down refusal; state 3 for an only manager with its Leave section.
- `the area doc agrees with the code` — `tenancy-and-accounts.md`: Scope; the invariant about a household's last manager (the delete's read, a withdrawal's read in its write); who names a user; the household page table; the leave paragraph ("shown no Leave section"), "no role can be changed", the three remedies, the two households with one name; Sources.
- `the rule file names both requests that name a member` — `multi-tenancy.md`: a removal and a promotion.
- `the project status names the roles` — `CLAUDE.md`; #383 leaves the "still to come" list.
- `the design proof draws the menu with its separator` — `spec/system/design_system_households_spec.rb`'s `menu_html` gains `<div class="c-menu__sep"></div>`; run that file.
- `bin/ci checks passes`.

**Implements:** FR-2 | **Satisfies:** AC-1.1
**Depends on:** T8
**Wave:** 9

## Wave 10: Integration Verification

**Implements:** All FRs | **Satisfies:** All ACs
**Depends on:** All earlier waves
**Wave:** 10

- Run `bin/ci checks`, then `PARALLEL_TEST_PROCESSORS=2 bin/ci fast`, then `bin/rspec spec/system/household_roles_spec.rb spec/system/households_spec.rb spec/system/household_departures_spec.rb spec/system/design_system_households_spec.rb spec/system/small_controls_touch_floor_spec.rb`; all pass. The full `bin/ci` runs in the pre-push hook, with a slot.
- Check every acceptance criterion against evidence in `verification.md`.
