# Feature 120: Join a Household with an Invitation Code

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-24 (two review rounds, no third); P1 to P7 pending the maintainer's ruling
**Version:** 0.4.0
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md) (every user has a household), [spec 113](../113-households-design-system/spec.md) (the household page, its words and CSS), the [households design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md) (decisions 9 to 12)
**Branch:** `120-join-household-with-code`
**Issue:** [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381), households lane; [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382) to [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389) build on it

---

## Problem Statement

A family is several people, and each is today alone in a household of one that nothing shows. The households lane needs them in one household before anything can be shared: a shared collection, moves between collections and borrowing all start from "these people are together". The app sends no email, so joining has to work with something a manager passes on themselves.

This feature lets a manager create an invitation code, lets a signed-in person who enters it join that household with their own collection, which stays private and unchanged, and gives every member a page that says who is in the household.

> **Terms.** *Household of one*, *manager*, *plain member*, *membership*, *personal account*: spec 090's. *Invitation code* (*code*): the short secret a manager creates and passes on. *Live code*: a code that exists and has not expired. *Inviting household*: the one a code belongs to. *Joiner*: the signed-in person who enters a code. *Alone*: the only member of their household.

## Goals

- A manager can create a code, see it, and withdraw it; it stops working by itself.
- A signed-in person who is alone joins the inviting household with a code, in one write, and keeps their collection exactly as it was, private.
- Every member sees who is in the household and their roles; a household of one sees only "create a code" and "enter a code".
- A code cannot be guessed in practice, and trying many is refused.

## Non-Goals

- Leaving or removing a member (#382), the manager role toggle (#383), the shared collection, its switch bar and the account menu's "Working in:" line (#384). Nothing of them shows.
- Renaming a household (**pending ruling P5**; no households issue names it, and `HouseholdPage.md` leaves it to the issue that builds the page).
- A code that creates a user (**pending ruling P1**): a person needs a user first, made by an admin or by open sign-up.
- Email, invite links, a code in a URL.
- A member limit, in either hosted mode; plan limits are #394's.
- Carrying a household or a code in an export; raising the format version.
- The admin users page's household columns (#389).

## Users and Context

**Primary users:** the maintainer's family: one adult who manages, others who join.
**Secondary users:** an admin, who creates the users and can delete them; an operator who restores a backup.
**Usage context:** once per person. The manager reads the code off their screen or pastes it into a message; the joiner types or pastes it on their own, often on a phone.
**User mental model:** "I give you a code, you're in our household, your cards are still yours."

## Decisions

Decisions marked **pending** follow this spec's recommendation until the maintainer rules (Pending rulings).

1. **A code.** Eight symbols drawn with a cryptographically secure random source from the 32 symbols `0123456789ABCDEFGHJKMNPQRSTVWXYZ` (no I, L, O or U), shown as two groups of four with a hyphen (`K7QM-4TXB`): 32^8, about 1.1 × 10^12. What is entered is read forgivingly: every character that is not a letter or a digit is dropped (spaces, hyphens and dashes of any kind, a pasted line break), case doesn't matter, `O` reads as `0`, and `I` and `L` read as `1`. What is then not eight symbols of the alphabet is not a code and is not looked up. The field asks for capitals and no autocorrection or spelling marks.
2. **A code lasts 7 days (pending, P2):** it is live while the time is before its expiry, 7 days after its creation.
3. **A code works once (pending, P3).** The join that uses it removes it.
4. **One code per household.** While a live code exists, a request to create keeps it, so a double submit or a second tab never changes a code already passed on; it returns to the page with no result line. An expired one is replaced. Withdrawing removes it. A code goes with its household.
5. **A code is stored as it is, not as a digest,** because the manager's page shows it again. It is short-lived and single-use, and a person who can read the database can already read everything a code would give. The column and the request parameter are both named `invitation_code`, and that name is a filtered parameter, so the code appears in no log: not in the request's parameters, not in a logged SQL bind, not in a record's `inspect`. The household page and the confirmation are sent `no-store` and ask Turbo not to keep a snapshot, so a withdrawn or used code doesn't come back on Back.
6. **Only a manager** creates, sees or withdraws a code. A plain member's request is a 404.
7. **Joining takes two steps:** entering a code shows the confirmation "Join Ada's household?"; its button joins. Neither step puts the code in a URL. The code form is a full-page submit (it opts out of Turbo, which would not draw a 200 answer to a form, as the import preview's does); Back or reload, which ask for the confirmation's address with a GET, lands on the household page: nothing is read, joined or counted.
8. **Only a person who is alone can join (pending, P4).** Joining another household means leaving your own, and leaving is #382's. So a person whose household has other members, manager or plain member, is refused: "Nothing was changed. You're already in a household with other members." The refusal is decided before the code is read, so it says nothing about the code and doesn't use it up. The page of such a household has no code field (spec 113 decision 6).
9. **The join is one write,** done by one model object that #382 reuses. In one write transaction: whether the joiner is still alone and whether the code is still live are both read again; the joiner's membership is replaced by a new one in the inviting household, role `member`, dated now; their account moves to that household; the household they left, now empty, is removed with any code of its own, and a removal the model refuses raises, so the whole join rolls back; the used code is removed (decision 3). This is the one place a membership is replaced, the exception to spec 090's rule that a membership goes only with its user. Of the rows that remain, only `accounts.household_id` and `accounts.updated_at` change; the `users` row and every collector-owned row are not written. Writes are serialized, so of two joins with one code exactly one succeeds, and a household can't gain a member between the check and the move.
10. **Trying many codes is refused.** The checks of both steps run in this order: sign-in, the limit, whether the person is alone, reading what was entered, the lookup. Every request to either step that passes sign-in and the forgery check counts, whatever its answer, in one count shared by both: at most 10 per signed-in user and at most 30 per client address within 3 minutes. Past it the answer is 429, the household page with "Too many attempts. Try again in a few minutes.", and no code is looked up. Both steps use the framework's rate limit under one shared scope, counted where the sign-in limit's counts are and reset the same way; the suite clears them before request and system examples. The chance that guessing finds a code is about (attempts × live codes on the instance) ÷ 32^8: one address has about 100,000 attempts in a code's 7 days, and addresses and users add up (a 30-day ruling on P2 would make it about 430,000).
11. **The household page** is at its own address, needs a sign-in, and names no household, membership or user in any request. What it holds here is spec 113's decision 6 less what later issues build:

    | State | Holds |
    |---|---|
    | A household of one | Title "Household"; "Your collection is private. In a household, each person keeps their own."; "Invite someone" (the create button, or the code, its expiry and "Withdraw code"); "Join a household" (the code field and "Join") |
    | Two or more, a manager | Title the household's name; "2 members"; Members; "Invitation code" (create, or code, expiry and withdraw) |
    | Two or more, a plain member | Title the household's name; "2 members"; Members |

    The lead sentence drops spec 113's ", and everyone shares one more", which is not true until #384 makes a household collection; #384 restores it, by spec 113's own rule that sentences about the household collection wait for it. A member row is the name, "(you)", a "Manager" or "Member" tag and "joined 12 December 2026", ordered by membership date and then by the row's id. The date is the membership's, UTC: for someone who never joined by a code it is the day their household was made, which on an upgraded instance is the day of that upgrade. No email address and no count of anyone's copies is on the page. No Leave section, no row menu, no Rename.
12. **The expiry's words** are "Works once, until 31 December 2026 at 14:05 UTC." beside the code.
13. **"Household" is in the account menu, first, and in More, between Wishlist and Currency,** for every collector (spec 113 ruling 3). The link is static: no other page reads the household to draw it.
14. **An admin can't delete the only manager of a household that has other members** (spec 090 decision 7, now reachable). The user's removal page says so instead of offering the button: the heading "Ada can't be deleted yet", the sentence "Ada is the only manager of a household with Sam and Noor, and a household needs a manager." (**pending, P7**: the other members' names, in the order of decision 11: "Sam"; "Sam and Noor"; with three or more, "Sam, Noor and 3 others", so the sentence stays short enough to carry to the next page), and "Back to users". A delete request that arrives anyway changes nothing and returns to the users page with that sentence. Plain members are deleted as before.
15. **A restore ends every code,** as it ends every session, so a withdrawn or used code can't come back from a backup. A backup made before this feature has no codes to end, and its data is restored and refused as before. Every restore's report says codes are gone. The backup format version stays 2.

## Pending rulings

Each is put to the maintainer with these recommendations.

| # | Question | Recommended and built on | Over | What a different ruling changes |
|---|---|---|---|---|
| P1 | Can a code create a user while sign-up is closed? | No | A sign-up page that takes a code | A new story, and decision 10: guessing becomes possible without an account, so the per-user limit, its arithmetic and AC-1.7 change |
| P2 | How long does a code last? | 7 days | 24 hours; 30 days | Decision 2's one constant, and decision 10's arithmetic |
| P3 | How often does a code work? | Once. A family of four is then three rounds of create, pass, join, one after another | Until it expires or is withdrawn | Decisions 3, 9 and 12, AC-2.2, AC-2.5, AC-2.8, and the Security section's accepted limit grows |
| P4 | Can a person whose household has other members join another? | No, until they can leave (#382) | Yes for a plain member, or when another manager remains | Decisions 8 and 9 (a household not removed, the last-manager refusal), AC-2.7, and a code field on states spec 113 draws without one |
| P5 | Does this page ship Rename? | No; file an issue | A one-field form for managers, as spec 113 draws it | A new story |
| P6 | May a release hold joining before leaving and removal (#382) exist? A wrong joiner can't be undone until then | No: a hold in `docs/releasing.md`, as for #490 | Release, with the confirmation saying leaving comes later; release as written | One paragraph of `docs/releasing.md`, or one sentence on the confirmation |
| P7 | What does the admin's refusal (decision 14) say? Until #382 or #383 the one way forward is to delete the other members, with their collections | It names the other members, as the design's admin page will show households (#389) | The count of them; neither | Decision 14's sentence and AC-4.1 |

## User Stories

### Story 1: A manager invites

**As a** manager **I want** a code I can pass on and take back **so that** my family can join without email.

- [ ] **AC-1.1** Given a manager whose household has no live code When they open the household page and press "Create an invitation code" Then they return to it (303) with "Created an invitation code.", and "Invite someone" (or "Invitation code") shows the code as `XXXX-XXXX`, the sentence of decision 12 and "Withdraw code".
- [ ] **AC-1.2** Given a code is created Then it is 8 symbols of decision 1's alphabet and its expiry is 7 days after its creation. (That its source is secure is verified by reading.)
- [ ] **AC-1.3** Given a live code When create is requested again Then the code and its expiry are unchanged, the household has one code, and the answer is 303 to the page with no result line.
- [ ] **AC-1.4** Given an expired code When the manager opens the page Then it shows the create button and not the code; and creating makes a new code and removes the old one.
- [ ] **AC-1.5** Given a live code When the manager presses "Withdraw code" Then "Withdrew the invitation code." shows, the create button returns and the code no longer works; and a second withdraw answers the same and changes nothing.
- [ ] **AC-1.6** Given a plain member When they request create or withdraw Then 404 and nothing changes; and no page of theirs contains the code.
- [ ] **AC-1.7** Given no session When any household address is requested Then the request is sent to sign-in and nothing changes; an admin who is a plain member gets AC-1.6's answer.
- [ ] **AC-1.8** Given a create or withdraw that carries another household's id When it is handled Then the id is ignored and only the signed-in user's own household is affected.

### Story 2: A person joins

**As a** signed-in person with a code **I want** to join that household **so that** we are one household and my cards stay mine.

- [ ] **AC-2.1** Given a person who is alone and a live code of another household When they enter it and press "Join" Then a page asks "Join Ada's household?" with "Your collection comes with you and stays private.", "Join household" and "Cancel"; it shows nothing else of that household, and nothing has been written.
- [ ] **AC-2.2** Given that page When they press "Join household" Then they return to the household page (303) with "You joined Ada's household."; their membership is in that household with role `member`, dated now; their account is in it; the household they were alone in, and any code of it, is gone; and the used code no longer works.
- [ ] **AC-2.3** Given a joiner with lots, places, decks, proxies, wishes, a saved currency, working state and sessions When they join Then every one of those rows and their `users` row are unchanged, their account's row differs only in its household and update time, their export is the same but for its timestamp, and the inviting household's members still get 404 for each of their records.
- [ ] **AC-2.4** Given a live code `K7QM-4T0B` When it is entered as `k7qm 4tob`, without the hyphen, with a trailing line break or with a dash pasted from a message Then it is accepted as the same code.
- [ ] **AC-2.5** Given a code that is blank, not eight symbols, unknown, expired, withdrawn or already used When it is entered, or confirmed after it stopped working Then 422: the household page with "That code isn't valid. Ask for a new one." under the field, all alike, and nothing written.
- [ ] **AC-2.6** Given a person who is alone enters their own household's live code Then 422 with "That code is for your own household." and the code still works.
- [ ] **AC-2.7** Given a person whose household has another member, having gained one before the first step or between the two When either step is requested with any text Then they return to the household page with decision 8's alert, nothing is written and no code is used up.
- [ ] **AC-2.8** Given two people who are alone have each reached the confirmation with the same code When one confirms and then the other Then the first joins and the second gets AC-2.5's answer. And given A and B each hold the other's code and confirmation When A confirms and then B Then A is in B's household and B gets AC-2.7's answer, being no longer alone (A's code went with A's old household too), and nothing is written.
- [ ] **AC-2.9** Given the join fails after the membership is replaced, after the account is moved, or when the old household is removed Then the joiner's membership and account, both households and the code are as before.
- [ ] **AC-2.10** Given 10 requests to the two steps by one user within 3 minutes, or 30 from one client address by any users, When the next is made Then 429 with "Too many attempts. Try again in a few minutes.", no code is looked up and nothing is written; after 3 minutes attempts are read again.
- [ ] **AC-2.11** Given either step's request with a code When the logs and the record are read Then neither the request's logged parameters, a logged SQL bind nor the record's `inspect` holds the code.
- [ ] **AC-2.12** Given a join that carries `role`, `household_id` or `user_id` When it is handled Then they are ignored: the role is `member` and the household is the code's.
- [ ] **AC-2.13** Given a household of 7 members When an eighth joins, with hosted mode on or off Then they join.
- [ ] **AC-2.14** Given any step of creating, withdrawing or joining Then no email is sent.
- [ ] **AC-2.15** Given a person has entered a code When they press Back after joining, after "Cancel" or after an error, or reload the confirmation Then they see the household page, never an error page.

### Story 3: Seeing the household

**As a** member **I want** a page that says who is in the household **so that** I know who I share it with.

- [ ] **AC-3.1** Given any collector When they open the account menu or More Then "Household" is where decision 13 puts it and leads to the household page.
- [ ] **AC-3.2** Given a household of one When its page is opened Then its `<title>` is "Household · Wyrm's Hoard", it holds decision 11's first row, and it shows no household name, role or member list.
- [ ] **AC-3.3** Given a household of two or more When a manager opens the page Then the heading and `<title>` carry the household's name, the stats line counts the members, each member has a row as decision 11 says, in its order, and the invitation code section is there; there is no code field, Leave section, Rename or row menu.
- [ ] **AC-3.4** Given the same household When a plain member opens it Then the same without the invitation code section.
- [ ] **AC-3.5** Given two households When a member opens the page Then only their own household's members show, and no email address of anyone.
- [ ] **AC-3.6** Given the collection, the admin users list, More and catalog search, as a collector and as an admin When requested Then "household" appears only in the "Household" links, and no query names `households`, `memberships` or `household_invitations`; sign-in and sign-up hold neither the word nor such a query.
- [ ] **AC-3.7** Given a household name and a member name of 100 characters with no space, and a live code, When the page is drawn 345px and 361px wide Then it does not scroll sideways.
- [ ] **AC-3.8** Given a household of two or more When the collection, a card page, Decks, Locations, the Wishlist, More and the household page are opened Then none shows a collection switch, a "Working in:" line or a move action.

### Story 4: The rest of the instance holds

**As an** admin and operator **I want** deleting, restoring and upgrading to stay safe **so that** households of several people break nothing.

- [ ] **AC-4.1** Given the only manager of a household with another member When an admin opens their removal page, or sends the delete Then decision 14: the words, and nothing is deleted.
- [ ] **AC-4.2** Given a plain member of a household When an admin deletes them Then their account and membership go and the household, its name and its other members stay; and once no other member remains, the manager can be deleted, and the household and its code go with them.
- [ ] **AC-4.3** Given a backup holding a live code When it is restored Then no code exists on the restored instance and the report says so; and a backup made before this feature restores as before.
- [ ] **AC-4.4** Given the previous release's data When it is upgraded Then one new, empty table exists, no existing row changes (`expected_changes.yml` stays empty), and the migration reverses.
- [ ] **AC-4.5** Given the next release's seed (`script/upgrade/seeds/next.rb`) Then through the models a third user joins a seeded user's household by a code and another seeded user's household holds a live code, so the proof carries a household of two across a release; every table holds a row with no seed exception, and the upgrade proof's restore leg allows the restore to empty the new table, in an allowance of its own beside the sessions'.
- [ ] **AC-4.6** Given an export after joining Then the format version is 4 and the file says nothing of households or codes; the format document says so.
- [ ] **AC-4.7** Given any join or delete of this spec Then spec 090's invariants hold (every user one membership, every household a manager, every account a household, a personal account's household its user's).

## Functional Requirements

### FR-1: Invitation codes

A household has at most one code with an expiry (decisions 1 to 6).

**Must:** generate from a secure random source; be unique among codes; expire without a job; go with its household.
**Must not:** appear in a URL or a log; be shown to a plain member; be sent anywhere by the app.

### FR-2: Joining

Decisions 7 to 10.

**Must:** be one transaction that reads its own preconditions; keep spec 090's invariants; count attempts at both steps.
**Must not:** write any collector-owned row but the account's household and update time; take a household, role or user from a request; let a failed attempt say which of unknown, expired, withdrawn or used a code was.

### FR-3: The page and navigation

Decisions 11 to 13, with spec 113's classes and words.

**Must:** use the existing `c-household`, `c-members`, `c-code`, `c-confirm`, `c-tag`, `c-form` and `c-section` patterns; work at phone width.
**Must not:** add a token, or a style that `additions.css` already has.

### FR-4: Delete and restore

Decisions 14 and 15.

**Must:** refuse with words, never an error page.
**Must not:** change what deleting any other user does.

## Design and Contracts

### Data Model

One new table in the primary database, `household_invitations`: `household_id` (required; a foreign key to `households` that deletes the row with its household; unique), `invitation_code` (required; unique; stored without the hyphen), `expires_at` (required), timestamps. No `account_id` and no `user_id`: it is the household's, so it is not tenant-owned and the export's coverage guard doesn't ask for it. At most one row per household; no sweep job, since an expired row is inert and is replaced or removed with its household. No other schema change: the membership's creation date is the date a row shows.

### Interface Contracts

| Request | Does | Answers |
|---|---|---|
| `GET /household` | The page | 200 |
| `POST /household/invitation` | Create or keep the code (manager) | 303 to the page; 404 for a plain member |
| `DELETE /household/invitation` | Withdraw (manager) | 303; 404 for a plain member |
| `POST /household/join_confirmation` (`invitation_code`) | Check the person and the code | 200 the confirmation; 422 the page with the field error; 303 with decision 8's alert; 429 |
| `POST /household/membership` (`invitation_code`) | Join | 303 with the notice; otherwise as above |
| `GET /household/join_confirmation` | What Back and reload ask for | a redirect to the page |

All need a sign-in and are CSRF-protected. None takes a household, membership or user id, so `.claude/rules/multi-tenancy.md`'s "name none in a request" still holds (#382 amends it). Membership and household are read through the signed-in user. The lookup of a live code is the one read that reaches another household, deliberately: it is instance-wide, carries a comment saying why, and is listed with the tenancy area doc's cross-account reads.

### Contracts for later issues

- **#382:** replacing a membership is how a person changes household; leaving reuses the model object of decision 9. A household that keeps members keeps its code.
- **#384:** joining removes the joiner's old household only when it holds no account; the model refuses to remove a household that holds one, so a household of one with a household collection makes the join fail whole until #384 gives it spec 113's refusal. #384 also makes the shared account for households already formed here, and restores the lead sentence of decision 11.
- **#394:** a plan's member limit is checked at decision 9's join.

## Non-Functional Requirements

### Performance

No page other than the household's and the admin removal page reads a household. The household page makes a fixed number of queries, however many members.

### Security

Decisions 1, 2, 3, 5, 6, 8 and 10. Joining gives no view into any member's collection: `Current.account` stays the signed-in user's own (spec 090; ADR 0030). The admin flag gives nothing on the household page. Accepted limit: a manager can't remove a wrong joiner until #382, which decisions 2 and 3 keep unlikely and P6 keeps out of a release.

### Reliability

A join that fails changes nothing. The migration creates one empty table and runs unattended from any earlier release.

### Hosted door

Stored per household: at most one code row. Nothing per account or per lot. No admin page shows a code.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The code is withdrawn or expires between the confirmation and "Join household" | AC-2.5's answer; nothing written |
| The inviting household's only user is deleted while a code is out | The household and code go; the code reads as invalid |
| The joiner's household gains a member between the steps, or while the join is sent | AC-2.7: the join reads it inside its own transaction |
| "Join household" is sent twice (Turbo disables the button while it sends, so this takes a deliberate resend) | The first joins; the second finds the person no longer alone, changes nothing and answers with decision 8's alert |
| A busy database past its timeout | The write fails whole; nothing changes |
| A manager with a code of their own joins another household | Their household and its code are removed |

## Supersedes

- [Spec 090](../090-every-user-has-a-household/spec.md) decision 9 (i), AC-4.1, AC-4.5 and FR-1's "read or write a household in any controller, view or helper" (no page says "household"; no request reads `households` or `memberships`), by spec 113 ruling 3: the menu and More say "Household", and the household pages read and write it. The no-query check stays true, and stays, for the pages it measured (AC-3.6).
- Spec 090 decision 3 and AC-2.4, in part: a membership is now also replaced by joining; and spec 090's Non-Goal of moving a user between households.
- Spec 090 decision 7, in part: a household with several members now exists, and the admin's refusal has words (decision 14).
- [Spec 030](../030-backup-restore/spec.md) decision 3, FR-3 and AC-2.1, in part: a restore also removes invitation codes (decision 15).
- [Spec 031](../031-upgrade-from-previous-release/spec.md) decision 7, FR-4 and AC-6.2, in part: the restore leg's allowance gains the new table (AC-4.5).
- [Spec 113](../113-households-design-system/spec.md) decision 6, in part: the household-of-one lead sentence is shortened until #384 (decision 11).

No shipped spec's text is edited; `docs/specs/README.md` records both directions.

## Documents that change

The area docs [tenancy and accounts](../../architecture/tenancy-and-accounts.md) (its "no invitation" sentence is about email) and [release and deploy](../../architecture/release-and-deploy.md) (the restore, the proof's allowance), [data portability](../../architecture/data-portability.md) and the [export format](../../export-format/README.md) (codes are not carried), `docs/backup-restore.md`, `docs/releasing.md` (Upgrade notes, and P6's hold), `docs/design-system/components/HouseholdPage.md`, `AppHeader.md`, `MorePage.md` and `docs/design-system/README.md`'s Households section (what is now live, the words decided here), `CLAUDE.md`'s Project Status.

## Open Questions

P1 to P7 (Pending rulings).

## Out of Scope (Future Considerations)

- A code that creates a user (P1), self-service sign-up with abuse limits (#396).
- Telling the manager who used a code; a history of codes.
- More than one live code per household.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.4.0 | 2026-12-24 | From the implementation review: Back after a join, a cancel or an error reached a routing error, and a reload does not re-send the code as decision 7 said; the address now redirects to the page (decision 7, AC-2.15, the contracts). Decision 10 says which requests count |
| 0.3.0 | 2026-12-24 | Review round 2 (Fable; approve with changes, no third round: 0 blocking, 1 major, 4 minor, 3 nits) fixed: AC-2.8's mutual case answers as a person no longer alone; no Turbo snapshot of the code; the admin refusal's list of names is capped; the limit's shared scope; the seed joins a third user |
| 0.2.0 | 2026-12-24 | Review round 1 (Fable; 0 blocking, 7 major, the rest minor or nit) fixed: the join reads whether the person is alone inside its transaction; the code form is a full-page submit; the column and parameter are `invitation_code`, filtered; the upgrade proof's seed and restore allowance; the order and count of the limit; input reading; `no-store`; the columns a join writes; the pending table's costs; P6 (a release hold) and P7 (the admin's refusal) added |
| 0.1.0 | 2026-12-24 | First draft from #381, specs 090 and 113 and ADR 0030; routing (architectural, no ADR) confirmed by the coordinator; P1 to P5 on the recommendations |
