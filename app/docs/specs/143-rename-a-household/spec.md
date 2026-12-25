# Feature 143: Rename a Household

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-25 (one review round); P1 to P4 ruled by the coordinator as recommended, the maintainer may veto before the merge
**Version:** 1.0.1
**Created:** 2026-12-25
**Branch:** `143-rename-a-household`
**Issue:** [#555](https://github.com/plainprogrammer/wyrmshoard/issues/555), households lane
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) (a household's stored name), [spec 113](../113-households-design-system/spec.md) (decisions 6 and 8: the Rename form and its words), [spec 120](../120-join-household-with-code/spec.md) (the household page; ruling P5 left Rename to #555), [spec 130](../130-manager-role-toggle/spec.md) (managers; a role read inside its write), [spec 123](../123-household-shared-collection/spec.md) (household pages act on no collection)
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)

## Problem

A household is named for the user it was made with ("Ada's household") and no page changes that name, though others see it: on the household page, in the line under the collection switch in the household collection, on the confirmations of a join, a leave and a removal, on the admin users page and in the admin's delete confirmation. After a manager hands on the role and leaves, two households can both be called "Ada's household".

> **Terms.** *Manager*, *plain member*, *household of one*: spec 090's. *Households show* and *household collection*: spec 123's.

## Decisions

1. **Where.** A manager's household page that shows the household's name (two or more members, or households show) has a "Rename" link under its head (spec 113 decision 6; `HouseholdPage.md`). A plain member sees the name and no link. A household of one whose households don't show has no name on its page and no link (spec 113 decision 6, state 1).
2. **The page** is `HouseholdPage.md`'s drawn Rename: a detail page back to the household page, headed "Rename" with the household's name under it, one field "Name" holding that name, "Save" and "Cancel". Its `<title>` is "Rename · Wyrm's Hoard". It carries no collection bar, and its form no drawn-for kind. It holds nothing secret, so unlike the household page it may be stored and cached as any form page.
3. **Who.** A manager, and only of their own household; the admin flag gives nothing. Anyone else gets 404 for the page and for the save. The save reads the role inside its own write, past the query cache, as a role change does (spec 130 decision 8), so a manager who has stepped down or joined another household since the page was drawn renames nothing. The routes ask only for the role, not whether households show: a manager who is alone may still use them, and a page opened while others were in the household still saves after they leave.
4. **The name.** White space at either end is removed, as from a user's name; then it is required and at most 100 characters (the model's rules). The errors, set on the model and shown under the field with a 422, are "Enter a name." and "A name can be at most 100 characters." (spec 113 decision 8).
5. **The result line** is "Renamed the household to Ada's place." (spec 113 decision 8), also when the name saved is the one it had.
6. **Two households may share a name.** Nothing makes a name unique, and the app tells households apart by their members where it must (spec 131 decision 3).
7. **The Make manager sentence** says again that a manager can rename the household (spec 113 decision 8; spec 130 decision 4 dropped the words until this feature): "A manager can create invitation codes, remove members, make other members managers and rename the household. You stay a manager, and only Sam can give up the role. Sam joined 12 December 2026."

## Rulings

Product calls, ruled by the coordinator at Gate A on 2026-12-25 as written here; the maintainer may veto them before the merge.

| # | Question | Ruled | Not taken |
|---|---|---|---|
| P1 | May a person alone whose households don't show name the household from its page? They can't: so the first person they invite reads the name it was made with on "Join …?" | No link, as `HouseholdPage.md` draws it (decision 1) | A "Rename" in that state, showing a name the page otherwise never shows |
| P2 | May that person use the Rename address? | Yes: the routes ask only for the manager's role (decision 3) | 404 while households don't show |
| P3 | Guard a stale save? | No: the last save wins, on whichever household the saver manages then (Contracts, accepted limits) | The page carries the name it showed, and a save over another is refused |
| P4 | The line when the name is unchanged | "Renamed the household to …", as decks and places do (decision 5) | No line |

## Where the old name still shows

The name is read when a page is drawn, so a later page shows the new one. The old name stays:

- on a page drawn before the rename and not loaded again (another member's or an admin's open tab, or one the browser shows on Back). The household page itself is never restored from a snapshot;
- on a confirmation drawn before it: "Join Ada's household?", "Leave Ada's household?", "Remove Sam from Ada's household?". The button still does what it said, since it sends no name; "You joined …" and "You left …" name the household as it is then, and a removal's line names none;
- in a result line already written, such as "You joined Ada's household.";
- in a removed member's alert not yet seen, which keeps the name the household had at the removal (spec 122 decision 7);
- in a file of the household collection exported before it, and so in that file's import preview, which names the household as the file does (by the format's own rule, a household's file from before a rename and one from after don't hold the same collection);
- in a backup made before it.

A household of one made by a departure is named for its user, as before, whatever any household has been renamed to. A renamed household of one goes, name and all, when its member joins another (spec 120 decision 9).

## Acceptance Criteria

### Story 1: A manager renames their household

- [ ] **AC-1.1** Given a manager of a household with another member, and separately a manager alone whose household collection holds something When they open the household page Then it has a "Rename" link under the page head; and the link is decided from what the page already reads, so a household of three members runs as many queries as one of two.
- [ ] **AC-1.2** Given a plain member, or a person alone whose households don't show When they open the household page Then it has no "Rename" link; the plain member still sees the household's name.
- [ ] **AC-1.3** Given a manager When they follow "Rename" Then a page headed "Rename", titled "Rename · Wyrm's Hoard", shows the household's name under the heading and in the field "Name", with "Save", "Cancel" to the household page and a back arrow to it, and nothing is written.
- [ ] **AC-1.4** Given that page When they save "  Ada's place  " Then they land on the household page (303) with "Renamed the household to Ada's place."; the household's name is "Ada's place"; only that household's `name` and `updated_at` change; and every member's household page is headed "Ada's place", the line under the collection switch in the household collection and the admin users page naming it so too.
- [ ] **AC-1.5** Given a manager When they save the name the household already has Then 303 with "Renamed the household to …" naming it, and no row changes.
- [ ] **AC-1.6** Given a manager When they save a blank name, or one of 101 characters Then 422, the page shows "Enter a name." or "A name can be at most 100 characters." under the field, the field holds what was sent less the white space at its ends, the heading still names the household as stored, and nothing is written. White space alone is a blank name; and a name of exactly 100 characters, padded with spaces or not, is saved.
- [ ] **AC-1.7** Given two households When a manager of one renames it to the other's name Then it is saved, and the other household is unchanged.
- [ ] **AC-1.8** Given a manager alone whose households don't show When they open the Rename address and save a name Then 200, then 303 to the household page, which is titled "Household", shows the result line and names no household elsewhere.

### Story 2: Nobody else renames it

- [ ] **AC-2.1** Given a plain member, an admin who is one included When they ask for the Rename page or send a save Then 404 and nothing is written.
- [ ] **AC-2.2** Given a manager whose stepping down, or move to another household as a plain member, was written by another process after their request read their role When they save Then 404 and no household is renamed.
- [ ] **AC-2.3** Given a visitor When either address is requested Then they are sent to sign in and nothing is written.
- [ ] **AC-2.4** Given a save that carries a household id, an account or a role, inside `household[…]` or beside it, When it is handled Then they are ignored; and a save with no `household[name]` value is a 400 with nothing written.

### Story 3: The rest holds

- [ ] **AC-3.1** Given a manager about to make a member a manager When they open the confirmation Then it says decision 7's sentence.
- [ ] **AC-3.2** Given a manager working in the household collection When they open the Rename page Then it has no collection bar and its form no `kind`, and saving renames the household and says decision 5's line with nothing about a collection.
- [ ] **AC-3.3** Given a household name of 100 characters with no space When the household page, the Rename page (with its longest error), the result line and the join's confirmation are drawn 345px and 361px wide, and the line under the collection switch, which is hidden below 640px, is drawn 700px wide Then nothing scrolls sideways.

## Contracts

| Request | Does | Answers |
|---|---|---|
| `GET /household/edit` | The Rename page | 200; 404 for whoever isn't a manager |
| `PATCH /household` with `household[name]` | Renames the signed-in user's household | 303 to the household page; 422 for a refused name; 404 for whoever isn't a manager; 400 without a `household[name]` value |

- They are `HouseholdsController#edit` and `#update`.
- Both need a sign-in, the save passes the forgery check, and neither acts on a collection (spec 123 decision 7). No request names a household: it is the signed-in user's own. The name is the only value read.
- One write of one row's `name` and `updated_at`, in one transaction that reads the actor's membership. A failed write changes nothing.
- No migration, no export-format change and no new collector-owned data (a household's file already carries its name). No token or class added.

**Accepted limits.** A save names no household, so a Rename page left open renames whichever household the saver manages when it is sent: the new household of one after they leave theirs, or a household they have since joined and been made a manager of. Of two managers who save at once the last wins, so the first's result line can sit above the other's name.

## Supersedes

- [Spec 120](../120-join-household-with-code/spec.md), in part: decision 11's and AC-3.3's "no … Rename" on the household page (ruling P5 filed it as #555).
- [Spec 130](../130-manager-role-toggle/spec.md), in part: decision 4's Make manager sentence and its ruling P2's words (decision 7 here; the rest of both stands).

This also closes what [spec 131](../131-households-on-admin-users/spec.md)'s first accepted limit, [spec 122](../122-leave-or-be-removed/spec.md)'s on two households of one name and spec 130's last left to #555: one of two households with a shared name can now be renamed. No shipped spec's text is edited; `docs/specs/README.md` records both directions.

Shipped examples this changes: `spec/requests/households_spec.rb` (the manager's page has no Rename), `spec/requests/household_promotion_spec.rb` and `spec/helpers/households_helper_spec.rb` (the Make manager sentence).

## Documents that change

`docs/architecture/tenancy-and-accounts.md`; `docs/design-system/components/HouseholdPage.md`, its two previews and the README's "What is live"; `CLAUDE.md`'s Project Status; `docs/specs/README.md`.

## Out of Scope

- An admin renaming a household (spec 131 Non-Goals), or any history of names, or telling members of a rename.
- Naming a household when it is made or joined, and renaming a household collection apart from its household (it has no name of its own).
- A "Rename" for a person alone whose households don't show: their page shows no name (decision 1).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-25 | First draft from #555 and specs 090, 113, 120, 123, 130 and 131 |
| 1.0.1 | 2026-12-25 | AC-3.3 corrected during the build: the line under the collection switch is not drawn below 640px (`CollectionSwitch.md`), so it is checked at 700px; no behaviour changed |
