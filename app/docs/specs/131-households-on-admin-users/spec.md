# Feature 131: Households on the Admin Users Page

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-25 (one review round); P1 to P3 ruled by the coordinator as written, the maintainer may veto before the merge
**Version:** 1.0.0
**Created:** 2026-12-25
**Branch:** `131-households-on-admin-users`
**Issue:** [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389), households lane
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md), [spec 113](../113-households-design-system/spec.md) (decision 9, ruling 7: the words), [spec 120](../120-join-household-with-code/spec.md) (decision 14), [spec 122](../122-leave-or-be-removed/spec.md), [spec 123](../123-household-shared-collection/spec.md) (decision 11, the household collection)
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

## Problem

Several people can share one household since spec 120, and an admin who creates and deletes users can't see who shares one with whom, or how much a household collection holds. Deleting a household's only member also deletes the household, and the confirmation doesn't say so. The admin page also calls a user without the admin flag "Member", which is now a household role's word.

> **Terms.** *Household collection*: the household's one shared account (spec 123). *Household copies*: the sum of the copies of the lots in it, in deck zones included, proxies excluded. *Empty*: a household collection that holds nothing, with no copy, place, deck or wish (spec 123, "holds something"); 0 copies is not the same as empty. *Listed household*: one that has a household collection. *Only member*: a user whose household has no other membership.

## Decisions

P1 to P3 are product calls, ruled by the coordinator at Gate A on 2026-12-25 as written here; the maintainer may veto them before the merge.

1. **Two places (P1).** The users table gains a "Household" column with the name of each user's household, followed by a muted "only member" when the user is alone in it. The mark tells "Ada's household" of someone alone from a shared one of the same name. Under the table a section, "Households", has a table with the columns "Household", "Members" and "Household copies", one row per listed household. A count is read there once per household, and two households with the same name (spec 122, an accepted limit) are told apart by their members.
2. **Which households are listed (P2):** those with a household collection, which is every household of two or more and a household of one that had company (spec 123 decision 1). With none, the page has no "Households" section. Every user's row names their household either way, on an instance where no one shares one too.
3. **Order:** households by name, without regard to case, letters outside ASCII included, then by id; members in the household page's order (the membership's date, then its id), written "Ada", "Ada and Sam", "Ada, Sam and Noor". Every member is named.
4. **"User", not "Member"** (spec 113 ruling 7): the role of a user without the admin flag, in the column and in the line under the name.
5. **What a delete says about the household.** Deleting the only member of a household whose household collection is empty or missing: the confirmation's paragraph gains "Bo is the only member of Bo's household, so the household is deleted too." before "It can't be undone." The two refusals keep their ruled words: the only manager of a household with others (spec 120 decision 14, P7), which is right whether a household can have one manager or several (#383), and the only member of one whose household collection isn't empty (spec 123 decision 11).
6. **No sentence otherwise (P3).** Deleting a member of a household with others who is not its only manager is confirmed in today's words: the household and its collection stay.

**Accepted limits.**

- Two households of two or more with one name and members with the same names can't be told apart until a household can be renamed (#555).
- A household collection with a place, a deck or a wish and no copy shows "0" and still refuses its only member's delete. The admin sees counts of copies only, so the page doesn't say what it holds.
- The confirmation says what was true when it was drawn. If the household changes before the button is pressed (a removal, or with #383 the others leaving), the delete can remove a household the page didn't mention. The two refusals are checked again on the request.

## Acceptance Criteria

### Story 1: An admin sees households

- [ ] **AC-1.1** Given users alone and in households of several When an admin opens the users page Then each user's row names the household they are in, in a "Household" column and in the line under the name that narrow screens show, with "only member" after it for a user who is alone and not for any other.
- [ ] **AC-1.2** Given a household of two whose household collection holds 1,204 copies, some in a deck zone, beside a member's own copies, and a household of one whose household collection holds nothing When the page is opened Then "Households" has one row for each, with its name, its members in decision 3's order and its household copies ("1,204" and "0"); the users table's "Copies" is still each user's own; and a household with no household collection has no row.
- [ ] **AC-1.3** Given no household has a household collection When the page is opened Then it has no "Households" section.
- [ ] **AC-1.4** Given two listed households with the same name, and a user with the same name as one of their members who is alone in a household of that name When the page is opened Then each listed household has its own row with its own members and count, and only the user who is alone is marked "only member".
- [ ] **AC-1.5** Given a household collection with a place, a deck with cards and a proxy, and a wish When the page is opened Then `main` shows no place, deck, zone, wish or card name and no count of any of them, proxies are not counted as copies, and nothing in `main` links to a household or a collection.
- [ ] **AC-1.6** Given a user without the admin flag When the page is opened Then their role reads "User", in the column and under the name, and no user's role reads "Member".
- [ ] **AC-1.7** Given a signed-in manager who is not an admin When they ask for the page or a removal page Then 404.
- [ ] **AC-1.8** Given one user alone and one listed household, and then several users alone and several listed households of several members When the page is opened each time Then it runs the same number of queries.
- [ ] **AC-1.9** Given household and user names of 100 characters with no space When the users page and the removal page are drawn 360px and 375px wide, and the users page 700px and 1280px wide Then nothing scrolls sideways, and at 360px each listed household's name, members and copies can be read.

### Story 2: Deleting a user says what happens to the household

- [ ] **AC-2.1** Given an only member whose household collection is empty, or who has none When an admin opens their removal page Then the paragraph reads "This permanently deletes Bo's account and all 2 copies in their collection. Bo is the only member of Bo's household, so the household is deleted too. It can't be undone.", naming the household by its stored name; confirming removes the user and that household, with today's notice.
- [ ] **AC-2.2** Given a member of a household with others who is not its only manager, a second manager included When an admin opens their removal page Then the paragraph says nothing of the household, and confirming keeps the household, its other members and its household collection.
- [ ] **AC-2.3** Given the only manager of a household with others, or the only member of one whose household collection isn't empty (one that holds a place and no copy included) When an admin opens their removal page or sends the delete Then the refusals of specs 120 and 123 are unchanged, word for word, and nothing is deleted.

## Contracts

- **No new route, parameter, column or migration.** `GET /admin/users` and `GET /admin/users/:user_id/deletion/new` keep their gates (admin only; 404 otherwise). No request names a household.
- **Reads, admin only and across accounts on purpose** (tenancy and accounts, "Cross-account reads"). The users page reads every user's membership and household, the ids of the household collections and the grouped sum of copies per account it reads today; of a household collection it reads no lot's card, and no place, deck or wish row. The removal page also asks whether a household collection is empty, as spec 123 decision 11 reads it, and nothing more (hosted-door rule 2; [north star](../../../../docs/north-star.md)).
- **UI:** `c-table` in `.c-collection` and `c-section` as they are; one rule block in `additions.css` so the two admin tables wrap long names; the delete confirmation's `main` gains `c-household`, whose rules wrap a long name (spec 113 decision 6); `AdminUsers.md` shows the markup.
- **Performance:** a fixed number of queries, however many users, households or copies.
- **Hosted door:** no new collector-owned data; cost per account: none.

## Supersedes

Each in part, and for the admin users page and its delete confirmation only:

- [Spec 090](../090-every-user-has-a-household/spec.md) decision 9 (i), AC-4.1 and AC-4.5 (the page says no "household", reads no household table, and its rows are as before), AC-4.4 (the confirmation is as before) and decision 12 with its Security line (no admin page shows a household).
- [Spec 120](../120-join-household-with-code/spec.md) decision 13, AC-3.6 and the Performance line "No page other than the household's and the admin removal page reads a household".
- [Spec 122](../122-leave-or-be-removed/spec.md) AC-3.8 and its Performance line "No other page reads a household table".
- [Spec 123](../123-household-shared-collection/spec.md) AC-1.4 (the page shows each household collection's copy count, and still nothing else of it), decision 4 (an admin sees household names whether or not households show for them) and "The operator gets no new view".
- [Spec 113](../113-households-design-system/spec.md) decision 3, for an admin whose households don't show.
- [Spec 004](../004-design-system-collection/spec.md) AC-5.4: the confirmation of an only member gains a sentence (decision 5).

Shipped examples this changes: `spec/requests/households_reads_spec.rb` (the admin users page leaves the pages that say and read nothing of a household) and `spec/requests/admin/users_spec.rb` (the confirmation's sentence and its `main` classes, and one example's title).

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the admin users page, the cross-account reads, the operator invariant, the glossary's "Member"), the design system's [`AdminUsers`](../../design-system/components/AdminUsers.md) and its Households section, the [specs index](../README.md) (this spec's row and the supersessions, both directions) and `CLAUDE.md`'s Project Status line on what is still to come.

## Out of Scope

- Any admin action on a household: renaming (#555), removing a member, changing a role (#383).
- Roles, join dates or invitation codes on the admin page.
- Listing or opening what any collection holds; a household's places, decks or wishes.
- The words of the two refusals, and the "all 1 copies" of the confirmation's existing sentence.
