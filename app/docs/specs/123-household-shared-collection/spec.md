# Feature 123: Work in the Household's Shared Collection

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-24 (two review rounds, no third); Q2 to Q6 pending the maintainer
**Version:** 1.0.2
**Created:** 2026-12-24
**Last Updated:** 2026-12-24
**Depends on:** [spec 090](../090-every-user-has-a-household/spec.md) and [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md), [spec 120](../120-join-household-with-code/spec.md) (joining), [spec 113](../113-households-design-system/spec.md) (the switch, the words, the drawn-for rule), the [households design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md) (decisions 13 to 16), [ADR 0036](../../adr/0036-a-session-works-in-one-collection.md)
**Branch:** `123-household-shared-collection`
**Issue:** [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384), households lane
**Sibling:** [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382) (spec 122, leaving and removal), built in parallel; its rules owed to #384, O1 to O6, are Story 9
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`data-portability.md`](../../architecture/data-portability.md), [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`scanner.md`](../../architecture/scanner.md) and [`release-and-deploy.md`](../../architecture/release-and-deploy.md) (parts: all but decision 14 and Story 8, which spec 127 builds); see the [specs index](../README.md)

---

## Problem Statement

A family can be in one household since spec 120, and still has no place for the cards it owns together. Each member's collection is private, so the "house" cards live in one person's collection, where no one else can find, file or deck them. This feature gives the household a collection of its own that every member works in, without loosening the privacy of anyone's own.

> **Terms.** *Own collection*: the signed-in user's personal account. *Household collection*: the household's one account of kind `shared`, with no user. *Working collection*: the one of the two a session reads and writes. *Households show*: spec 113 decision 3 (decision 4 here). *Holds something*: has a copy, a place, a deck (with or without proxies) or a wish.

## Goals

- A household of two or more has a household collection, and every member reads and writes it on every page that reads and writes a collection today.
- A session works in one collection at a time, chosen with one control, and every page says which.
- Another member's own collection stays unreachable, and a person outside the household can't reach the household's.
- A write lands only in the collection its page was drawn for.
- Any member takes the household collection out as a file.

## Non-Goals

- Moving copies or decks between collections (#385 to #387), borrowing (#388).
- Leaving and removing (#382), the manager role toggle (#383), renaming a household (#555), the admin users page's household columns (#389).
- A member who reads the household collection but can't edit it, or any per-member permission.
- One view over both collections; "added by Sam" marks; live updates of a page another member changed.
- Plans and limits (the hosted lane).

## Users and Context

**Primary users:** the maintainer's family: each member, on a phone or a laptop.
**Secondary users:** the admin and operator, who see no collection; an agent building #385 to #388.
**Usage context:** a member switches to the household collection to file, deck or scan the shared cards, and switches back.
**User mental model:** "my cards" and "our cards".

## Delivery: two pull requests

Ruled at Gate A (Q1): the issue is built in two pull requests.

| Pull request | Holds | On the issue |
|---|---|---|
| **A**, this spec's, on `123-household-shared-collection` | Stories 1 to 7 and 9, decisions 1 to 13 and 15 | "Part of #384": the issue asks for spec 113's wording too, so the coordinator keeps it open |
| **B**, spec 127, on `127-household-collection-wording`, started after A merges | Decision 14 and Story 8, as "What spec 127 owes" says | "Closes #384" |

No release is cut between them: joining is already held until #382 (`docs/releasing.md`), and A alone leaves sentences inside the household collection saying "your".

### What spec 127 owes

- Every row of decision 14's table, shown in the household collection, with the own collection's words unchanged (AC-8.1).
- The sweep of AC-8.2, which also finds any sentence the table missed; a sentence it finds is worded by decision 14's rule.
- The area docs and design-system pages that quote a string it changes.

What pull request A words itself, so spec 127 doesn't: the switch, the account menu's line, the titles and the scanner's "Adding to" and Collection line (decision 6), the drawn-for alerts (decision 7), the household page and confirmations (decisions 10, 15), the refusals (decision 11) and the preview's lines about whose file it is (decision 13).

## Decisions

Those marked *pending* await the maintainer's ruling (Open Questions) and are written as recommended.

1. **The household collection is an account.** `accounts.kind` `shared`, in the household, with no user; at most one per household, held by a unique index. It is made in the join's own write when the inviting household has none, and a migration makes one for every household that already has two or more members (only unreleased builds can have one). It starts empty, with the instance's default currency (spec 038's rule for a new account), which any member changes on the Currency page. Once made it stays while its household does, also when the household is back to one member.

2. **The session holds the choice, not an account.** A session stores only whether it works in the household collection; a new session does not. Each request resolves it against the user's membership now: the household collection only if the session says so and the user's household has one, else the own collection. So a person who has been removed, or has moved household, is in their own without anything being cleared. A join also resets the choice on all of the joiner's sessions, and the write that makes a household collection resets it on the sessions of every member of that household, so a choice only ever means the collection it was made for. No request, cookie or session field names an account.

3. **`Current.account` is the working collection** (design decision 14), so every page that reads or writes through it does so there: the collection and bulk mode, the card page's copies and counts, places, decks and proxies, the wish list and Got it, number entry, the scanner, import and export, and the currency. What is the user's own stays the user's: their name, email, saved collection view, sessions and membership.

4. **When households show** (spec 113 decision 3): the household has a household collection and either has two or more members or that collection holds something; also while the session works in it. Otherwise no page tells the two apart, and the app looks as it does today.

5. **The switch** is spec 113's bar (decisions 1, 2, 4 and 13): under the header on every signed-in page that reads or writes the working collection, when households show, with "My collection" and "Household collection". Its form sends the kind (`personal` or `shared`) and the page's own address; the server lands the collector by spec 113's table and never redirects to an address that is not on the instance. Asking for the household collection when households don't show changes nothing. A switch ends the session's bulk selection.

6. **Orientation without the bar** (spec 113 decisions 2 and 9), when households show: the account menu's first line reads "Working in: My collection" or "Working in: Household collection"; the collection page's heading and title are "Household collection" in it; the title of every other page of decision 5 gains " · Household" before " · Wyrm's Hoard" (admin, household and licence pages don't); the scanner's "Adding to" value starts "My collection · " or "Household · " and its destination sheet has a read-only Collection line.

7. **A write carries the collection it was drawn for** (spec 113 decision 5). Every form that writes on a page of decision 5 sends `kind`, and so do the export link, the scanner's reading of a card and its "All printings" requests. A request whose kind differs from the working collection writes nothing and reads no record of the working collection first: it lands by the switch's table (a page that names a card is found through the collection the form was drawn for, if the user can still reach it, else the collection page) with "Nothing was changed. This page was for the household collection, and you're now in your collection." or the reverse. A request that names no kind is taken as `personal` while households don't show for its user, so nothing changes for a person alone; once they show, a write that names none is refused in either collection ("Nothing was changed. Reload the page and try again."), so a form that forgot it can't write anywhere. Signing in and out, sign-up, the household's own pages (spec 122's leave and remove among them), admin pages, the development-only scanner measurement pages and the switch are not checked (the switch's `kind` is where it goes).

8. **The other collection's records are a 404**, in both directions, as any other account's (ADR 0017). Another member's own collection is one of those: a manager, an admin and a fellow member get nothing from it. A user outside a household has no way to resolve to its collection.

9. **Working state is a member's own, in each collection** (spec 113 left whose it is to #384; Q6, pending). The number-entry list, the scanner sitting with its place and condition, and the stored import upload are one per member and collection, so two members never share a list, redirect each other's adds or replace each other's preview. In the own collection this is what exists today. The cards a member adds are the household's at once. An apply into a collection ends every member's list and sitting there, as it does today. A member's working state in the household collection goes, the stored file with it, when they leave the household, are removed from it or are deleted; it is removed through its models, never by a cascade. A member reaches only their own: another's line, sitting entry, preview and stored file are a 404 to them though the account is shared.

    **What a session holds** (a bulk selection, a bulk removal's Undo, a Got it's Undo) is found only through the session and the working collection together, so it can't act on a collection the session no longer works in, whether that changed by the switch or by a departure. A selection made in the other collection is replaced. A session holds one selection and one undoable removal, as today, so a new one in either collection ends the last.

10. **The household page** gains what spec 113 and spec 120 held for #384: the lead sentence "Your collection is private. In a household, each person keeps one, and everyone shares one more."; for two or more members the line "3 members · 312 copies in the household collection"; the state of one member whose households show (title the household's name, "1 member · 312 copies in the household collection", Members, the invitation, Join, no Leave); and on the join's confirmation "You will see and change the household collection with its members."

11. **A household collection that holds something is never thrown away.** A join by a person alone in a household whose collection holds something is refused before the code is read, with spec 113's "The household collection isn't empty" page (what it holds, "Show the household collection", "Back"); one that holds nothing goes with the household the join removes. The household model refuses to be destroyed while its collection holds something. The admin's delete of such a household's only member is refused, on the removal page and on the request, with "Ada can't be deleted yet", "Ada is the only member of a household whose household collection isn't empty." and "Back to users" (spec 122 O3; Q5, pending). The refusal is the user model's, beside the only-manager one, so no path deletes the user and leaves a household with no member. One that holds nothing goes with its household on both writes: the join reads that it is empty inside its own write, and removes it through the model, which releases its stored uploads.

12. **The household collection's export** is the same format with `profile` `{ "household_name": "Ada's household" }` in place of the person's (Q3, pending), the household collection's own currency, and the file name `collector-export-household-<UTC date>.json`. It names no member. The format stays version 5, which no release has written: the schema and the document gain the second form of `profile` (Q4, pending).

13. **Import works in the working collection,** as export does, and reads either form of `profile`. A file of either kind can be applied to either collection; it replaces that one, as today. In the household collection an apply never changes the member's saved view, and neither form ever changes a name or an email address. The preview's notes about a different name or email address compare only a person's file with the signed-in user; a household's file is introduced as "This file holds a household collection, “Ada's household”." When the file's kind is not the working collection's, the preview says so before anything is written: in the household collection, "This file holds a person's collection. Applying it replaces the household collection."; in the own collection, the household file's introduction goes on "… Applying it replaces your collection.", so it reads "This file holds a household collection, “Ada's household”. Applying it replaces your collection." The file format's sameness rule compares `household_name` as it compares `name`; an import applies neither.

14. **The words** (owed to spec 127; spec 113 decision 9, ruled Q1). Inside the household collection, headings and sentences name it wherever "your", "my" or "you own" name what a collection holds, and every confirmation and result line of a write there names it, because the bar scrolls away. "You" stays where it means the reader acting or choosing ("You'd pay", "You can undo this", "You added this card"), and the labels Owned, In decks and Free to use stay. The own collection's words don't change.

    | Where | Now | In the household collection |
    |---|---|---|
    | Collection, bulk: search field | Search your collection | Search the household collection |
    | Empty collection; the five "no match" sentences | … in your collection … | … in the household collection … |
    | Card page | Your copies; You don't have this card yet. | Household copies; The household collection doesn't have this card yet. |
    | Card page, decks and wish | any of your decks; On your wishlist: want N | any of the household collection's decks; On the household wishlist: want N |
    | Wishlist page, row | Your wishlist lists the cards you want.; You own 2 | The household wishlist lists the cards the household wants.; The household owns 2 |
    | Wish pages | Add X to your wishlist; Edit your wish for X; Remove X from your wishlist?; It doesn't change your collection. | Add X to the household wishlist; Edit the household wish for X; Remove X from the household wishlist?; It doesn't change the household collection. |
    | Lot move and removal | You have no locations yet.; from your collection | The household collection has no locations yet.; from the household collection |
    | Add to deck | You have no decks yet.; You have no free copy of X to use. | The household collection has no decks yet.; The household collection has no free copy of X to use. |
    | Deck, location and lot removals | No (lot or) copy in your collection is removed or changed. | … in the household collection … |
    | Proxies | that you don't own; You have no free copy of X to use.; Use my copy (menu, heading, title); with copies you own | that the household collection doesn't have; The household collection has no free copy of X to use.; Use a household copy; with copies the household collection holds |
    | Number entry | on your wishlist (line, Undo name); Changed in your collection/wishlist; to your collection; to your wishlist; from your wishlist; … have changed in your collection … | on the household wishlist; Changed in the household collection/wishlist; to the household collection; to the household wishlist; from the household wishlist; … in the household collection … |
    | Scanner | Changed in your collection; They stay in your collection; Open your collection; … changed in your collection …; from your collection | … the household collection … |
    | Import and preview | your collection; your current collection; your decks / locations / proxies / wishes would stay; Back to your collection; A deck you have is called “X”; This file and your decks together | the household collection; the household collection as it is now; the household collection's decks (…) would stay; Back to the household collection; A deck in the household collection is called “X”; This file and the household collection's decks together |
    | Result and refusal lines with "your" | Added/Removed/Restored … to/from your collection; You now want N.; Removed X from your wishlist.; None of the selected items are in your collection any more.; You already have the most copies one lot can hold | the household collection / household wishlist; The household now wants N.; The household collection already holds the most copies one lot can hold |
    | Adding and filing | My copies (…); You already have a location called “X”.; isn't one of your locations; That location isn't one of yours any more.; This removes the location from your list. | Household copies (…); The household collection already has a location called “X”.; isn't one of the household collection's locations; That location isn't one of the household collection's any more.; This removes the location from the household collection. |
    | Wish results | Saved your wish for X.; You already want N.; … and you now want N. | Saved the household wish for X.; The household already wants N.; … and the household now wants N. |
    | Prices and preview | the prices you've entered; Your prices would be shown … | the prices entered in the household collection; The household collection's prices would be shown … |
    | End of a sitting | You added N cards in this sitting. | You added N cards to the household collection in this sitting. |
    | Result lines that name no collection | Saved.; Added/Renamed/Removed “X”.; Moved …; a condition, format or proxy change; Imported: …; Prices are now shown in X. | the same sentence with "in the household collection", its punctuation as today |

    "Your list" and "Your preview has expired" stay: a number-entry list and a preview are the member's own (decision 9).

15. **Departures** (spec 122's owed rules; whichever of the two merges second builds them). Nothing needs clearing for a departed person to be in their own collection (decision 2). A session that was working in the household collection and no longer can says "You're now in your collection." once, on its next page that has a status line, beside spec 122's once-per-person alert or alone; the leaver's own line is "You left Ada's household. You're now in your collection." when that session was in it. The line is shown and used up by spec 122 decision 7's rules for its own alert (never on a prefetch, a frame or the scanner, and claimed by one request). A join, or a household collection made for the person's household, before that next page drops the sentence. Leave's and Remove's confirmations gain spec 113 decision 8's household-collection sentences, with the household collection's count left out when it holds no copy.

## User Stories

### Story 1: The household has a collection

**As a** member **I want** a collection the household keeps together **so that** shared cards have a home.

- [ ] **AC-1.1** Given a household of one that creates a code When a second person joins with it Then the household has exactly one account of kind `shared`, with no user, no lots, places, decks or wishes and the instance's default currency; and a third join makes no second one.
- [ ] **AC-1.2** Given a volume whose household already has two members and no household collection When it is upgraded Then that household has one, households of one have none, and no other row changes; run again it adds nothing.
- [ ] **AC-1.3** Given a second shared account for a household, or a shared account given a user When it is saved Then it is refused, by the database for the second account.
- [ ] **AC-1.4** Given a household collection with lots When an admin opens the users page Then it lists users only, with their own copy counts, and nothing of the household collection.

### Story 2: Switching

**As a** member **I want** one control that says where I am and changes it **so that** I never file a card in the wrong place.

- [ ] **AC-2.1** Given a household of two When a member signs in and opens the collection Then the bar shows with "My collection" pressed, the account menu says "Working in: My collection", and the page is their own.
- [ ] **AC-2.2** Given that page When they press "Household collection" Then the collection page shows the household's lots, headed "Household collection", with the household's name and "Changes here are seen by everyone in it." in the bar, and every later page works there until they switch back or sign in anew.
- [ ] **AC-2.3** Given each row of spec 113's landing table When the switch is pressed on that page Then the collector lands on the stated page carrying the stated parameters, a `return_to` naming another host lands on the collection, and a bulk selection is gone.
- [ ] **AC-2.4** Given a household of one, or one whose second member never joined When any page is opened Then there is no bar, no "Working in" line, no changed title and no collection in the scanner's value; and a hand-made request for the household collection changes nothing.
- [ ] **AC-2.5** Given a household back to one member (a member was deleted) When its household collection holds something Then households show; when it holds nothing and the session is in the own collection, they don't; when the session is in it, they still do, after a write that emptied it too.
- [ ] **AC-2.6** Given a session in the household collection When its user's membership is no longer in that household Then the next request reads and writes their own collection, and after they join a household again, or someone joins theirs, the session is still in their own.
- [ ] **AC-2.7** Given households show When the card page, Decks, the More page and the scanner are opened in the household collection Then each title ends " · Household · Wyrm's Hoard", and the scanner's value starts "Household · " and its sheet has the Collection line.
- [ ] **AC-2.8** Given a two-manager or two-member household When an admin page, the household page or a licence page is opened Then the account menu has its "Working in:" line and the title is unchanged.

### Story 3: Every page works in the chosen collection

**As a** member **I want** everything I do to happen in the collection I chose **so that** the household's cards are kept like my own.

- [ ] **AC-3.1** Given a session in the household collection When the member adds a lot from a card page, adds a place, a deck, a proxy and a wish, gets a wish with Got it, adds by number and adds from the scanner Then each row belongs to the household account and none to the member's own.
- [ ] **AC-3.2** Given those rows When the other member switches to the household collection Then they see them, change and remove them.
- [ ] **AC-3.3** Given an open number-entry list and scanner sitting in the own collection When the member switches Then the household collection shows the member's list and sitting there, and switching back shows their own as they were.
- [ ] **AC-3.4** Given a bulk removal or a Got it in one collection When its Undo is sent from a session now in the other Then nothing is written (decision 7); back in the right collection it works, unless a later write has ended it as writes do today.
- [ ] **AC-3.5** Given a bulk selection or a pending Undo made in the household collection When the session's working collection changes without a switch Then no bulk page shows or writes it, and no Undo restores into it, with or without a `kind`.
- [ ] **AC-3.6** Given two members working in the household collection When each scans, adds by number and previews a file Then each sees only their own list, sitting and preview, one setting a place or ending their sitting changes nothing of the other's, every card added is in the household collection, and one's request for the other's line, sitting entry or stored file by id is a 404 that changes nothing. The apply names no upload: it reads only the sender's own preview, so another's fingerprint gets "Preview the file again." or "changed since you looked" about the sender's own file, and nothing of the other's is read or changed.
- [ ] **AC-3.7** Given a member with a list, a sitting and a stored upload in the household collection When they leave, are removed, or are deleted while not its last member Then those rows and the stored file are gone, the write succeeds, and the other members' stay.

### Story 4: Private stays private

**As a** member **I want** my own collection to stay mine **so that** sharing a household shares nothing else.

- [ ] **AC-4.1** Given two members of one household, one with a lot, a place, a deck with a proxy, a wish, a number-entry line, a sitting entry, a bulk removal, a Got it record and a stored upload in their own collection When the other requests each by its id, in either working collection Then each answers 404 (or, for a list, shows nothing of it) and nothing changes.
- [ ] **AC-4.2** Given a household with a household collection When a user of another household requests each of its records by id, with a session told to work in the household collection Then each is a 404, and every page shows only their own.
- [ ] **AC-4.3** Given any request of this feature When it carries `account_id`, `household_id` or `user_id` Then they are ignored.

### Story 5: A write lands where it was drawn

**As a** member with two tabs **I want** a stale page to refuse **so that** a private card never lands in the household, or the reverse.

- [ ] **AC-5.1** Given a form drawn in one collection When it is submitted after the session switched Then no row of either collection changes, the collector lands by decision 7 and reads the alert naming the direction.
- [ ] **AC-5.2** Given every signed-in page of decision 5 in the household collection When its write forms are read Then each carries `kind=shared`, and the export link too; in the own collection each carries `kind=personal`, whether or not households show.
- [ ] **AC-5.3** Given a user whose households show When a write arrives with no `kind`, in either collection Then nothing is written; given a user whose households don't, the same request writes as today.
- [ ] **AC-5.4** Given a scanner page drawn in one collection after the session switched in another tab When a card is read, "All printings" is asked, a card is added, the destination is set, an add is undone or the sitting is ended Then nothing is written and the scanner says the sentence.

### Story 6: The household page, joining and leaving nothing behind

**As a** member **I want** the household page to count what we share, and a join never to lose it.

- [ ] **AC-6.1** Given each state of decision 10 When the household page is opened Then it shows the stated lines; a household of one whose households don't show has no name, role or count.
- [ ] **AC-6.2** Given a person alone in a household whose collection holds 312 copies, 2 decks, 1 place and 1 wish When they enter a live code, at either step Then spec 113's refusal lists exactly those, the code is not read or used, and nothing changes.
- [ ] **AC-6.3** Given a person alone whose household collection holds nothing When they join Then the join succeeds and the empty collection and its working state are gone.
- [ ] **AC-6.4** Given the only member of a household whose collection holds something When an admin asks to delete them Then the page refuses in decision 11's words, a sent delete changes nothing, and with the collection emptied the delete removes the user, the household and the empty collection.

### Story 7: Taking it out and bringing it in

**As a** member **I want** the household collection as a file **so that** it is ours the way mine is mine.

- [ ] **AC-7.1** Given a session in the household collection When "Export collection" is used Then the file holds the household's locations, decks, proxies, lots and wishes, its currency, the household profile of decision 12, no member's name or address, and validates against the version 5 schema.
- [ ] **AC-7.2** Given that file When it is applied to an empty household collection and exported again Then the two are the same collection by the format's rule.
- [ ] **AC-7.3** Given a household file previewed in the own collection, or a person's file in the household's When applied Then the chosen collection alone is replaced, the member's saved view changes only in the own collection, and no name or email address changes.
- [ ] **AC-7.4** Given a profile that is neither form (both kinds of field, or neither) When previewed Then the file is refused as not well-formed; every earlier example file reads as before.

### Story 8 (owed to spec 127): One voice inside the household collection

**As a** member **I want** the household's pages to speak of the household **so that** "your collection" never means two things.

- [ ] **AC-8.1** Given each row of decision 14 When the page or result is seen in the household collection Then it reads as the third column, and in the own collection as before.
- [ ] **AC-8.2** Given every signed-in page of decision 5 with data of every kind When rendered in the household collection Then no visible sentence, the drawn-for alert aside, says "your collection", "My collection" (but in the bar), "your wishlist", "your decks", "your locations" or "you own".

### Story 9: A member who departs (spec 122 O1 to O6)

**As a** household **I want** a departure to end the departed person's reach and keep what we share **so that** leaving is safe for both sides.

- [ ] **AC-9.1** (O1) Given Sam has two sessions, one working in the household collection, and Ada removes Sam When each asks for its next page Then both show Sam's own collection, a household record is 404 to both, the session that was in the household collection says "You're now in your collection." once, and spec 122's alert shows on whichever asks first. Given Sam leaves from a session in the household collection Then the line is "You left Ada's household. You're now in your collection.".
- [ ] **AC-9.2** (O2) Given Sam has a bulk selection, a pending bulk-removal Undo and a Got it Undo of household copies and is removed When each Undo is sent with `kind=personal` or none Then it is 404 and nothing is restored, and no bulk page shows the selection (AC-3.5); an Undo button drawn before the removal writes nothing and answers by decision 7, which is how O2's "404" reads for a drawn form.
- [ ] **AC-9.3** (O3, pending Q5) Given a household of one whose household collection holds a copy When its member enters another household's code, or an admin asks to delete them Then each is refused as decision 11 says and both collections stay; with the collection empty both succeed and no household or shared account is left behind.
- [ ] **AC-9.4** (O4) Given Ada removes Sam, the only other member, while the household collection holds a copy Then Ada's pages still carry the switch and the household page shows state 2 of decision 10; after the copy is removed and Ada is in their own collection, both are gone.
- [ ] **AC-9.5** (O5) Given a household with a household collection holding 312 copies When the Leave and Remove confirmations are opened Then they read as spec 113 decision 8's rows, and no page states a figure from another member's own collection.
- [ ] **AC-9.6** (O6) Given a departure Then the household it makes has what a new sign-up's has: no household collection.

## Functional Requirements

### FR-1: One resolution

**Must:** resolve the working collection in one place, once per request; reach the household collection only through the signed-in user's membership.
**Must not:** take an account or household from a request; read the user's own account where the working collection is meant.

### FR-2: One drawn-for rule

**Must:** add the field and make the check in one place, for every writing request of a signed-in collector (and the two reads decision 7 names) unless a controller is listed as acting on no collection, so a new page is covered by default.
**Must not:** write, or look up a record of the working collection, before the check.

### FR-3: The design system

**Must:** use spec 113's markup, `c-scope`, `c-seg`, `c-menu__note` and words as they are; the house icon from the pinned lucide-static with its line in `config/third_party_licences.yml`.
**Must not:** add CSS where spec 113's block serves.

### FR-4: Core stays collectible-agnostic

**Must not:** name a collectible or a catalog source in the switch, the scoping or the export's code.

## Design and Contracts

### Data Model

| Change | Rule |
|---|---|
| `accounts`: unique index on `household_id` where `kind` is `shared` | At most one household collection per household. A shared account has no user (model); a user's account is personal |
| Migration: household collections for households of two or more | SQL only, idempotent, with the instance's default currency as a new account gets it. Reversing it removes household collections that hold nothing and stops on one that holds something. Proved by a migration spec: no released image has a household of two, and the next upgrade seed joins with the new code |
| `number_entries`, `scanner_sittings`, `import_uploads`: the member they belong to, unique per account and member (Q6) | Existing rows get their account's user. References `users`; nullable in the database and required by the model, since a table whose rows cascade is not rebuilt. Reversing it removes the household collections' working state and drops the column with no cascaded row lost. All three stay left out of the export as working state |
| `sessions.shared_collection`, boolean, not null, default false | The working collection's choice. Adding and removing it must not rebuild `sessions` in a way that cascades its rows' selections and Undo records |
| Household invariants (spec helper and upgrade check) | Gain: a shared account has no user; at most one per household |

No new tenant-owned table. `ADR 0036` records decisions 1, 2, 3 and 7.

### Interface Contracts

- **Switch:** one write request with `kind` (`personal`, `shared`; anything else changes nothing) and `return_to`. `return_to` is the GET address of the page, which the redraw of a failed write names too; the server reads any record it names through the collection being left, before changing the choice; an address that is no page of decision 5 lands on the collection. Signed out goes to sign-in.
- **`kind` on writes:** `personal` or `shared`; absent as decision 7 says.
- **The scanner's refusals** (decision 7):

  | Request | Answer to a mismatch |
  |---|---|
  | A card's reading (the page's script) | 422 Turbo Stream, the sentence in the pane's status region |
  | "All printings", "Show 20 more" (a frame) | 200, the selection frame holding the sentence and no add button |
  | Add a card | 422 Turbo Stream to the pane's status region |
  | Set the destination | 422 to the destination sheet's status |
  | Undo an add | 422 to the list's status and the after-add line |
  | End the sitting | 303 to the scanner, the alert on the after-add line |
- **Export:** `GET /collection/export` with `kind`; a mismatch answers the alert and no file.
- **Export format:** version 5; `profile` is either `{ name, email_address, collection_view }` or `{ household_name }`, never both.
- **Session-held records:** looked up by session and working collection.
- **For #385 to #388:** the household collection is found from the user (`its household's account of kind shared`), and the other collection of a pair by kind, never by an id from a request.
- **With #382:** spec 122 keeps one place for the household collection's departure rules, `Household::Leaving#leave_household_collection`, and shares the replacing of a membership with `Household::Joining`. If spec 122 merges first, this feature builds Story 9; if this merges first, spec 122 builds it from here. Its column on `users` and its left-out row in the export format's Coverage don't change the format or the version.

## Non-Functional Requirements

### Performance

A signed-in page costs at most two queries more than today: one for whether households show (every page with the account menu), one to resolve the household collection when the session works in it. Neither grows with members or rows.

### Security

Decisions 2, 7 and 8. Another account's record is a 404, never a 403. The kind is checked server side against the session; it grants nothing by itself. Forgery protection covers the switch. No admin page reads a household collection's contents.

### Reliability

A join that makes the household collection does so in its one transaction. The migration is safe to run twice and on a fresh volume.

### Hosted door

Cost per household: at most one extra account and one boolean per session. The working collection is stored per session; the household collection's currency per account. The operator gets no new view.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| A form drawn for the other collection | Nothing written; the alert of decision 7 |
| A record of the other collection opened by link or bookmark | The plain 404 |
| Back or another tab shows a page drawn in the other collection | It shows as drawn until the next request; its forms refuse as above |
| Removed while working in the household collection | The next request is in their own; decision 15's line |
| A tab of an old household's collection, sent after joining another and switching to its collection | Accepted limit: the form names a kind, not a household, so a form that names no record writes where the person now is |
| Two members preview files into the household collection | Each has their own; the second apply is answered "changed since you looked" about their own file |
| Two members scan into the household collection | Two sittings, both sets of adds |
| Join while the household collection holds something | Refused, decision 11 |
| Admin deletes its last member | Refused, decision 11 |

## Rulings

Gate A, 2026-12-24, by the coordinator under the maintainer's delegation: routed architectural; ADR 0036 is needed; two pull requests (Q1, above); a write that names no collection is refused once households show (decision 7), and spec 122 O2's "404" reads as AC-9.2 has it; the fixes of review round 2 are accepted without a third round, and the plan's review traces every path by which a session could resolve to a collection its user is not a member of.

## Open Questions

Put to the maintainer by the coordinator, 2026-12-24; each is written above as recommended and marked pending.

- [NEEDS CLARIFICATION: Q2 who edits the household collection: every member, recommended (design decision 13); or a manager chooses per member, which needs a permission, its page and its refusals on every write.]
- [NEEDS CLARIFICATION: Q3 the shared file's `profile`: the household's name only, recommended; or members' names too (other people's data that an import never uses).]
- [NEEDS CLARIFICATION: Q4 amend the unreleased version 5, recommended (as version 4 gained `proxies`); or version 6, so a build from `main` of the last day says "newer version" rather than "not well-formed".]
- [NEEDS CLARIFICATION: Q5 (spec 122 O3, already put to the maintainer) an admin deleting the only member of a household whose collection holds something: refuse, recommended, which leaves no way to delete a member who is unreachable and never empties it; delete the collection with them after a confirmation that counts it, as the delete counts their copies; or keep it with no one, which breaks "a household has a manager".]
- [NEEDS CLARIFICATION: Q6 whose is working state: one per member and collection, recommended; or one per collection, shared, where one member's "Set" moves the other's next adds, one member's Done ends the other's list and a second preview replaces the first (and the apply must then refuse a file it didn't preview).]

## Supersedes

- [Spec 120](../120-join-household-with-code/spec.md) decision 13 and AC-3.6 and [spec 090](../090-every-user-has-a-household/spec.md) decision 9, in part: a page of decision 5 now reads the household to decide whether households show, and a household whose households show says so on them.
- Spec 120 decision 11 in part: the lead sentence and the page's states (decision 10). Decision 9 in part: a join also makes the household collection, and resets the joiner's sessions' choice.
- [Spec 090](../090-every-user-has-a-household/spec.md) decision 7 in part: a household with a household collection that holds something is not removed with its last user; that delete is refused (decision 11).
- [ADR 0030](../../adr/0030-a-household-is-a-group-of-accounts.md), "`Current.account` is still the signed-in user's own account": now the working collection (ADR 0036).
- [Spec 120](../120-join-household-with-code/spec.md) AC-3.8, for households that show: the account menu has its "Working in:" line and pages have the switch.
- [Spec 009](../009-card-scanner-confirm-flow/spec.md), [spec 026](../026-typed-entry/spec.md) and [spec 028](../028-apply-import/spec.md), in part: the sitting, the number-entry list and the stored upload are one per member and collection (decision 9).
- [ADR 0035](../../adr/0035-wishes-make-export-format-version-5.md) and spec 116 in part: version 5's `profile` has a second form (decision 12).
- Spec 122 ([#382](https://github.com/plainprogrammer/wyrmshoard/issues/382)) decision 1 and FR-1 in part: a departure also removes the departed member's working state in the household collection. Its AC-3.8 and Performance line ("no other page reads a household table") in part: every page with the account menu reads whether households show.
- [Spec 113](../113-households-design-system/spec.md) decision 4's table in part: a refused write on a lot's page lands on the card only when the card can be found through the collection it was drawn for (decision 7).

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md), [data portability](../../architecture/data-portability.md), [collection and lots](../../architecture/collection-and-lots.md) (working state), [scanner](../../architecture/scanner.md), [release and deploy](../../architecture/release-and-deploy.md) (the migrations and the upgrade check), the [design system](../../design-system/README.md)'s `CollectionSwitch`, `.claude/rules/multi-tenancy.md` and the export format document.

## Out of Scope (Future Considerations)

- Roles that limit who edits; a mark of who added a card; live refresh between members; a way to delete a household collection outright.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 0.1.0 | 2026-12-24 | First draft from #384, the households design, specs 113 and 120 and ADR 0030 |
| 0.2.0 | 2026-12-24 | Spec 122's owed rules (Story 9). Review round 1 (Fable; 1 blocking, 8 major, 12 minor, 3 questions) fixed: session-held records are scoped by collection; a write with no kind is refused once households show; working state is per member (Q6); the scanner's refusals and the switch's `return_to` are stated; the refusal to delete is the user model's; more live strings in decision 14 |
| 0.3.0 | 2026-12-24 | Review round 2 (Fable; 0 blocking, 2 major, 7 minor) fixed, not re-reviewed: making a household collection resets its members' choice; a departed or deleted member's working state goes, with a criterion; AC-9.2, AC-5.2, the unchecked list, the migrations' reversal and the supersession of spec 122 corrected |
| 1.0.0 | 2026-12-24 | Gate A: approved; Q1 ruled, spec 127 takes the wording; Q2 to Q6 pending the maintainer. No behaviour changes |
| 1.0.1 | 2026-12-24 | AC-3.6 corrected during execution: the apply takes no id, so there is no 404 for another member's previewed apply; it matches the Error Scenarios row. No behaviour changes |
| 1.0.2 | 2026-12-24 | Decision 13's preview sentences reworded on the coordinator's word after the implementation review: one line for a household's file, and a person's file is "a person's collection", not "your" |
