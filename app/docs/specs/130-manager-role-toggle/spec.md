# Feature 130: Make a Member a Manager, or Stop Being One

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-25 (two review rounds, no third); P1 to P3 ruled by the maintainer, 2026-12-25, each as recommended
**Version:** 0.3.1
**Created:** 2026-12-25
**Last Updated:** 2026-12-25
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) (a household always has a manager), [spec 123](../123-household-shared-collection/spec.md) (household pages act on no collection), [spec 120](../120-join-household-with-code/spec.md) (joining, the household page), [spec 122](../122-leave-or-be-removed/spec.md) (leaving and removal), [spec 113](../113-households-design-system/spec.md) (the role actions, their confirmations and words), [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md) (roles; a household always has a manager)
**Branch:** `130-manager-role-toggle`
**Issue:** [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383), households lane

**Plan:** retired in `54c05df4e6fcfd53bf41a52944a13e56201723cf`; read it with `git show 54c05df4e6fcfd53bf41a52944a13e56201723cf^:./docs/specs/130-manager-role-toggle/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A household's only manager is the person who started it, and nobody else can become one. So that person can't leave a household that has other members, can't be deleted without first removing everyone, and is the only one who can invite or remove. A family needs more than one adult to run the household, and needs the first one to be able to step back.

This feature lets a manager make a plain member a manager, and lets a manager stop being one while another manager remains.

> **Terms.** *Manager*, *plain member*, *membership*, *household of one*: spec 090's. *Alone*, *code*: spec 120's. *Promotion*: a manager making a plain member a manager. *Stepping down*: a manager making themself a plain member. *The only manager*: a manager of a household that has no other manager.

## Goals

- A manager makes a plain member of their household a manager, after a confirmation.
- A manager stops being a manager, after a confirmation, while another manager remains.
- A household has at least one manager after any sequence of writes, two managers acting at once included.
- The only manager of a household with others can find out how to leave it.

## Non-Goals

- Taking the manager role from someone else. A role is lowered only by its holder (spec 113 decision 7).
- A single hand-over, or a limit on how many managers a household has (spec 113 ruling 4).
- Telling a promoted member, a history of role changes, and email.
- Renaming a household ([#555](https://github.com/plainprogrammer/wyrmshoard/issues/555)) and the admin users page ([#389](https://github.com/plainprogrammer/wyrmshoard/issues/389)).
- Any permission on the household collection: every member reads and writes it whatever their role (spec 123).
- A schema, export-format or token change.

## Users and Context

**Primary users:** the maintainer's family: the first manager, who adds a second or hands the role on.
**Secondary users:** an admin, whose delete of a household's only manager is refused.
**Usage context:** rarely, from the household page, often on a phone.
**User mental model:** "You can manage the household too." and "I'm done managing; I'm still in it."

## Decisions

Decisions 6, 4 (the Make manager sentence) and 7 rest on rulings P1 to P3 below, ruled by the maintainer, 2026-12-25.

1. **Two writes, one rule each.** A *promotion* changes a plain member's role to `manager`; *stepping down* changes the actor's own role to `member`. No other role change exists in the app. Each changes that one membership's `role` and `updated_at` and nothing else: not its date ("joined …"), not an account, a user, a session, the household, its code or its collection.
2. **Who may promote:** a manager, and only a plain member of their own household. The admin flag gives nothing here. The actor's role is decided first: whoever isn't a manager gets a 404. A manager's promotion that names another manager of their own household (a second send, or two managers promoting one person at once) answers 303 to the household page with no message and writes nothing: the actor already sees every role, and a 404 would follow a promotion that succeeded.
3. **Who may step down:** a manager whose household has another manager. The only manager can't, whether the household has other members or not.
4. **Each takes two steps:** a confirmation page, then its button, a primary button (nothing is destroyed) that sends a `POST`. Both pages are detail pages whose back arrow and "Cancel" go to the household page.

   | | Heading | Sentence | Buttons | `<title>` | Result line |
   |---|---|---|---|---|---|
   | Promotion | Make Sam a manager? | A manager can create invitation codes, remove members and make other members managers. You stay a manager, and only Sam can give up the role. Sam joined 12 December 2026. (**P2**) | Make Sam a manager, Cancel | Make Sam a manager | Sam is now a manager. |
   | Stepping down | Stop being a manager? | You stay in the household as a member. The other managers can still manage it. | Stop being a manager, Cancel | Stop being a manager | You're no longer a manager. |

   The result lines and the step-down sentence are spec 113 decision 8's. The Make manager sentence drops its "and rename the household", which no page does yet (#555 puts it back), and adds what ruling P1 of spec 122 made true: whoever promotes can never remove or demote the new manager. It ends with when the member joined, as the Remove confirmation does, since two members with one name are told apart by it and a wrong promotion can't be taken back.
5. **The member rows.** For a manager: a plain member's row has the menu "Actions for Sam" with "Make manager", a separator, "Remove from household"; the manager's own row, when another manager exists, has "Actions for Ada" with "Stop being a manager"; another manager's row has no menu. A plain member sees no menu.
6. **The only manager of a household with others sees the Leave section** like every member (**P1**). Its "Leave household" link leads to the page spec 122 built, "You're the only manager" / "Make another member a manager before you leave.", which they can now act on. So the Leave section is shown on every household page of a household with others, and on none of a household of one.
7. **The only manager's request to step down** (**P3**). Nothing links to it: the row menu offers it only beside another manager. It happens when two managers step down at once, one leaves as the other steps down, or an admin deletes the other manager. In a household with others, the confirmation's address shows "You're the only manager" / "Make another member a manager before you stop being one." with "Back to the household", and the write answers 303 to that address with nothing written. That page is a detail page back to the household page, and its `<title>` is its heading, "You're the only manager", as the leave refusal's is; two refusals sharing a title is intended. Where there is nothing to give up (the actor is a plain member, or alone), both answer 303 to the household page with no message, as a second send of the button finds them.
8. **The writes read their own preconditions.** Who is a manager, who is a member and whether another manager remains are read inside the write's transaction, past the query cache. Writes are serialized, so a household never loses its last manager: of two managers who step down at once, or one who steps down as the other leaves, one is refused. An admin's delete of a user is a writer of this rule too (spec 090 decision 7), and this feature is what makes a second manager to race it: it reads that user's membership and the other managers from the database, past the query cache, inside the delete's transaction, and never from an association read before it.
9. **A stepped-down manager is a plain member at once,** on every session: no invitation code on their page, and a 404 for creating or withdrawing one, for removing a member and for promoting. Withdrawing reads the role inside its own write, as creating does, so a manager who has stepped down withdraws nothing. The household's live code is kept.

## Rulings

Ruled by the maintainer, 2026-12-25, each as recommended.

| # | Question | Ruled | Not taken |
|---|---|---|---|
| P1 | What does the only manager of a household with others see? Spec 122 ruling P2 hid the Leave section and left this to #383 | The Leave section, leading to the refusal page (decision 6) | No Leave section, as today; the section with the refusal's sentence and no link |
| P2 | The Make manager sentence (the joined date stands whichever is ruled) | As decision 4 | Spec 113's sentence without the rename clause; spec 113's sentence unchanged |
| P3 | What answers the only manager's step-down request? | The refusal page (decision 7) | 303 to the household page with an alert |

## User Stories

### Story 1: A manager makes a member a manager

**As a** manager **I want** to make a member a manager **so that** someone else can invite, remove and run the household with me.

- [ ] **AC-1.1** Given a manager of a household with a plain member When they open the household page Then that member's row has a menu "Actions for Sam" with "Make manager", then a separator, then "Remove from household"; and another manager's row has no menu.
- [ ] **AC-1.2** Given that menu When they follow "Make manager" Then a page asks "Make Sam a manager?" with decision 4's sentence, a primary "Make Sam a manager" button and "Cancel" back to the household page, and nothing is written.
- [ ] **AC-1.3** Given that page When they press "Make Sam a manager" Then they land on the household page (303) with "Sam is now a manager."; Sam's row says "Manager"; only Sam's membership changes, in `role` and `updated_at`; and they are still a manager.
- [ ] **AC-1.4** Given a promoted member who is signed in When they next open the household page Then it has the invitation code section, a "Make manager" and "Remove from household" menu on each plain member, "Stop being a manager" on their own row, and no menu on the other manager's.
- [ ] **AC-1.5** Given a plain member, an admin who is one included When they ask for a promotion page or send a promotion Then 404 and nothing is written.
- [ ] **AC-1.6** Given a manager When a promotion page or a promotion names a user of another household, themself, an id no user has, one that isn't digits only, or a member who has gone Then 404 and nothing is written; and when it names another manager of the same household Then 303 to the household page with no message and nothing written.
- [ ] **AC-1.7** Given a promotion that carries a role, household or account When it is handled Then they are ignored.
- [ ] **AC-1.8** Given a person who was a manager when the page was drawn and is not when the promotion is written Then 404 and nothing is written.

### Story 2: A manager stops being one

**As a** manager **I want** to stop being a manager **so that** I stay in the household without running it.

- [ ] **AC-2.1** Given a manager beside another manager When they open the household page Then their own row has a menu "Actions for Ada" with "Stop being a manager" alone.
- [ ] **AC-2.2** Given that menu When they follow it Then a page asks "Stop being a manager?" with decision 4's sentence, a primary "Stop being a manager" button and "Cancel", and nothing is written.
- [ ] **AC-2.3** Given that page When they press the button Then they land on the household page (303) with "You're no longer a manager."; their row says "Member"; only their membership changes, in `role` and `updated_at`; they stay signed in, and the household's code, collection and other memberships are as before; and a remaining manager's page gives their row "Make manager" and "Remove from household".
- [ ] **AC-2.4** Given a manager who has stepped down When they open the household page Then it has no invitation code section and no row menu; and when they send a request to create or withdraw a code, remove a member or promote one Then 404 and nothing is written.
- [ ] **AC-2.5** Given the only manager of a household with others When they open the household page Then their own row has no menu.
- [ ] **AC-2.6** Given that manager When they ask for the step-down page Then it says "You're the only manager", "Make another member a manager before you stop being one." and "Back to the household", with no button; and when the request is sent anyway Then it answers 303 to that page and nothing is written.
- [ ] **AC-2.7** Given a plain member, or a person who is alone When they ask for the step-down page or send it Then they are sent to the household page (303) with no message, and nothing is written.
- [ ] **AC-2.8** Given two managers, each with the confirmation open When both press the button Then one steps down, the other gets AC-2.6's answer, and the household has one manager.
- [ ] **AC-2.9** Given two managers and a member When one leaves and the other then presses "Stop being a manager" Then the second gets AC-2.6's answer and the household has one manager; and given two managers and no one else When one leaves and the other then presses it Then the second is alone and gets AC-2.7's answer.
- [ ] **AC-2.10** Given another process changed the roles after a request first read them When the write runs Then it decides on the new roles.
- [ ] **AC-2.11** Given a manager whose stepping down was written by another process after their request read their role When they withdraw the code Then 404 and the code is kept.

### Story 3: The only manager hands the role on and leaves

**As the** only manager **I want** to know how to leave **so that** I can hand the household to someone else and go.

- [ ] **AC-3.1** Given the only manager of a household with others When they open the household page Then its last section is "Leave" with "You keep your own collection." and a "Leave household" link, and following it shows spec 122's "You're the only manager" page.
- [ ] **AC-3.2** Given that manager When they make a member a manager and then press "Leave household" on the leave page Then they leave as spec 122 says, and the new manager remains.
- [ ] **AC-3.3** Given that manager When they make a member a manager and then stop being one Then they are a plain member of the same household, with a Leave section.
- [ ] **AC-3.4** Given a household of one, its collection showing or not When its member opens the household page Then it has no Leave section and no row menu.

### Story 4: The rest of the instance holds

**As an** admin and operator **I want** role changes to keep the instance safe **so that** no household is left unmanaged.

- [ ] **AC-4.1** Given managers Ada and Bo and a plain member When two of these are made at once, one on Ada and one on Bo, in either order: stepping down, leaving, an admin's delete, the same one twice included Then the first happens, the second is refused, and the household has a manager (spec 090's invariants hold).
- [ ] **AC-4.2** Given two managers of a household with a plain member Then either manager's user can be deleted; and after one has stepped down, deleting the remaining manager is refused as spec 120 decision 14 says.
- [ ] **AC-4.3** Given a visitor When any role address is requested Then they are sent to sign in and nothing is written.
- [ ] **AC-4.4** Given household and member names of 100 characters with no space When the household page with each row menu open, both confirmations, the refusal and each result line are drawn 345px and 361px wide Then nothing scrolls sideways.
- [ ] **AC-4.5** Given a household of any size When its page is drawn Then it makes a number of queries that doesn't grow with the members, and no page outside the household's reads a household table that didn't before.
- [ ] **AC-4.6** Given a delete whose user was asked about before another process changed the roles When it is written Then it decides on the roles as they are.

## Functional Requirements

### FR-1: Role changes

Decisions 1 to 3, 8 and 9.

**Must:** each be one transaction that reads its own preconditions; keep spec 090's invariants; live in one model object, `Household::Roles`, beside `Household::Leaving`, which answers what a promotion or a step-down would do (stepped down or ready, the only manager, nothing to give up; already a manager) and does it. Who may promote and who may step down are stated once, on `Membership` beside `may_remove?`, and the page and the object ask there. The user's delete reads as decision 8 says.
**Must not:** take a role, household or account from a request; write anything but the one membership's role; lower another person's role.

### FR-2: Pages and answers

Decisions 4 to 7.

**Must:** use the existing `c-household`, `c-members`, `c-menu`, `c-confirm` and `c-section` patterns; work at phone width and without scripting beyond the menu's.
**Must not:** add a token or a class; state anything of another member's own collection.

## Design and Contracts

### Data Model

No change. `memberships.role` (`manager` or `member`, checked by the database) is the only column a role change writes.

### Interface Contracts

| Request | Does | Answers |
|---|---|---|
| `GET /household/members/:member_id/promotion/new` | The Make manager confirmation | 200; 303 to the household page for another manager; 404 |
| `POST /household/members/:member_id/promotion` | Promote | 303 to the household page (no message for a member who is already a manager); 404 |
| `GET /household/membership/demotion/new` | The step-down confirmation, or the only manager's refusal | 200; 303 to the household page for a plain member or a person alone |
| `POST /household/membership/demotion` | Step down | 303 to the household page (no message for a plain member or a person alone); 303 to the confirmation's address for the only manager |

All need a sign-in and are CSRF-protected; none counts in the join's attempt limit; none carries a drawn-for kind or acts on a collection (spec 123 decision 7). A member is named by a user's id, looked up only among the members of the signed-in user's own household, as the removal does.

## Non-Functional Requirements

### Performance

The household page still makes a fixed number of queries.

### Security

Decisions 2, 3 and 9. Every check is made again inside the write. A role gives no view into anyone's collection.

### Reliability

Each write is one row in one transaction; a failure changes nothing. No migration, and the next release's upgrade seed (`script/upgrade/seeds/next.rb`) is unchanged: there is no new table or column for it to cover.

### Hosted door

Nothing new is stored. No admin page changes.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| "Make Sam a manager" is sent twice | The first promotes; the second is sent to the household page with no message |
| Two managers promote Sam at once | One promotes; the other is sent to the household page with no message |
| Sam is promoted while another manager's Remove confirmation is open | The removal is 404 (a manager can't remove a manager) |
| Sam leaves or is removed while the Make manager confirmation is open | The promotion is 404 |
| "Stop being a manager" is sent twice | The first steps down; the second is sent to the household page |
| A manager steps down with their Remove confirmation open in another tab | Its button is 404 |
| A busy database past its timeout | The write fails whole; nothing changes |

## Supersedes

- [Spec 122](../122-leave-or-be-removed/spec.md), in part: decision 4 and AC-1.6's "no Leave section" for the only manager, ruling P2's page (not its rule that they can't leave), and decision 6's "for a manager when another manager exists" (decision 6 here, P1); and AC-2.1's "their own row and another manager's row have none", for the own row beside another manager.
- [Spec 113](../113-households-design-system/spec.md), in part: decision 8's Make manager sentence (decision 4 here, P2), and its refusals gain the step-down one (decision 7, P3). With P1 as built, spec 122's own supersession of spec 113 decision 6 ("no Leave section for the only manager") ends, and decision 6's state 3 stands again.

It closes both things spec 122 left owed to #383 ("Contracts for later issues"): (a) the link to the refusal (decision 6); (b) the leaving of a manager beside another manager, proved through the app with "Make manager" (AC-3.2). Spec 122's O1 to O6 were owed to #384, not to #383, and are not this spec's.

No shipped spec's text is edited; `docs/specs/README.md` records both directions.

## Documents that change

- [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md): role changes, the delete's read and a withdrawal's read inside its write; the page table and the only manager's Leave section; "no role can be changed"; the three remedies for a manager who can't be deleted; a promotion beside a removal as the requests that name a user; the two households with one name, now reachable.
- `.claude/rules/multi-tenancy.md`: a promotion names a member by user id too.
- `docs/design-system/components/HouseholdPage.md` and its two previews: the roles are live; the new Make manager sentence; the step-down refusal, which they don't draw yet; state 3 for an only manager; the two-manager part, which still draws a removal on another manager's row, against spec 122 ruling P1. The design system's proof spec changes with the previews. The design-system README's "What is live".
- `CLAUDE.md`'s Project Status.
- Every comment that becomes false, among them those of `config/routes.rb`, `HouseholdsController`, `ShowsHousehold`, `households/_leave` and `_members`, `Membership`, `User`, `Household::Invitation.create_or_keep_by!` and `Households::InvitationsController`.

**Accepted limits:** a stepped-down manager may still know the live code, which works once and for at most 7 days; a manager can't take the role back from someone they promoted; and spec 122's limit becomes reachable, that a manager who hands on and leaves, or is removed after stepping down, keeps the old household's name on their new one, so two households can be called "Ada's household" until #555 lets one be renamed.

## Open Questions

None. P1 to P3 above were ruled by the maintainer, 2026-12-25.

## Out of Scope (Future Considerations)

- Removing or demoting another manager.
- Withdrawing the code when a manager steps down.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-25 | First draft from #383, specs 090, 113, 120, 122 and 123 and ADR 0030; routing (architectural, no ADR) confirmed by the coordinator; P1 to P3 on the recommendations |
| 0.2.0 | 2026-12-25 | Review round 1 (Fable; approve with changes: 0 blocking, 1 major, 9 minor, 3 nits, 3 questions) fixed: the admin's delete reads past the query cache, with criteria; withdrawing a code reads the role in its write; the model object named; a promotion of a manager is sent to the page quietly; the joined date on the Make manager confirmation (P2); supersessions, documents and limits completed |
| 0.3.0 | 2026-12-25 | Review round 2 (Fable; approve: 0 blocking, 0 major, 2 minor, 4 nits) fixed: the quiet answer to a promotion scoped to a manager's and moved to decision 2; a criterion for a withdrawal that reads its role in its write (AC-2.11); AC-4.1, AC-2.3, P2 and the limit sharpened. No third round |
| 0.3.1 | 2026-12-25 | P1 to P3 ruled by the maintainer, each as recommended; no behaviour changed |
