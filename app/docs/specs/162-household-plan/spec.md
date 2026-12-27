# Feature 162: A Household Has a Plan

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round); P2 to P8 as written, and the maintainer approved P9's names
**Version:** 1.0.0
**Created:** 2026-12-26
**Last Updated:** 2026-12-26
**Branch:** `162-household-plan`
**Issue:** [#393](https://github.com/plainprogrammer/wyrmshoard/issues/393), hosted lane
**Depends on:** [spec 102](../102-hosted-mode-setting/spec.md) (hosted mode, `Hosted.on?`), [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md) (households), [spec 131](../131-households-on-admin-users/spec.md) (households on the admin users page), the [households and hosted service design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md) (decisions 1, 6, 17, 18, "Plans", "Limits")
**Plan:** retired in `1e3c0d54df3783d117b38736e6fe95c04787e53e`; read it with `git show 1e3c0d54df3783d117b38736e6fe95c04787e53e^:./docs/specs/162-household-plan/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

The hosted service needs to know what each household is entitled to before it can limit (#394), bill (#397) or downgrade (#398) one. Nothing holds that today. This feature gives every household a plan key, a registry in code that says what each plan allows, and a hosted-only admin page where an operator sets a household's plan by hand (a comped household). It refuses nothing.

## Goals

- Every household has a plan, and reading its limits is a lookup: no network call, and no query once the household is loaded.
- An operator of a hosted instance can set any household's plan from the admin pages.
- A self-hosted instance (hosted mode off) behaves and looks exactly as it does today, and every household there is unlimited.

## Non-Goals

- Enforcing any limit (#394). Nothing is refused, warned or counted.
- Paying for a plan, prices, Stripe or a trial (#397). The registry holds no price.
- Downgrade rules (#398) and public sign-up (#396).
- Offering or showing a plan to a user. No page a collector sees names a plan; only the admin does. Offering paid plans waits for #390 (ruling 46).
- AI features. The quota is held and nothing reads it.
- A history of plan changes, an email about one, or a command line that sets a plan.

## Terms

- **Plan:** an entry of the registry: a key, a name and three limits.
- **Plan key:** the text a household stores, naming a plan.
- **Limits:** the most members a household may have, the most distinct catalog entries it may hold, and the AI quota.
- **Unlimited:** no member limit and no entry limit.
- **Unknown key:** a stored key the running version's registry doesn't have.

## Users and Context

**Primary users:** the operator of a hosted instance, signed in as an admin.
**Secondary users:** later features (#394, #397, #398), which read the plan.
**Usage context:** the operator comps a household, or corrects its plan, from the users page.
**User mental model:** a plan belongs to the household, so every member of it is on the same one.

## Decisions

Decision 1's figures, keys and names are the maintainer's ruling of 2026-12-26. P2 to P9 are product calls, approved at Gate A. The rest follow from the design and the rulings.

1. **The registry** is code, not data (design, "Plans"). Five plans, in this order. The maintainer ruled the figures, keys and names on 2026-12-26 (the design gave only Free's limits and Family's member limit):

   | Key | Name | Members | Distinct catalog entries | AI quota |
   |---|---|---|---|---|
   | `free` | Free | 1 | 500 | none |
   | `collector` | Collector | 1 | unlimited | none |
   | `family` | Family | 6 | unlimited | none |
   | `collector_plus` | Collector Plus | 1 | unlimited | not yet decided |
   | `family_plus` | Family Plus | 6 | unlimited | not yet decided |

   The entry limit counts distinct catalog entries across every collectible type and all the household's accounts, quantities not counted (ruled). Counting is #394's. The AI quota is in the registry because the issue asks for it; nothing reads it. The registry is `Household::Plan`, not a top-level `Plan`, which `CollectionImport::Plan` would shadow.
2. **The household stores the key** (design decision 18), in a new column `households.plan_key`: text, never null, `free` by default. No database constraint lists the keys, so adding a plan needs no table rebuild.
3. **Existing households are on Free** (P2). The migration gives every household `free`, one of several members included. A self-hosted instance never reads it. No hosted instance has sold a plan (ruling 46), so there is nothing to carry over, and an operator comps whoever should have more.
4. **A household of several members may be on Free** (P3), before and after #394. A plan is a fact about the household, not a rule about who is in it. Nothing here removes a member or refuses a join, and the design's downgrade rule is that nothing is deleted or locked; #394 and #398 decide what an over-limit household may still do. An operator may set a plan smaller than the household.
5. **Households made later are on Free** (P4), in either mode: by sign-up, an admin, the operator command or a departure. A join keeps the receiving household's plan; the household the joiner leaves is removed with its plan. A household a departure makes starts on Free; the old household keeps its plan.
6. **Switching hosted mode writes nothing** (P5). With it off, stored keys stay and are not read: every household is unlimited and no plan shows. Turned on again, the stored keys apply as they were.
7. **An unknown key reads as unlimited** (P6). It can only come from a later version that renamed or removed a plan, from running an older image on newer data, or from an edit of the database. Refusing a paying household's additions for that would be worse than letting one add too much. The admin pages show it as unknown so the operator can set a known one. A stored unknown key blocks no other change to the household.
8. **One reader, and it asks the mode.** A household answers two questions: which plan it is on, and what limits apply now. With hosted mode off it is on no plan and is unlimited, whatever its key ("without it there are no plans", spec 102 decision 6). With it on, an unknown key is also no plan and unlimited. Later features that limit anything ask for the limits.
9. **The admin page** (P7) is the admin users page plus one page per household, reached from a user's row. The users page lists every user, so every household can be reached, one without a household collection included, which the "Households" table of spec 131 leaves out. A request names a user, never a household, as the household page's actions on a member do.
10. **The export holds no plan** (P8). A plan is what the instance's operator grants or sells, not part of a collection. `households` has neither `account_id` nor `user_id`, so the format's Coverage tables need no row; the export document's paragraph on households says the plan is not in the file. The backup holds it, as part of the primary database.
11. **No ADR.** The decisions of lasting weight are the design's (17, 18); the rules above live in the tenancy and accounts area doc.
12. **Two plan names are the app's old name** (P9). "Collector" and "Collector Plus" are what the old-name check (`script/old_name/check.rb`, spec 092) forbids in the app. The names stand as ruled; the check gains one narrow exclusion for the registry and one for the registry's spec, each matching the two plan names only, never a whole file, with the reason "a plan's name". Everything else (other specs, comments, `CLAUDE.md`, the rules) reads the name from the registry or says the key.

**Accepted limits.**

- A person alone on a set plan who joins another household loses it: their old household is removed with its plan, and a later departure starts them on Free. Owed to #397 and #398, which give a plan a price.
- The page's stamp refuses only a save for another household. If the household's members or plan changed after the page was drawn, the save happens; the last of two admins wins.

## User Stories

### Story 1: An operator sets a household's plan

**As an** operator of a hosted instance
**I want** to see and set each household's plan
**So that** I can comp a household

All of Story 1 is with hosted mode on.

- [ ] **AC-1.1** Given users of households on different plans When an admin opens the users page Then a "Plan" column shows each user's household's plan by name, and the line under the name that narrow screens show ends with the name followed by "plan".
- [ ] **AC-1.2** Given any user's row, the admin's own included When the admin opens its menu Then it offers "Change plan…".
- [ ] **AC-1.3** Given Ada's household of Ada, Sam and Noor on Free When the admin follows "Change plan…" from Sam's row Then the page names the household "Ada's household" and its members "Ada, Sam and Noor", offers the five plans in the registry's order as one choice, each with its member limit and entry limit, with Free chosen, and shows no price and no AI quota.
- [ ] **AC-1.4** Given that page When the admin chooses Family and saves Then the household's plan key is `family`, the admin is on the users page with "Changed Ada's household to the Family plan.", every member's row shows Family, and nothing changed but that household's plan key and update time.
- [ ] **AC-1.5** Given a household on Family When the admin saves Family again Then the same notice shows and nothing is written.
- [ ] **AC-1.6** Given the plan page When a save arrives with no plan or one that is not in the registry Then 422, the page with "Choose a plan.", and nothing is written. A `user_id`, `household_id`, `account_id` or `role` in the body changes nothing: the path's user is the only name.
- [ ] **AC-1.7** Given a plan page drawn for Sam in Ada's household, and Sam has since left it When the save arrives, or one arrives without the page's household stamp Then neither household changes, and the admin is on Sam's plan page as it is now with "That household changed after the page was opened, so nothing was changed."
- [ ] **AC-1.8** Given a signed-in user who is not an admin, a manager of the household included When they ask for the plan page or send a save Then 404 and nothing is written. A visitor is sent to sign in, and nothing is written.
- [ ] **AC-1.9** Given an id that no user has, a deleted user's included When the plan page is asked for or a save is sent Then 404.
- [ ] **AC-1.10** Given a household with a household collection holding copies, a place, a deck and a wish When the admin opens its plan page Then the page shows the household's name, its members' names and the plans, and no card, count, place, deck or wish.
- [ ] **AC-1.11** Given one user, and then several users in several households When the users page is opened each time Then it runs the same number of queries, and no more than with hosted mode off.
- [ ] **AC-1.12** Given household and user names of 100 characters with no space When the users page and the plan page are drawn 360px and 375px wide, and the users page 700px, 900px and 1280px wide Then nothing scrolls sideways, and at 360px each plan's name and limits can be read.
- [ ] **AC-1.13** Given a household whose stored key is not in the registry, matching being exact (`""`, `Family` and ` family` are unknown) When the admin opens the users page and its plan page Then the "Plan" column reads "Unknown", the narrow-screen line "Unknown plan", the plan page says "The stored plan isn't one this version knows, so this household has no limits." with no plan chosen, and saving a known plan from there stores it.

### Story 2: Reading a household's plan

**As a** later feature that limits or bills
**I want** to ask what a household is entitled to
**So that** I need no network call and no knowledge of the mode

- [ ] **AC-2.1** Given the registry When its plans are listed Then they are exactly the five of decision 1, in that order, with those keys and names; members 1, 1, 6, 1, 6; entries 500 and then no limit (`nil`) for the other four; AI quota 0, 0, 0, `nil`, `nil`.
- [ ] **AC-2.2** Given hosted mode on When the limits of a household on Free are read Then they are 1 member and 500 distinct catalog entries; on Family, 6 members and no entry limit.
- [ ] **AC-2.3** Given hosted mode off When a household with any key is asked for its plan and its limits Then it is on no plan and its limits are unlimited.
- [ ] **AC-2.4** Given hosted mode on and a household with an unknown key When its limits are read Then they are unlimited, it is on no plan, and renaming the household still saves.
- [ ] **AC-2.5** Given a loaded household When its plan and limits are read Then no query and no network request is made.
- [ ] **AC-2.6** Given a household When a change of its plan key to one not in the registry is saved Then it is invalid and nothing is written.

### Story 3: Households that exist, households made later, and the mode

**As an** operator upgrading an instance
**I want** every household to have a plan without doing anything
**So that** the upgrade is safe unattended

- [ ] **AC-3.1** Given a database from before this feature with households of one and of several members, a household collection and an invitation code When it is migrated Then every household's plan key is `free` and no other row changed. When it is rolled back Then only the column goes: every household, membership, account and invitation code is still there; migrating again gives every household `free`.
- [ ] **AC-3.2** Given either mode When a user signs up, an admin adds one, the operator command creates one, a member leaves and a member is removed Then each new household's plan key is `free`, and a household left behind keeps its own.
- [ ] **AC-3.3** Given a person alone in a household on Family When they join a household on Collector Plus Then they are in a household on Collector Plus; when they leave it Then their new household is on Free.
- [ ] **AC-3.4** Given a household set to Family with hosted mode on When the mode is turned off and then on again Then its limits read unlimited while off and Family's when on again, and its key was never written.
- [ ] **AC-3.5** Given a household on Free When a `plan_key` is sent with a rename, a join, a sign-up or an admin's create or edit of a user Then no household's plan key changes.

### Story 4: A self-hosted instance is unchanged

**As a** self-hoster
**I want** no plans and no limits
**So that** nothing of the hosted service reaches my instance

All of Story 4 is with hosted mode off.

- [ ] **AC-4.1** Given any stored plan keys, an unknown one included When an admin opens the users page Then it has no "Plan" column, no "Change plan…" and no plan name.
- [ ] **AC-4.2** Given an admin When they ask for a plan page or send a save Then 404 and nothing is written.
- [ ] **AC-4.3** Given either mode When a collector exports their own collection or the household's, or opens the household page Then neither says anything of a plan.

## Functional Requirements

### FR-1: Plan registry

**Must:**
- Hold the five plans of decision 1 and find one by its key.
- Be the one place a plan's name and limits are written.

**Must not:**
- Read the network, the database or the environment.
- Name a collectible type.

### FR-2: A household's plan

**Must:**
- Store a plan key on every household, `free` unless set.
- Answer limits by decision 8.

**Must not:**
- Change a household's plan except through the admin's save.
- Refuse, warn about or count anything.

### FR-3: The admin's plan pages

**Must:**
- Exist only in hosted mode, decided at request time, and only for admins.
- Read the household from the named user inside the save's write, and write only when the page's stamp is that household's.

**Must not:**
- Show or read anything a collection holds (hosted-door rule 2).
- Name a household in a request by its id.

## Design and Contracts

### Data Model

- `households.plan_key`: string, `NOT NULL`, default `free`. No index (nothing looks households up by plan) and no check constraint (decision 2). Additive: no existing value changes. No direction rebuilds `households`: up adds the column in place, and down is SQLite's `ALTER TABLE households DROP COLUMN`, since a rebuild's drop would cascade into `household_invitations`.

### Interface Contracts

- **Routes**, hosted mode only (each a 404 otherwise, under a request-time constraint as spec 102 decision 3 asks), admin only (404 otherwise):
  - `GET /admin/users/:user_id/plan/edit`: the plan page of the household that user is in.
  - `PATCH /admin/users/:user_id/plan` with `plan_key` and `household_stamp`: sets that household's plan.
- **The household stamp:** a keyed digest of the household's id, so the page names no household id and a save can't land on a household other than the one drawn (the shape of a crossing's stamp, ADR 0038). It has its own key purpose, `household/plan`: it is not `Household::Crossing.stamp`.
- **Errors:** 422 "Choose a plan." for a missing or unknown `plan_key`; the stale-page redirect of AC-1.7.
- **Reading, for later features:** a household gives its plan (none with hosted mode off, or for an unknown key) and its limits: members, entries and AI quota. For members and entries `nil` is no limit. For the AI quota `0` is none and `nil` is not yet decided; unlimited limits carry `nil` in all three. Nothing reads the quota until the AI features' spec sets it.

## Non-Functional Requirements

### Performance

- No query added to the users page or to any page a collector sees. Reading limits is in memory.

### Security

- Admin only, checked on the server for the page and the save; forgery protection as every state-changing request. `plan_key` is read by the admin's save alone.

### Reliability

- The migration is safe to run unattended from any earlier version, and safe to run twice.

## Hosted-door rules

- **Source terms allow hosting:** no new source.
- **The operator is not the user:** setting a plan is account management; the pages show a household's name, members and plan, and nothing a collection holds.
- **Collector choices per account or user:** the plan is the household's and is the operator's to set; no instance setting is added.
- **Bounded cost per account:** one short text column per household; no background work.

## Supersedes

Each in part:

- [Spec 102](../102-hosted-mode-setting/spec.md) decision 6 and AC-3.1: hosted mode now changes what an instance does (a plan column and two admin pages).
- [Spec 131](../131-households-on-admin-users/spec.md) decision 1, AC-1.5 (nothing links to a household), its Contracts line "No new route, parameter, column or migration" and its Out of Scope "Any admin action on a household": with hosted mode on, the users table gains a "Plan" column and a row action. The same holds for the area doc's "no household action is on the page".

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the plan, the registry, how limits are read, the admin pages), the design system's [`AdminUsers`](../../design-system/components/AdminUsers.md), the export format document's paragraph on households, the README's "Hosted mode" section, `CLAUDE.md`'s Project Status line and the [specs index](../README.md).

## Verification plan

- A migration spec in `spec/migrations/` for AC-3.1.
- Model specs for the registry and the reading (Story 2), request specs with `:hosted` and `in_both_hosted_modes` for Stories 1, 3 and 4, and a system spec for AC-1.12. `spec/requests/hosted_mode_spec.rb` and `spec/hosted_reads_spec.rb` stay as they are and stay green.
- `script/upgrade/seeds/next.rb` sets one household to a plan other than Free, so the next release's upgrade proof carries the column.
- Screenshots of the users page and the plan page at phone and wide widths in both themes, the unknown-key state, and the users page with hosted mode off, recorded in `verification.md`.

## Open Questions

- The AI quotas of Collector Plus and Family Plus are not yet decided (maintainer, 2026-12-26). The spec that first reads them sets them.

## Out of Scope

- #394, #396, #397, #398 and any user-facing plan page.
- A plan column on spec 131's "Households" table.
- Whether a hosted instance may keep the catalog closed. Spec 102 decision 7 owes it to #390 and to this issue; nothing about a plan depends on it, so it stays with #390.
- A warning on the plan page that a plan's member limit is below the household's size. The page names the members.

## Changelog

| Version | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-26 | Written from issue #393 and the households and hosted service design |
