# Feature 116: Wishes in the Export and Import

**Type:** architectural
**Status:** Approved
**Approval:** Gate A approved by the coordinator under the maintainer's delegation, 2026-12-24, which ruled Open Question 4 and accepted the finish rule of decision 5 without a third review round. Open Questions 1, 2, 3 and 5 were ruled by the maintainer on 2026-12-24, each as recommended.
**Version:** 1.0.1
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Branch:** `116-wishes-in-export-import`
**Plan:** retired in `984d457dfde6ee60df60e92b86435239f70dbc36`; read it with `git show 984d457dfde6ee60df60e92b86435239f70dbc36^:./docs/specs/116-wishes-in-export-import/plan.md`
**Issue:** [#490](https://github.com/plainprogrammer/wyrmshoard/issues/490), build issue 3 of [spec 094](../094-wish-list/spec.md), for [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357)
**Builds on:** spec 094 (decision 8; Story 4), [spec 110](../110-keep-a-wish-list/spec.md) (the wish list), [`data-portability.md`](../../architecture/data-portability.md) (the export, preview and apply), [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (the wish list), the [format document](../../export-format/README.md)
**ADR:** [0035](../../adr/0035-wishes-make-export-format-version-5.md), export format version 5
**Frozen:** the current rules are in [`data-portability.md`](../../architecture/data-portability.md) and [`collection-and-lots.md`](../../architecture/collection-and-lots.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector's wish list is data they own, and an export holds none of it (spec 110 decision 12). A collector who moves to another instance loses the list, so no release is cut until this is built (`docs/releasing.md`). This spec adds the wishes to the export, to the import preview and to the apply.

> **Terms.** *Wish*: one row of the wish list (spec 110). *Printing wish*: a wish that names a printing. *Any-printing wish*: a wish that names a card and no printing. *Card*: the catalog's identity of an item, whatever its printing. *Wish identity*: what makes two wishes in a file, or a file's wish and a held one, the same wish (decision 3). *Held wish*: a wish on the collector's list. *Problem wish*: a file's wish that can't be applied.

## Goals

- An export of an account with wishes holds every wish: card, printing, finish, quantity, the price the collector would pay, the note, and when it was added and changed.
- Applying that export to an empty account on an instance with the same catalog recreates the same wishes.
- A file of version 1 to 4 reads and applies as before and leaves the wishes as they are.
- The release hold of spec 110 decision 12 is lifted.

## Non-Goals

- Market prices on a wish (#491), Got it (#492), Add by number to the wish list (#494), tracked history (#493).
- Importing a wish list from another tool, or merging a file's wishes into the held ones (decision 2).
- A change to any wish page, to the `wishes` table or to how the app adds, edits or removes a wish.
- Planned cards (2.0), which take a later version.
- An edit of the roadmap: its decision log entry 49 stays as history.

## Users and Context

**Primary users:** a collector moving to another instance, or restoring their own data from a file they downloaded.
**Secondary users:** self-hosters upgrading (an older instance can't read a version 5 file); the agents who build #491 to #494.
**Usage context:** the account menu or More: Export collection, Import collection, the preview, Apply import.
**User mental model:** "my export is everything I have in the app, and applying it puts my data back as the file says."

## Decisions

Spec 094 decision 8 is followed and extended by the times. These are the calls it leaves; decisions 1, 2, 4 and 7 answer Open Questions 1, 2, 3 and 5, as the maintainer ruled on 2026-12-24.

1. **Version 5 carries the price the collector would pay (ruled 2026-12-24, Open Question 1).** It is written as `max_price`, in the file's currency, in the form of a lot's `price_paid`, or `null`.
2. **Applying a version 5 file replaces the wish list with the file's (ruled 2026-12-24, Open Question 2).** It doesn't add quantities as `Wish.add!` does. The import replaces lots, places, decks and proxies and never merges (spec 025 decision 1), and summing would double every quantity each time a file is applied again. A file's wish that matches a held one takes the file's quantity, price, note and times; a held wish the file doesn't have is removed, after the same confirmation as any removal. So a file with `"wishes": []` removes the whole list.
3. **Wish identity follows the app's match (spec 110 decision 1).** It is one of two kinds, which never compare equal: a printing wish by its printing and finish, whatever card it names; an any-printing wish by its card and finish. Printing and card are compared by collectible type and the source's id. A file never holds two wishes of one identity.
4. **A wish carries `added_at` and `changed_at` (ruled 2026-12-24, Open Question 3),** as a lot does, so a restored list keeps the order of its Newest sort, to the second.
5. **A wish's finish must be one the instance knows, not one its printing lists today (the coordinator at Gate A, 2026-12-24).** It is `null`, or a finish the instance knows for the collectible: one of the collectible's own finishes, or one the catalog lists for any printing of that type, retired or not. It is not judged against the wish's printing or card: a stored wish is never revalidated (spec 110 decision 8), so a printing that lost its foil still restores a wish for it. Anything else is a problem wish, so the finishes a file can use are few and its wishes stay bounded by the catalog. Accepted limit: a stored wish in a finish that is neither the collectible's own nor listed anywhere any more is refused.
6. **A wish's printing or card must be in this instance's catalog,** retired or not, of a type the instance has. A printing wish is judged by its `entry` alone, takes the printing's present card, and its `identity` is information only. An any-printing wish is judged by its `identity`. A wish on a retired printing, on a printing that is no longer a card, or on a card with no searchable printing is restored: the file is the collector's list, not a new wish.
7. **A problem wish stops the whole file, as any problem row does (ruled 2026-12-24, Open Question 5; spec 025 decision 2).** An accepted limit: a card or printing the catalog no longer has (a source that replaced an id) blocks the file until the wish is removed on the instance that wrote it, or the file is edited. Lots and proxies behave the same way today.
8. **The words.** The file calls the card `identity`, as the catalog does, so the core names no collectible; the app's pages call the list the "wishlist".
9. **An apply that writes or removes a wish ends the number-entry list,** as an apply that writes a lot does (spec 028 decision 7). Asked for by the worker of #494 (spec 118), whose list can put its lines on the wish list, where a replaced list would make them wrong. The scanner sitting, bulk selections and bulk removals' undo point only at lots, so a change of wishes alone leaves them. Ending the lists that point at wishes is one step, run before the wishes are removed, so that a later list joins it: the Got it Undo of #492 (spec 117), through `Wish::Acquisition.end_for!(account)`, added by whichever of the two pull requests merges second.

## User Stories

### Story 1: My export holds my wishes (spec 094 AC-4.1)

**As a** collector
**I want** my wishes in my export
**So that** a move to another instance keeps them

**Acceptance criteria:**

- [ ] **AC-1.1** Given an account with an any-printing wish with no finish, a price and a note, and a printing wish in a finish with neither When it exports Then `format_version` is 5 and `wishes` holds one element for each, with its card as `identity`, its printing as `entry` (`null` for any printing), `finish`, `quantity`, `max_price`, `note`, and `added_at` and `changed_at` to the second.
- [ ] **AC-1.2** Given an account with no wishes When it exports Then the file holds `"wishes": []`.
- [ ] **AC-1.3** Given a printing wish whose printing a source has moved to another card When it exports Then the wish's `identity` is the printing's present card.
- [ ] **AC-1.4** Given a wish on a retired printing, and a wish of a collectible type the instance no longer registers When it exports Then both are written.
- [ ] **AC-1.5** Given an unchanged account When it exports twice Then the two files are identical apart from `exported_at`.
- [ ] **AC-1.6** Given two accounts with wishes When one exports Then no wish of the other is in the file.
- [ ] **AC-1.7** Given a stored note that holds U+0000, or nothing the format counts as text When it exports Then the note is written without the U+0000, or as `null`, and the file has no problem wish for it.

### Story 2: The preview says what would happen to my wishlist

**As a** collector
**I want** to see what a file would do to my wishlist before I apply it
**So that** I don't lose a wish by surprise

**Acceptance criteria:**

- [ ] **AC-2.1** Given a version 5 file and an account with no wishes When it is previewed Then the page shows "Wishes added" with the number of the file's wishes and "Wishes changed", "Wishes unchanged" and "Wishes removed" as 0, and nothing is written but the stored upload.
- [ ] **AC-2.2** Given held wishes that the file doesn't have When it is previewed Then "Wishes removed" counts them and the page lists the first 100, ordered by card name, any-printing wishes of a name first, then set code, collector number, language and finish; each names the card as the Wishlist does (spec 110 decision 5) and shows "Any printing" or set, number and language, the finish or "Any finish", and the quantity; then "and N more". A held wish that only a problem wish names counts as removed, as a proxy does.
- [ ] **AC-2.3** Given a held wish and a file's wish of the same identity When the file differs in quantity, price, note, `added_at` or `changed_at` (times to the second) Then it counts as changed; when it differs in none Then as unchanged.
- [ ] **AC-2.4** Given a version 1, 2, 3 or 4 file When it is previewed Then the page shows no wish counts and reads "This file was written before wishes were part of an export, so your wishes would stay."
- [ ] **AC-2.5** Given a version 5 file with a wish that is not well-formed (a missing field, a wrong type, a quantity outside 1 to 9,999, a price not in the form, a note that is blank, over 200 characters or holds U+0000, a time that isn't real, `changed_at` before `added_at`) or that repeats an earlier wish's identity When it is previewed Then the page lists it under "Wishes with problems" as "Wish N" with the card's name, printing and finish as the file writes them and its reason, says the file can't be applied, and offers no apply.
- [ ] **AC-2.6** Given a version 5 file with a well-formed wish of a collectible type the instance doesn't have, a printing wish whose printing isn't in the catalog, an any-printing wish whose card isn't, or a `max_price` over 99,999,999.99 When it is previewed Then each is a problem wish with its reason.
- [ ] **AC-2.7** Given a printing wish and an any-printing wish in "foil" whose printing and card list no foil, and a wish in a finish that is not one of the collectible's own but that some printing in the catalog lists When the file is previewed Then none is a problem; given the finish "Foil ", which is neither, Then it is.
- [ ] **AC-2.8** Given a version 5 file with no `wishes`, or `wishes` that isn't a list When it is previewed Then the whole file is refused as not well-formed, naming `wishes`.
- [ ] **AC-2.9** Given a file of version 6 When it is previewed Then it is refused as written by a newer version, and the message says this instance reads version 5.
- [ ] **AC-2.10** Given a version 5 file whose only rows are wishes of a catalog this instance hasn't loaded When it is previewed Then the "catalog not loaded" notice names it.

### Story 3: Applying puts my wishes back

**As a** collector
**I want** applying a file to restore my wishlist
**So that** the list on the new instance is the list I had

**Acceptance criteria:**

- [ ] **AC-3.1** Given an export of an account with wishes and an empty account on an instance with the same catalog When the file is applied Then the account holds the same wishes (card, printing, finish, quantity, price, note, both times), and its own export holds the same collection as the file.
- [ ] **AC-3.2** Given a changed wish and an unchanged one When the file is applied Then the changed wish keeps its id and takes the file's values, and the unchanged one is not written.
- [ ] **AC-3.3** Given a plan that removes two wishes When the preview shows Then the confirmation reads "I understand this removes 2 wishes", after any lots, locations, decks and proxies; when the box isn't checked Then the answer is 422 and nothing is written.
- [ ] **AC-3.4** Given a plan that adds, changes and removes wishes When it is applied Then the notice includes "2 wishes added, 1 changed, 1 removed", after the proxies' part and before the currency's, with zero parts left out.
- [ ] **AC-3.5** Given an account with wishes When a version 4 file is applied Then every wish is as it was, `updated_at` included; and a wish added, edited or removed between preview and apply of a version 4 file doesn't make the preview stale.
- [ ] **AC-3.6** Given a version 5 file that has been applied When it is previewed again Then it has nothing to change.
- [ ] **AC-3.7** Given a previewed version 5 file When a wish it would change or remove is edited, or a wish is added or removed, before Apply import Then the answer is 409 with a fresh preview, and nothing is written; an edit of only its note counts.
- [ ] **AC-3.8** Given a file whose only changes are wishes When it is applied Then the number-entry list has ended, and the scanner sitting, bulk selections and bulk removals' undo are as they were.
- [ ] **AC-3.9** Given an apply that fails while writing wishes When it rolls back Then no lot, place, deck, proxy or wish has changed.
- [ ] **AC-3.10** Given a file's printing wish, added or changed, whose `identity` is not the card this instance has for its printing When it is applied Then the wish holds this instance's card for the printing.

### Story 4: The release hold lifts

**As an** operator
**I want** a release whose export holds everything
**So that** I can cut it

**Acceptance criteria:**

- [ ] **AC-4.1** Given the format document When the suite runs Then `wishes` is listed as exported, every column of `wishes` is in the Coverage tables, the app's version 5 schema equals the document's, and there are valid, invalid and comparison examples of version 5.
- [ ] **AC-4.2** Given `docs/releasing.md` after this change When it is read Then it holds no hold on a release for #490 (verified by reading).

## Functional Requirements

### FR-1: Format version 5

**Must:** add to the format a required top-level list `wishes` (Data Model); add the rule `duplicate_wish` and apply the existing time rules to a wish's times; keep versions 1 to 4 and their schemas as released; define "the same collection" for version 5 (Design); record the version in ADR 0035 and the format document's history; list `wishes` in Coverage as exported.
**Must not:** write an internal id, an account or a user in a wish; change the meaning of a field of versions 1 to 4.

### FR-2: The export

**Must:** always write version 5, with `wishes` in a fixed order (collectible type, card's source id, printing's source id with none first, finish with none first), read in a number of statements that doesn't grow with the wishes.
**Must not:** ask the catalog registry about a type; write a market price.

### FR-3: The preview

**Must:** read versions 1 to 5; judge wishes one at a time, as proxies are judged, so a bad wish is a problem row and never a refusal of the file; show the Wishes counts, the removed wishes and the problem wishes for a version 5 file, and the older-file sentence for the others; count problem wishes in the page's total of rows with problems; count the wishes' types for the "catalog not loaded" notice.
**Must not:** write a wish; count wishes for a file of version 1 to 4.

### FR-4: The apply

**Must:** in the apply's one transaction, remove the held wishes the file doesn't have, then add and change the rest; include the wishes in the plan's fingerprint for a version 5 file only (Design), in "nothing to change" and in the confirmation and notice; end the number-entry list when it writes or removes a wish (decision 9).
**Must not:** sum quantities; touch a wish for a version 1 to 4 file; clear the scanner sitting, bulk selections or bulk removals' undo for a change of wishes alone.

### FR-5: Guards and documents

**Must:**
- add the new import files to the core guards that name no collectible (`spec/collection_import_core_spec.rb`, `spec/import_apply_core_spec.rb`);
- update the format document: version 5, the wish fields and wish identity, the rules, what "resolvable" means for a wish (decisions 5 and 6), "the same collection", the history, the Coverage tables (its two number-entry rows saying that what the working list adds is already in the lots or on the wish list, true before and after #494), and under Collectible types what a card's `source_id` is for each type;
- update the data-portability and collection-and-lots area docs, `ImportPreview.md`, the README's "Your data", `CLAUDE.md`'s status paragraph, `docs/releasing.md` (the hold removed; the unreleased notes) and the specs and ADR indexes.

## Design and Contracts

### Data Model

A version 5 file gains the list `wishes`, possibly empty, in no meaningful order:

| Field of a wish | Value |
|---|---|
| `identity` | `{ collectible_type, source_id, name }`: the card. `source_id` is the catalog source's id for the card; `name` is information only. Always present; for a printing wish, the printing's present card. |
| `entry` | `null` for any printing, or an [entry](../../export-format/README.md#entry) object, as a lot's |
| `finish` | a string that isn't blank, or `null` for any finish |
| `quantity` | a whole number from 1 to 9,999 |
| `max_price` | a price in the form of `price_paid`, or `null` |
| `note` | a string of 1 to 200 characters that isn't blank and holds no U+0000, or `null`. An empty string fails on its length alone, a blank one or one with U+0000 on its pattern alone |
| `added_at`, `changed_at` | times; `changed_at` is never earlier than `added_at` |

All eight are required. A field the document doesn't define is ignored, as for a lot. No migration: the `wishes` table is unchanged.

### Contracts in the app

- A collectible's vocabulary gains one question: the finishes this instance knows for it (its own and every one its catalog lists), answered without reading a card at a time. Its contract comment is its one home.
- `CollectionImport::WorkingState` gains `clear_wish_lists!(account)`, the one step that ends the lists that point at wishes (today the number-entry list). The apply calls it in its transaction, before it removes a wish, when it writes or removes one.

### The same collection

Two version 5 files hold the same collection when, besides what versions 1 to 4 compare, their wishes are equal as sets: each wish has exactly one wish of the other with the same wish identity (decision 3), and those two have the same `quantity`, `max_price`, `note` (as written), `added_at` and `changed_at`. The `identity` field of a printing wish, every `name` and an entry's descriptive fields never count.

### Problems of a wish

| Rule | Where | Whose | Reason shown |
|---|---|---|---|
| schema keywords | `/wishes/N/…` | format | "This row isn't a wish"; "`<field>` is missing"; "`<field>` isn't valid" |
| `not_a_time`, `changed_before_added` | the time's field | format | as a lot's |
| `duplicate_wish` | `/wishes/N` | format | "Same card, printing and finish as wish M" |
| `unknown_type` | the `entry`'s type, else the `identity`'s | reader | "This instance doesn't collect `<type>`" |
| `not_in_catalog` | the `entry`'s `source_id`, else the `identity`'s | reader | "Not in this instance's catalog" |
| `unknown_finish` | `/wishes/N/finish` | reader | "`<finish>` isn't a finish this instance knows" |
| `price_too_large` | `/wishes/N/max_price` | reader | "max_price is too large to record" |

A format rule has an invalid example in the document; a reader's depends on the instance and has none. The reader's rules are judged only for a wish with no problem of the format.

### The fingerprint

For a version 5 file, the wishes' part sits after the proxies' and before the currency's: each added row by its number; each changed row by its number and the held wish's id and `updated_at` at full precision; each removed wish by its id and `updated_at`; the changed and removed ones in the order of their ids. So any edit of a wish the plan would change or remove makes the preview stale.

### Interface Contracts

No new route or parameter. `GET /collection/export` writes version 5. The preview and apply pages gain the wording of Stories 2 and 3; the Wishes section follows Proxies, and "Wishes with problems" follows "Proxies with problems".

## Non-Functional Requirements

### Performance

- The export reads the wishes in one statement; the preview and apply look up cards, printings and finishes, and write wishes, in batches of 1,000, never one statement per wish.
- With 10,000 wishes added to the file of spec 062 AC-8.10 (50,000 lots, its places, decks and zones), the recorded bars hold: preview under 30 seconds and 500 MB of growth, apply under 30 seconds and 500 MB with the write transaction under 4 seconds. Times are asserted by a spec, memory is measured and recorded in `verification.md`. The recorded headroom is thin (496 MB of 500), so a missed bar goes to the coordinator for the maintainer's ruling (spec 028 decision 3). A file at the 32 MB cap can hold about 100,000 wishes, an exposure lots already have and no bar covers.

### Security

- Every read and write goes through the signed-in account; no parameter names an account or a wish. A note is escaped wherever it is shown and never logged.

### Reliability

- Applying stays all or nothing, and applying the same file twice leaves the data as the first did.

### Hosted-door rules

Source terms: no new source; a card's source id is already public in the catalog. Operator: no admin page shows wishes. Collector choices: none added. Cost per account: wishes stay at most one per card, printing and finish (decision 5), as spec 110 says; the stored upload keeps its 32 MB cap; no background work, no new files.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A wish that is not well-formed, or a problem of the table above | A problem wish; the file can't be applied |
| `wishes` missing or not a list in a version 5 file | The file is refused |
| The catalog changes between preview and apply so a wish stops resolving | 422 with the preview's reasons; nothing written |
| A version 1 to 4 file in another currency, over an account with priced wishes | The wishes stay; their amounts are read in the file's currency, as the preview's "Nothing is converted" line says |

## Open Questions

All are ruled: 1, 2, 3 and 5 by the maintainer on 2026-12-24, each as recommended, and 4 by the coordinator at Gate A.

1. **Does version 5 carry the price the collector would pay?** Ruled (a) by the maintainer, 2026-12-24. (a) Yes, as `max_price` (recommended: spec 094 decision 8 lists it, the form stores it today, and leaving it out loses data and costs a version 6 with #491). (b) No; #491 raises the version.
2. **What does applying a version 5 file do with held wishes?** Ruled (a) by the maintainer, 2026-12-24, removals confirmed. (a) Replace the list with the file's, as the import does with everything else (recommended). (b) Merge: add a matching wish's quantity as `Wish.add!` does, keep the others, and remove none; applying twice doubles the quantities.
3. **Which times does a wish carry?** Ruled (a) by the maintainer, 2026-12-24. (a) `added_at` and `changed_at`, as a lot (recommended). (b) None, as spec 094 decision 8 lists the fields; every restored wish is new and the Newest sort is lost. (c) `added_at` only.
4. **How is a wish's finish judged?** Ruled (a) by the coordinator at Gate A, 2026-12-24. (a) It must be one the instance knows or the catalog lists, not one the printing lists today (recommended: restores a stored wish and keeps the rows bounded). (b) Strictly, as a proxy's: a collector's own file can be blocked. (c) Not at all: one file could write any number of wishes.
5. **Does a problem wish stop the whole file?** Ruled (a) by the maintainer, 2026-12-24. (a) Yes, as any problem row (recommended: the maintainer's rule of spec 025 decision 2). (b) Skip problem wishes behind a confirmation and apply the rest.

## Out of Scope (Future Considerations)

- #491 to #494, planned cards, and the household's shared file.
- A README fix beyond the "Your data" text this change makes stale.

## Supersedes

- [Spec 110](../110-keep-a-wish-list/spec.md) decision 12 and AC-6.4, as far as they leave `wishes` out of the export and hold a release; its Data Model's list of what #490 writes, which gains the times; and AC-6.2, as far as an applied import leaves a wish unchanged (a version 5 file replaces the list).
- [Spec 094](../094-wish-list/spec.md) decision 8's list of a wish's fields, which gains the times.
- [Spec 017](../017-export-format/spec.md) AC-3.5's list of left-out tables, as far as spec 110 added `wishes` to it.
- [Spec 068](../068-deck-proxies/spec.md) and [spec 062](../062-create-rename-remove-a-deck/spec.md), as far as they say the export writes version 4 and the preview and apply read versions 1 to 4.
- [Spec 025](../025-import-preview/spec.md) and [spec 028](../028-apply-import/spec.md), as far as their preview, confirmation, fingerprint and notice cover lots, places, decks and proxies only.
- [Spec 028](../028-apply-import/spec.md) decision 7 and AC-1.8, and [spec 029](../029-manage-locations/spec.md) AC-9.17, as far as only a written lot ends the number-entry list.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-24 | First draft from #490, spec 094 decision 8 and spec 110; review round 1 (0 blocking, 6 major, 17 minor, 6 nits) and round 2 (0 blocking, 1 major, 8 minor, 4 nits) folded in; round 2's fixes, the finish rule of decision 5 among them, have had no review |
| 1.0.1 | 2026-12-24 | The maintainer's rulings on Open Questions 1, 2, 3 and 5 recorded, each as recommended: version 5 carries `max_price`; an applied file replaces the wish list, removals confirmed; `added_at` and `changed_at` travel; a wish that can't resolve stops the whole file. No behaviour changed |
