# Feature 122: Leave a Household, or Be Removed from It

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-24 (two review rounds, no third); P1 and P2 ruled by the maintainer on 2026-12-24, both as recommended; O3's admin refusal pending the maintainer
**Version:** 0.4.1
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Depends on:** [spec 120](../120-join-household-with-code/spec.md) (joining, the household page), [spec 113](../113-households-design-system/spec.md) (the Leave and Remove actions, their confirmations and words), [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md)
**Branch:** `122-leave-or-be-removed`
**Issue:** [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382), households lane
**Plan:** retired in `c3814782f54b1db83289cfaa01d00cc8c7726ef1`; read it with `git show c3814782f54b1db83289cfaa01d00cc8c7726ef1^:./docs/specs/122-leave-or-be-removed/plan.md`
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`release-and-deploy.md`](../../architecture/release-and-deploy.md), [`data-portability.md`](../../architecture/data-portability.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

Since spec 120 a person can join a household and nothing can undo it. A wrong join stays until an admin deletes that user, with their collection, and a release is held until there is a way out. A family also changes: someone moves out, or was added to the wrong household.

This feature lets a member leave their household and lets a manager remove a member. Either way the person keeps their own collection, unchanged, in a new household of one, from which they can join again.

> **Terms.** *Household of one*, *manager*, *plain member*, *membership*: spec 090's. *Alone*, *joiner*, *code*: spec 120's. *Leaver*: the person leaving. *Removed member*: the person a manager removes. *Departure*: either. *Old household*: the one departed from. *Household collection*: the household's shared account, which #384 makes and which does not exist yet.

## Goals

- A member of a household with others leaves it, and a manager removes a plain member, each after a confirmation, in one write.
- Nothing of the departed person's own collection changes, and they can join a household again.
- A removed member is told, once.
- A household never loses its last manager.
- The release hold of spec 120 ruling P6 is lifted.

## Non-Goals

- The manager role toggle, "Make manager" and "Stop being a manager" (#383).
- The household collection, its switch, a session's working collection and the export format (#384). The issue's clauses about it are written down here as owed (Owed to #384).
- Renaming a household ([#555](https://github.com/plainprogrammer/wyrmshoard/issues/555)); moving copies (#385 to #387); the admin users page's household columns (#389).
- Telling the other members that someone left, a history of departures, and email.
- Changing what deleting a user does.

## Users and Context

**Primary users:** the maintainer's family: a manager who removes a wrong or departed member; a member who leaves.
**Secondary users:** an admin, who can delete users.
**Usage context:** rarely, from the household page, often on a phone.
**User mental model:** "They're out of our household. Their cards went with them."

## Decisions

1. **A departure is a move to a new household of one,** in one write: the membership is replaced by one in a new household, named from the person's current name by spec 090 decision 2, with role `manager`; their account moves there. The old household keeps its name, its other members and its invitation code. Of the rows that remain, only the departed account's `household_id` and `updated_at` change, and for a removal the removed `users` row's notice (decision 7) and `updated_at`. No other collector-owned row is written and no session is written or ended (#384 may change that: Owed O1).
2. **A member of a household with others may leave it, unless they are its only manager.** A person alone has nothing to leave.
3. **A manager may remove a plain member of their household.** Not themselves (that is leaving) and not another manager (ruling P1): a manager goes by their own act. Nobody else may remove anyone.
4. **The only manager of a household with others sees no Leave section** (ruling P2). The refusal "You're the only manager" / "Make another member a manager before you leave." answers its address, so a household never loses its last manager; #383, which makes a second manager possible, says when to link to it (Contracts).
5. **Each departure takes two steps:** a confirmation page, then its button, which is a danger button and sends a `DELETE`. The words are spec 113 decision 8's, without their household-collection halves (spec 113 decision 6):

   | | Heading | Sentence | Buttons | `<title>` |
   |---|---|---|---|---|
   | Leave | Leave Ada's household? | You keep your own collection, 1,204 copies. | Leave household, Cancel | Leave household |
   | Remove | Remove Sam from Ada's household? | Sam keeps their own collection. Sam joined 12 December 2026. | Remove Sam, Cancel | Remove Sam |

   The count is the reader's own copies ("1 copy" for one); with none, the sentence is "You keep your own collection." No page shown to one person states a figure from another's collection. Both are detail pages whose back arrow goes to the household page, as is the only manager's refusal, titled "You're the only manager". Back to a confirmation after the departure behaves as after any removal in the app.
6. **The page.** For a manager, each plain member's row gains a menu, "Actions for Sam", holding "Remove from household". A household with others gains, last, a "Leave" section ("You keep your own collection." and "Leave household") for every plain member, and for a manager when another manager exists. A household of one has neither. After a departure the page follows the member count: a household left with one member is drawn as a household of one (its stored name stays and is not shown).
7. **A removed member is told once,** with the alert "You're no longer in Ada's household." The name is kept with the user, so it survives a sign-out. It is shown on the first page with a status line that the person is served after the removal, on whichever device asks first:
   - **A page with a status line** is a full page drawn for a `GET` the person's browser sends to show it: not a `HEAD`, a redirect, a Turbo frame's request, a form's answer or the scanner.
   - **Never on a prefetch.** Turbo shows a clicked link's prefetched response without asking again, so a prefetched page neither shows the alert nor uses it up, and a prefetched page drawn for a person owed it turns link prefetch off. A removed member whose first click was already prefetched sees it on the page after, at the latest. This is a known departure from spec 113 decision 8's "next page", accepted at Gate A: the alert is shown once, possibly on the second page.
   - **Claimed once.** The request that clears the stored name is the one that shows it: one conditional update, so two tabs don't both show it. A busy database shows nothing and leaves it owed.
   - **Where it stands.** Its own line in the status line, above the page's own result line or alert, which stays with its Undo. It is `data-turbo-temporary`, so Back doesn't show it again. A page that refreshes itself (the admin jobs poll) takes it away with its next refresh, as it does any result line.
   - Leaving sets no alert: the leaver gets "You left Ada's household." on the household page they land on.
8. **The write reads its own preconditions.** Who is a member, who is a manager and who else is in the household are read inside the write's transaction, past the query cache. Writes are serialized, so of two managers who leave at once one is refused, and a person who has already gone is not moved twice.
9. **An admin's delete is unchanged here** (spec 090 decision 7, spec 120 decision 14; Owed O2 amends it): it deletes the user's own collection and takes them out of their household; a household with other members stays; the only manager of a household with others is refused. A manager can now remove the others, which makes that manager deletable without deleting anyone else.

## Rulings

The maintainer ruled on 2026-12-24, on both as this spec recommended.

| # | Question | Ruling | Over |
|---|---|---|---|
| P1 | May a manager remove another manager? | No, only a plain member; a manager goes by their own act (decision 3) | Yes |
| P2 | What does the only manager of a household with others see, before #383? | No Leave section; the refusal exists behind the address with spec 113's words, and #383 decides when to link to it (decisions 4, 6) | The Leave section of spec 113 decision 6, leading to the refusal |

## User Stories

### Story 1: A member leaves

**As a** member **I want** to leave a household **so that** I'm on my own again, with my cards.

- [ ] **AC-1.1** Given a plain member of a household with others When they open the household page Then its last section is "Leave" with "You keep your own collection." and a "Leave household" link.
- [ ] **AC-1.2** Given that member When they follow the link Then a page asks "Leave Ada's household?" with decision 5's sentence (their own count, or no count with no copies), a "Leave household" danger button and "Cancel" back to the household page, and nothing is written.
- [ ] **AC-1.3** Given that page When they press "Leave household" Then they land on the household page (303) with "You left Ada's household."; the page is a household of one; they are the manager of a new household named for them; their account is in it; the old household keeps its name, members and live code.
- [ ] **AC-1.4** Given a leaver with lots, places, decks, proxies, wishes, a saved currency, working state and sessions When they leave Then each of those rows and their `users` row is unchanged, their account's row differs only in its household and update time, their export differs only in its timestamp, they stay signed in, and the old household's members get 404 for each of their records as before.
- [ ] **AC-1.5** Given a person who has left When they enter a live code of another household, or a new one of the old household Then they join it as spec 120 says.
- [ ] **AC-1.6** Given the only manager of a household with others When they open the household page Then it has no Leave section; and when they ask for the leave page Then it says "You're the only manager", "Make another member a manager before you leave." and "Back to the household", with no leave button.
- [ ] **AC-1.7** Given that manager When a leave request arrives anyway Then it answers 303 to the leave page, and nothing is written.
- [ ] **AC-1.8** Given a household with two managers and a member When one manager leaves Then they are in a household of one and the other manager remains; and when the other then tries to leave Then AC-1.7's answer.
- [ ] **AC-1.9** Given a person who is alone When they ask for the leave page or send a leave request Then they are sent to the household page, and nothing is written.
- [ ] **AC-1.10** Given a departure that fails after the membership is replaced or after the account is moved Then the membership, the account, both households and the notice are as before, and no new household is left.

### Story 2: A manager removes a member

**As a** manager **I want** to remove a member **so that** a wrong join or a departed person is out of our household.

- [ ] **AC-2.1** Given a manager of a household with a plain member When they open the household page Then that member's row has a menu "Actions for Sam" with "Remove from household", and their own row and another manager's row have none.
- [ ] **AC-2.2** Given the menu When they follow "Remove from household" Then a page asks "Remove Sam from Ada's household?" with "Sam keeps their own collection. Sam joined …", a "Remove Sam" danger button and "Cancel", states nothing of Sam's collection, and nothing is written.
- [ ] **AC-2.3** Given that page When they press "Remove Sam" Then they land on the household page (303) with "Removed Sam from the household."; Sam is the manager of a new household of one named for Sam, with Sam's account in it; the manager's household keeps its other members and its live code.
- [ ] **AC-2.4** Given a removed member with everything of AC-1.4 When they are removed Then all of it is unchanged but for their account's household and update time and their `users` row's notice and update time, and they stay signed in.
- [ ] **AC-2.5** Given a plain member, an admin who is one included When they ask for a removal page or send a removal Then 404 and nothing is written, and their household page has no row menu.
- [ ] **AC-2.6** Given a manager When a removal names a user of another household, themselves, another manager, an id no user has, one that isn't digits only, or a member who has already gone Then 404 and nothing is written.
- [ ] **AC-2.7** Given a removal that carries a household, role or account When it is handled Then they are ignored.
- [ ] **AC-2.8** Given a person who was a manager when the page was drawn and is not when the removal is written Then 404 and nothing is written.

### Story 3: A removed member is told

**As a** removed member **I want** to be told **so that** I know why the household is gone.

- [ ] **AC-3.1** Given a removed member who is signed in When they next open a page that wasn't prefetched Then its status line says, as an alert, "You're no longer in Ada's household.", and neither the page after it nor Back shows it again.
- [ ] **AC-3.2** Given a removed member who was signed out, or whose session expired When they sign in Then the first page with a status line that they are shown says it.
- [ ] **AC-3.3** Given the alert is owed When a request is a `HEAD`, a Turbo frame's, the scanner's, or one answered by a redirect Then the alert is not used up and shows on the next page.
- [ ] **AC-3.4** Given the alert is owed When the browser prefetches a page Then that response neither shows it nor uses it up and turns link prefetch off; and the next page asked for shows it.
- [ ] **AC-3.5** Given the alert is owed and the page has a result line of its own with an Undo Then both show, the alert first, and the Undo works.
- [ ] **AC-3.6** Given two requests of a removed member that would each show it Then one shows it.
- [ ] **AC-3.7** Given a leaver, or anyone who was not removed Then no page of theirs shows the alert.
- [ ] **AC-3.8** Given a signed-in person When a page is drawn, whether or not they are owed an alert Then no query for it names a household table, and one owed nothing costs no query beyond loading the signed-in user.

### Story 4: The rest of the instance holds

**As an** admin and operator **I want** departures to keep the instance safe **so that** households can be released.

- [ ] **AC-4.1** Given a manager who has removed every other member When an admin deletes that manager Then they are deleted as any user, and their household and its code go with them.
- [ ] **AC-4.2** Given a removed member or a leaver When an admin deletes them Then their account, membership and new household go, and the old household is untouched.
- [ ] **AC-4.3** Given any join, departure or delete Then spec 090's invariants hold (every user one membership, every household a manager, every account a household, a personal account's household its user's).
- [ ] **AC-4.4** Given the previous release's data When it is upgraded Then one new, empty column exists and no existing value changes; and when the migration is reversed Then every `users`, `memberships` and `sessions` row is still there (no table is copied). The next release's upgrade seed removes a fourth user, whose alert is owed, and keeps spec 120 AC-4.5's household of two.
- [ ] **AC-4.5** Given an export of a removed member Then the format version is unchanged and the file says nothing of households or the alert; the format document's Coverage lists the column as left out.
- [ ] **AC-4.6** Given household, member and user names of 100 characters with no space When the manager's page with a row menu open, both confirmations, the refusal and the alert are drawn 345px and 361px wide Then nothing scrolls sideways.
- [ ] **AC-4.7** Given a visitor When any departure address is requested Then they are sent to sign in and nothing is written.
- [ ] **AC-4.8** Given `docs/releasing.md` Then spec 120's release hold is gone and the upgrade notes name the migration.

## Functional Requirements

### FR-1: Departures

Decisions 1 to 4 and 8.

**Must:** be one transaction that reads its own preconditions; keep spec 090's invariants; give leaving and removal one model object, with one named place where the household collection's rules go (Contracts).
**Must not:** write any collector-owned row but the account's household and update time, and a removal's notice (decision 1); delete a household; take a household, role or account from a request.

### FR-2: Pages and answers

Decisions 5 and 6, with spec 113's classes and words.

**Must:** use the existing `c-household`, `c-members`, `c-menu`, `c-confirm`, `c-section` and `c-status__message` patterns; work at phone width and without scripting beyond the menu's.
**Must not:** add a token or a class. The one new style is the space between two lines of the status line.

### FR-3: The alert

Decision 7.

**Must:** be shown once, to the removed person only.
**Must not:** replace or hide a page's own message; add a household query to any other page.

## Design and Contracts

### Data Model

One column, `users.removed_from_household` (nullable string): the old household's name (so at most 100 characters), set by a removal and cleared when the alert is shown. It is on `users` because the signed-in user is already loaded on every request, and because it must outlive a sign-out. No request parameter sets it; a backup holds it and a restore keeps it. Clearing it writes that column alone, in one bare conditional update (the plan's comment says why it skips the model). The migration adds it, and removes it again, with SQLite's own `ALTER TABLE` (its reverse step is that statement, not Rails' `remove_column`), so `users` is never copied: a copy inside a migration's transaction would delete every membership through its cascade. No other schema change.

### Interface Contracts

| Request | Does | Answers |
|---|---|---|
| `GET /household/membership/removal/new` | The leave confirmation, or the refusal | 200; a person who is alone is redirected to the household page |
| `DELETE /household/membership` | Leave | 303 to the household page (with no message for a person who is alone); 303 to the leave page for the only manager |
| `GET /household/members/:member_id/removal/new` | The removal confirmation | 200; 404 |
| `DELETE /household/members/:id` | Remove | 303 to the household page; 404 |

All need a sign-in and are CSRF-protected; none counts in the join's attempt limit. The member is named by a user's id, looked up only among the members of the signed-in user's own household; no request names a household or a membership. This amends spec 120's "no request names a user" and `.claude/rules/multi-tenancy.md`'s "name none in a request" for a household action (spec 113, Design and Contracts).

### Contracts for later issues

- **One model object departs a person,** `Household::Leaving`, for leaving and removal alike, and it shares the replacing of a membership with `Household::Joining`.
- **The named place:** one method of it, `leave_household_collection`, is called inside every departure's write before the membership moves. Today it does nothing. The household collection's departure rules go there and nowhere else.
- **#383 owes two things.** (a) The link: it decides whether and when the only manager is shown a way to AC-1.6's refusal (ruling P2). (b) The leave path once another manager exists: this spec builds it (the Leave section for a manager beside another manager, and leaving) and proves it with a second manager made through the model (AC-1.8); #383 proves it through the app, with its own "Make manager".

### Owed to #384

The issue's clauses about the household collection can't be built or tested without it. **Whichever of spec 122 and spec 123 (#384) merges second builds these.** Each is a criterion, cited as "spec 122 O1" and so on, with its example.

| # | Rule | Example to add |
|---|---|---|
| O1 | A person who departs no longer sees or changes the household collection, on any of their sessions: each is in their own from its next request. A session that was working in the household collection says "You're now in your collection." with that request. It is decided per session, apart from decision 7's once-per-person alert: beside it (spec 113 decision 8) or, when another device has used it up, alone. The leaver's line is "You left Ada's household. You're now in your collection.", and their other sessions that were in the household collection get the fallback sentence alone. Goes in `leave_household_collection`, which may then write the departed user's sessions | Sam has two sessions, one working in the household collection; Ada removes Sam. The session in Sam's own collection asks first: its page says "You're no longer in Ada's household." and the other's next page says "You're now in your collection." and shows Sam's own; a household-collection record is 404 to Sam on both |
| O2 | A departed person's working state held by session in the household collection (bulk selection, pending Undo, Got it) is 404 to them | Sam's pending bulk-removal Undo of household copies, sent after Sam is removed, is 404 and restores nothing |
| O3 | **Pending the maintainer's ruling** (put to them by the coordinator, 2026-12-24). A household whose collection holds anything (a copy, a deck, a place or a wish; spec 113 ruling Q2) is not dissolved. A departure never dissolves one, since someone stays. The two writes that can: a join by its only member is refused with spec 113's "The household collection isn't empty"; an admin's delete of its only member is refused, on the removal page ("Ada can't be deleted yet", "Ada is the only member of a household whose household collection isn't empty.", "Back to users") and on the request, with nothing deleted. This amends decision 9 and AC-4.1. An empty household collection goes with its household on both writes: today the admin's delete ignores the model's refusal to destroy a household that holds an account, which would leave a household with no member | A household of one whose household collection holds a copy: entering another household's code is refused and nothing is written; the admin's delete of that user is refused and both collections stay. With the household collection empty, both succeed and no household or shared account is left behind |
| O4 | A household of one whose household collection holds something still shows it, so it can be moved or removed (spec 113 ruling 6 as widened by Q2). Its household page is spec 113 decision 6's state 2 (the name, one member row, the code, "Join a household"), which replaces decision 6 above for it; no Leave section | Ada removes Sam, the only other member, while the household collection holds a copy: Ada's pages still carry the switch and the household page shows the household's name; after the copy is removed and Ada switches to their own, both are gone |
| O5 | The two confirmations gain their household-collection sentences and counts (spec 113 decision 8) | Leave names the household collection's copies, "… which stays with the household."; Remove says "… and nothing in it changes." |
| O6 | The household a departure makes is made by the same rule as a new user's, so whatever a new user's household gets from #384, a departure's gets | After leaving, the leaver's household has what a new sign-up's household has |

## Non-Functional Requirements

### Performance

The household page still makes a fixed number of queries, however many members. No other page reads a household table.

### Security

Decisions 2, 3 and 8. A departed person's collection stays private by the rule that exists (`Current.account`), and departing gives nobody a view into anybody's collection. The admin flag gives nothing on the household page.

### Reliability

A departure that fails changes nothing. The migration adds one nullable column and runs unattended from any earlier release.

### Hosted door

Stored per user: at most one household name, until it is shown. No admin page shows it.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| "Leave household" or "Remove Sam" is sent twice | The first departs; a second leave finds the person alone (AC-1.9); a second removal is 404 |
| The member leaves while the manager's confirmation is open | The removal is 404; nothing is written |
| Two managers leave at once | One leaves; the other is refused as the only manager |
| A removed member's open form is sent afterwards | It acts on their own collection, as it did before: no household data is in it until #384 |
| Back to the removal confirmation after removing | As after any removal in the app: the page as it was, whose button is then 404, or the 404 itself |
| A removed member joins again before seeing the alert | Both lines show on one page; accepted |
| A busy database past its timeout | The write fails whole; nothing changes |

## Supersedes

- [Spec 120](../120-join-household-with-code/spec.md), in part: decision 9's "the one place a membership is replaced" (a departure replaces one too); decision 11's, AC-3.3's and AC-3.4's "no Leave section, row menu"; Interface Contracts' "none takes a household, membership or user id" (a removal takes a user id); ruling P6's release hold and the accepted limit that a manager can't remove a wrong joiner.
- [Spec 090](../090-every-user-has-a-household/spec.md), in part: decision 3 and AC-2.4 (a membership is also replaced by a departure), decision 1 and FR-1's "`users` gains nothing", and the Non-Goal of moving a user between households.
- [Spec 113](../113-households-design-system/spec.md), in part: decision 6's Leave section is not shown to the only manager (ruling P2); decision 8's "next page" for the removed member's alert is, at the latest, the second page (decision 7, accepted at Gate A).

No shipped spec's text is edited; `docs/specs/README.md` records both directions.

## Documents that change

The area docs [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (departures, the alert, the accepted limits), [data portability](../../architecture/data-portability.md) (the column left out) and [release and deploy](../../architecture/release-and-deploy.md) (the upgrade seed); `.claude/rules/multi-tenancy.md`; `docs/releasing.md`; the [export format](../../export-format/README.md)'s Coverage (one left-out row) with `spec/export_format_document_spec.rb`'s list; `docs/design-system/components/HouseholdPage.md`, `StatusMessage.md`, `StatusAction.md` and `docs/design-system/README.md`'s Households section; `CLAUDE.md`'s Project Status; and the comments that become false in `config/routes.rb`, `HouseholdsController`, `Membership` and `Household::Joining`.

**Accepted limit:** a manager who leaves a household keeps the old one's name on their new one, so two households can be called "Ada's household" (#383 makes that reachable; renaming is #555).

## Open Questions

None.

## Out of Scope (Future Considerations)

- A notice to the remaining members when someone leaves.
- Withdrawing a household's code when a manager leaves it.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-24 | First draft from #382, specs 090, 113 and 120 and ADR 0030; routing (architectural, no ADR, a column on `users`) confirmed by the coordinator; P1 and P2 on the recommendations |
| 0.2.0 | 2026-12-24 | The maintainer ruled P1 and P2 as recommended; the pending marks cleared, and what #383 owes written out |
| 0.3.0 | 2026-12-24 | Review round 1 (Fable; approve with changes: 0 blocking, 4 major, 11 minor, 4 nits, 3 questions) fixed: the alert on prefetched pages, Turbo's cache, two tabs and a busy database; the migration copies no table; the owed rules are per session, complete on the admin's delete, and six in number; the Leave sentence with no copies; answers, supersessions and documents. The three questions are decided as recommended |
| 0.4.0 | 2026-12-24 | Review round 2 (Fable; approve: 0 blocking, 0 major, 6 minor) fixed: wording of FR-1, AC-3.1, the refusal's title, which pages turn prefetch off, how the notice is cleared and the migration reversed, O1's example. No third round |
| 0.4.1 | 2026-12-24 | Gate A: approved; the departure from spec 113's "next page" written down; O3 marked pending the maintainer. No behaviour changes |
