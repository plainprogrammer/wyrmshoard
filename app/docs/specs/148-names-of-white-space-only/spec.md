# Feature 148: A user's or household's name can be seen

**Type:** bounded
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-26 (one review round)
**Version:** 1.0.1
**Created:** 2026-12-26
**Branch:** `148-names-of-white-space-only`
**Issue:** [#584](https://github.com/plainprogrammer/wyrmshoard/issues/584)
**Area docs that change:** [tenancy and accounts](../../architecture/tenancy-and-accounts.md)
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec); see the [specs index](../README.md)

## Problem

A user's and a household's name are trimmed with `String#strip`, which removes ASCII white space (and U+0000) only, and are then required to be present. So a name nobody can see, such as one zero-width space, is accepted and shows as an empty heading, "Join ?" or an empty row under Members, to people who did not type it. A no-break or ideographic space at either end is kept and counts towards the 100 characters.

## Decisions

The words used below:

- **White space** is every character with the Unicode White_Space property.
- **Direction controls** are U+202A to U+202E and U+2066 to U+2069 (the embeddings, overrides and isolates). U+200E, U+200F and U+061C are not among them.
- A character **shows nothing** when it is white space, a control character (Cc), a format character (Cf), has the Default_Ignorable_Code_Point property, or is U+2800 (Braille blank).

1. **One rule** for a user's name and a household's name, written once.
2. **Ends.** White space and U+0000 are removed from both ends.
3. **Ends, paste leftovers.** U+200B (zero-width space), U+2060 (word joiner) and U+FEFF are removed from both ends too, mixed with white space or not. Joiners (U+200C, U+200D), variation selectors and tag characters are never removed: emoji, Persian and Indic names use them.
4. **Blank.** A name in which every character shows nothing is blank, and is refused as an empty one is.
5. **Control characters.** A name that still holds a control character (Cc) is refused. Format characters (Cf) are not among them, unlike in a place's rule.
6. **Direction controls.** A name that holds one anywhere is refused: one can reverse the order of the words shown after the name. So a name pasted inside a pair of them is refused too, though neither is seen.
7. **Everything else stays as typed,** invisible characters inside or at the end of a visible name included.
8. **Stored names are not rewritten** and there is no migration. The rule runs on every record not yet saved, whether or not a name was given, and on a saved record only when its name's value changes, so a record whose stored name the rule would refuse is read, shown and saved for other things as before. A form that sends a stored name back writes it: what decisions 2 and 3 remove is removed then.
9. **A household of one** is made from the user's name with its control characters and direction controls left out, then cut and suffixed as before (spec 090 decision 2). The naming rule itself, which the released backfill and the upgrade check repeat in SQL, is unchanged: the characters are left out where the household is built. So a stored name never stops a person from leaving a household or being removed from one. A person whose name shows nothing gets a household that reads as "'s household", until it is renamed.

## Rulings

| # | Question | Ruling | State |
|---|----------|--------|-------|
| R1 | Route | Bounded mini-spec, test-first, no plan, no ADR, no migration | Ruled by the run's coordinator, 2026-12-26 |
| R2 | Places and decks have a narrower form of the gap | Out of this work, filed as [#593](https://github.com/plainprogrammer/wyrmshoard/issues/593) | Ruled by the run's coordinator, 2026-12-26 |
| R3 | What counts as blank, what is trimmed and what happens to stored names (decisions 2 to 5, 7, 8) | As written, with the paste leftovers of decision 3 | Ruled by the maintainer, 2026-12-26 |
| R4 | Refuse the direction controls (decision 6) | Refuse them anywhere in a name; leave U+200E, U+200F and U+061C | Ruled by the maintainer, 2026-12-26 |
| R5 | Decision 9 (a departure leaves the characters out), AC-6.3 (the admin form asks for a name), a name pasted inside direction controls is refused | All three stand; the refusal says to type the name again | Ruled by the coordinator under the maintainer's delegation, 2026-12-26 |

## Acceptance Criteria

A **name write** is a sign-up, an admin adding or editing a user, and a manager renaming their household.

### Story 1: Spaces at the ends are not part of a name

- [ ] **AC-1.1** Given a name write When the name has U+00A0 or U+3000 at either end Then it is stored without them.
- [ ] **AC-1.2** Given a name of 100 visible characters with U+3000 at one end When it is written Then it is accepted and stored as the 100.

### Story 2: A name must show something

- [ ] **AC-2.1** Given a sign-up or an admin adding or editing a user When the name is made only of characters that show nothing (each of U+200B, U+200C, U+200D, U+00AD, U+180E, U+200E, U+3164, U+115F, U+034F, U+FE0F, U+E0020, U+2800 alone, and a mix with spaces) Then the response is 422 with "Name can't be blank" under the field, and no user, account, household or name is written.
- [ ] **AC-2.2** Given a manager renaming their household When the name is such a name Then the response is 422 with "Enter a name." and the household keeps its name.
- [ ] **AC-2.3** Given a name write When the name shows something and holds invisible characters (an emoji joined with U+200D, a heart ending in U+FE0F, a flag ending in tag characters, a Persian name with U+200C) Then it is stored exactly as typed.
- [ ] **AC-2.4** Given a sign-up or an admin adding a user with no `name` parameter at all When it is sent Then 422 with "Name can't be blank" and nothing is made.
- [ ] **AC-2.5** Given the operator's command for an email address with no user, whose local part the rule refuses (a lone U+200B) When it runs, on an instance with no users too Then it exits 1 with the rule's message and nothing is written, the sign-up setting included.

### Story 3: No control characters

- [ ] **AC-3.1** Given a sign-up or an admin's user form When the name holds U+0000, U+0007 or a tab between visible characters Then 422 with "Name can't contain control characters" and nothing is written.
- [ ] **AC-3.2** Given a manager renaming their household When the name holds one Then 422 with "A name can't contain control characters." and the household keeps its name.

### Story 4: Paste leftovers

- [ ] **AC-4.1** Given a name write When U+200B, U+2060 or U+FEFF is at either end of a visible name, by itself or among spaces Then it is stored without them.
- [ ] **AC-4.2** Given a name write When one of those three is between visible characters Then it is kept.

### Story 5: No direction controls

- [ ] **AC-5.1** Given a sign-up or an admin's user form When the name shows something and holds any one of U+202A to U+202E or U+2066 to U+2069, at an end or inside Then 422 with "Name can't contain hidden text direction characters. Type it again rather than pasting."
- [ ] **AC-5.2** Given a manager renaming their household When the name holds one Then 422 with "A name can't contain hidden text direction characters. Type it again rather than pasting." and the household keeps its name.
- [ ] **AC-5.3** Given a name write When U+200E, U+200F or U+061C is in a name that shows something Then it is accepted and stored as typed.

### Story 6: Names stored before this rule

"Refused name" below means a stored name the rule would refuse: one that shows nothing, such as a lone U+200B or U+3164, one holding a control character, or one holding a direction control.

- [ ] **AC-6.1** Given a user with a refused name When they sign in, change their collection view, or set a new password from a reset link, or the operator's command sets one Then each succeeds and the stored name is unchanged.
- [ ] **AC-6.2** Given a user with a refused name that the end trimming leaves unchanged (a lone U+3164, a name holding U+0007, a name holding a direction control) When an admin saves their form with a new password and the name as it was Then it is saved and the name is unchanged.
- [ ] **AC-6.3** Given a user with a refused name that the end trimming changes and what is left is still refused (a lone U+200B; U+00A0 before a U+3164) When an admin saves their form with the name as it was Then 422 with "Name can't be blank" and nothing is written: the form sends the name, so the admin types one.
- [ ] **AC-6.4** Given a user with a refused name who has borrowed household copies When an admin gives them a new name Then the save succeeds and each of their loan locations takes the name as it is stored.
- [ ] **AC-6.5** Given a user with a refused name When they borrow a household copy Then the borrow succeeds, as before.
- [ ] **AC-6.6** Given a household with a refused name When its manager renames it Then the new name is saved.
- [ ] **AC-6.7** Given a member with a refused name When they leave the household, or a manager removes them Then the departure succeeds, and their new household of one is stored as: "AB's household" for "A", U+0007, "B"; "Ada's household" for "Ada" with a U+202E in it; U+3164 followed by "'s household" for a lone U+3164; "'s household" for a lone U+200B.
- [ ] **AC-6.8** Given a user with a refused name in a household with a refused name When the household is joined, a member is promoted, a borrowed copy is returned, an import that changes the collection view is applied, the collection is exported, or an admin deletes the user Then each succeeds as before.

## Contracts

- **Where the rule applies:** `users.name` and `households.name`, whoever writes them (the forms, `bin/rails "wyrms_hoard:user[EMAIL]"`, a new user's and a departure's household of one). A name is judged after the ends are removed; one fault is reported, in this order: blank, control characters, direction controls, over 100 characters.
- **Messages:** a user's form shows "Name" followed by "can't be blank", "can't contain control characters", "can't contain hidden text direction characters. Type it again rather than pasting." or the length message of today. The Rename form shows "Enter a name.", "A name can't contain control characters.", "A name can't contain hidden text direction characters. Type it again rather than pasting." or "A name can be at most 100 characters."
- **The operator's command** names a new admin from the email address's local part; when the rule refuses it, the command exits 1 and changes nothing, as for a refused password. The message is about the name, though the operator typed an email address.
- **A borrower's loan location** copies the user's name as it is stored (spec 142 decision 10); it gets no rule of its own.
- **No route, parameter, schema or export format change.** The 100-character limit and the database's check on a household's name stay.

## Supersedes

In part:

- Spec 004 AC-4.3: what makes a user's name blank.
- Spec 143 decision 4: what a household's name is trimmed of and refused for.
- Spec 090 decision 2: the household of one's name leaves out control characters and direction controls.

## Documents that change

- [Tenancy and accounts](../../architecture/tenancy-and-accounts.md): the name rule, the named constant and the household-of-one name.
- [The design system's household page](../../design-system/components/HouseholdPage.md): the Rename form's sentences.
- [The specs index](../README.md): this row, and both directions of the supersessions.

## Out of Scope

- Places and decks, whose rule is `Location::Name` and the export format's (#593).
- Copies of a name that are not a user's or a household's own: a borrower's name read from an import file (`borrowed_by`, the format's rule), and the household name kept for a removed member's notice.
- Code points outside the lists above that a font may draw as nothing (private use, unassigned, U+FFFC among them), and the line and paragraph separators U+2028 and U+2029 inside a name.
- Rewriting or listing stored names.
- A visible name that holds invisible characters elsewhere than decisions 3 and 6 name, and names that imitate one another with look-alike letters.
- The avatar's initial, which is the name's first character even when that character shows nothing.

## Build order

Test-first, one commit a task.

1. The shared definition: ends (decision 2), blank, control characters, applied to both models, with the stored-name behaviour (Stories 1, 2, 3, 6).
2. The three paste leftovers (decision 3; Story 4, AC-6.3).
3. The direction controls (decision 6; Story 5, and their cases in Story 6).
4. The area doc and the specs index.

## Changelog

- 1.0.1 (2026-12-26): "Documents that change" lists the household page's design note (implementation review).
