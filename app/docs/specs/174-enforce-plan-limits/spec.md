# Feature 174: A Plan's Limits Are Enforced

**Type:** architectural
**Status:** Approved at Gate A by the coordinator under the maintainer's delegation, 2026-12-27; Q1 to Q4 ruled by the maintainer, 2026-12-27
**Version:** 1.0.0
**Created:** 2026-12-27
**Last Updated:** 2026-12-27
**Branch:** `174-enforce-plan-limits`
**Issue:** [#394](https://github.com/plainprogrammer/wyrmshoard/issues/394), hosted lane
**Depends on:** [spec 162](../162-household-plan/spec.md) (plans, `Household#limits`), [spec 102](../102-hosted-mode-setting/spec.md) (`Hosted.on?`), [spec 120](../120-join-household-with-code/spec.md) (joining), the [households and hosted service design](../../superpowers/specs/2026-11-13-households-and-hosted-service-design.md) (decisions 6, 17, 18, "Limits")
**Frozen:** the current rules are in [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md), [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`data-portability.md`](../../architecture/data-portability.md), [`scanner.md`](../../architecture/scanner.md) and the [design system](../../design-system/README.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `121ea7c453325c14e0c9730035a283f32949049e`; read it with `git show 121ea7c453325c14e0c9730035a283f32949049e^:./docs/specs/174-enforce-plan-limits/plan.md`

---

## Problem Statement

Since spec 162 every household on a hosted instance is on a plan, and nothing asks what the plan allows. A Free household can hold any number of printings and take any number of members. The hosted service needs the limits to hold, without ever taking from a household the use of what it already has.

## Goals

- A household over its plan's limits is told so on the pages where it works.
- No way of adding can take a household past the margin over its limit.
- Reading, editing, removing, moving, deck building and export work the same at any size.
- A plan's member limit holds when a person joins.
- A self-hosted instance (hosted mode off) behaves and looks as it does today.

## Non-Goals

- Paying for a plan, prices or a list of plans to choose from (#397). No page offers anything for sale.
- What a downgrade does beyond the rules here (#398), and public sign-up (#396).
- Removing a member, a card or anything else from an over-limit household.
- Limiting quantities, wishes, proxies, decks, places or the AI quota.
- A usage meter below the limit, and any count of a household's cards on an admin page.
- A banner on the scanner's full-screen page: a refused add says why there.

## Terms

- **Printing:** a catalog entry. A card in another finish, condition, price or place is the same printing. It is the app's own word on the pages a collector reads (the card page's "2 printings", "Show all 12 printings", "Which printing did you get?"), so the sentences here say "different printings": not copies, which a printing may have many of, and not card names, which may have many printings.
- **Household count:** the number of distinct printings in lots across all of a household's accounts (each member's own collection and the household collection), borrowed copies included. Quantities, wishes and proxies are not counted.
- **Limit:** the plan's printing limit (Free: 500).
- **Margin:** how far past the limit a household may still add (Free: 50).
- **Ceiling:** limit plus margin (Free: 550). No addition takes the count past it.
- **Limited household:** hosted mode is on and the household's plan has a printing limit.
- **New printing:** one the household count does not include now.

## Users and Context

**Primary users:** the members of a household on a hosted instance.
**Secondary users:** the operator, who sets plans (spec 162) and can recount.
**User mental model:** the plan is the household's; "my cards and the shared ones count together".

## Decisions

1, 2, 9 and 15 are the maintainer's rulings of 2026-12-27. The rest follow from the issue, the design and the rulings, or are this spec's proposals, approved with it at Gate A.

1. **The margin is 50 printings** (ruled). It is a field of the plan's limits in `Household::Plan`, beside the limit: Free 50; a plan with no printing limit has no margin.
2. **The way to upgrade** (ruled) is: "ask whoever runs this site for a larger plan", beside removing something. An operator can set a household's plan by hand (spec 162), so it offers nothing that does not exist. No price, paid plan or link to buy is named (ruling 46, #390).
3. **What is refused is a new printing that would take the count past the ceiling.** More copies of a held printing, in any finish, condition, price or place, are never refused. At a count of 550 a new printing is refused; at 549 it is added. A household past the ceiling keeps everything and takes no new printing until its count is below 550; nothing remembers that it was over.
4. **The banner shows while the count is past the limit** (501 or more). At exactly 500 there is none. It shows on every page where the collection switch may be drawn: a signed-in page of a collection, the focused scanner pages excepted.
5. **The ceiling is judged on a live count inside the write,** read past the query cache once the write lock is held, never on the stored one. So two adds at once cannot both pass it, and a stale stored count can never refuse or admit anything.
6. **The stored count is for showing.** `households.entry_count` holds it, or nothing when it has not been counted; a reader that finds nothing counts and stores in one statement, only if there is still nothing stored, and shows what is then stored, so a removal committed meanwhile is never overwritten. In hosted mode a stored count is kept true by these, and by nothing else:
   - after every non-`GET` request of a signed-in user's page of a collection, their household's count is brought up to date: recounted and, if it differs, stored in one statement that counts and writes together, when the household is limited; forgotten when it is not. So a plan or registry change needs nothing;
   - a household forgets it when it gains or loses an account (a join, a leave, a removal) or one of its users is deleted;
   - the task `households:recount` recounts every household.
7. **Every add goes through one gate.** Add a copy, the card search's quick add, the scanner, number entry, Got it and a proxy's Add a new copy all add through `Lot.add!`, which asks the limit and raises an error of its own, never a validation error, carrying the count and the plan. Each of those answers it in its own place. Any other request that reaches it is answered by a fallback (back to the page it came from, with the refusal), so a later way of adding is limited with no further work. Import apply writes in bulk and asks the same limit itself. The gate asks `Hosted.on?` first and loads nothing when it is off.
8. **An import is all or nothing.** It is refused when it adds a new printing **and** the household count afterwards would be past the ceiling; only the count afterwards is judged, not the order of rows. A file that crosses the ceiling partway applies no row. A file that adds no new printing applies, whatever the count, so a re-import of the household's own export with changed quantities or conditions always works.
9. **Undo of a bulk removal is not an addition** (ruled). What this protects: **a household within its limit always gets its removed cards back.** An Undo is refused only when what it restores would leave the household count past both **twice the ceiling** and what the household held just before that removal. A household at or under its ceiling with one Undo pending cannot reach that: what it removed and what it can add meanwhile are each at most a ceiling's worth. So its cards come back, over the limit for a while if need be, with new printings refused as usual, and Undo never takes a household's count further than twice the ceiling or what it already held. A refused Undo writes nothing and keeps its record as it was; as today, the next removal ends it (spec 006 AC-7.6).
10. **Moving is never refused.** Every transfer between a member's collection and the household's (a lot, a selection, a deck), every borrow and return, Move copies and Add to deck change no household count.
11. **Joining asks the member limit only.** A join into a full household is refused at both steps, after the code has been judged (after "That code is for your own household."), and inside the join's write. A refused join does not use the code up and counts toward the attempt limit as any step does. The joiner's printings join the count; if that puts the household past its limit, the banner shows and new printings are refused. No current plan has both a member limit above 1 and a printing limit.
12. **A full household offers no new code.** Its household page says why, and a send of "Create an invitation code" is refused with the same sentence, whether or not a code is live. A live code stays shown and can be withdrawn; it works when the household has room.
13. **Leaving, removal and deletion are never refused.** The household a leaver starts is on Free and may already be past its limit.
14. **Sentences have two subjects.** While households don't show for the member (spec 123) they say "You have"; while they show they say "The household has", as spec 127 words the household collection.
15. **The count is the household's, so it can be inferred from** (ruled: accepted and recorded). In a household of several on a limited plan, an add at the ceiling that succeeds shows that the household already holds that printing, perhaps in another member's own collection, and the banner's figure includes what other members hold, though never which or whose. The design makes the count the household's (decision 18). Only an operator's choice, or a household of several that existed before plans (spec 162 decision 3), produces such a household: no plan with room for several has a printing limit. It is a new read across a household's accounts: a count and a yes or no for one printing, nothing of a lot.
16. **No ADR.** The rules live in the tenancy and accounts area doc.

**Accepted limits.**

- Writes made outside a signed-in request (a console) leave a stored count wrong until the next write or recount. Enforcement is unaffected.
- A busy database can skip the recount after a write, which leaves a stored count wrong until the next write or the task. Enforcement is unaffected.
- With hosted mode off no count is kept. An operator who turns it off and on again runs `households:recount`; until then a banner can be wrong, and no add is judged wrongly.
- A bulk removal made with hosted mode off records no count, so its Undo is not guarded.
- Lowering a limit or margin in the registry takes effect at once for every household, as any registry change does.

## User Stories

In Stories 1 to 5 hosted mode is on. "On Free at N" means a household on the Free plan whose count is N. Each sentence is written for a member for whom households don't show; where they show, "You have" reads "The household has", and "you would have" reads "the household would have" (decision 14). The new sentences get their rows in the household wording and result-line checks (spec 127).

### Story 1: A household past its limit is told so

**As a** member of a household past its plan's limit
**I want** to be told, and what I can do
**So that** a later refusal is no surprise

- [ ] **AC-1.1** Given Free at 501 to 549 When a member opens a page of a collection (the collection, the card search, a card page, decks, places, the wishlist, number entry, import, More) Then below the header, and below the collection switch where it is drawn, it reads "You have 501 different printings. The Free plan includes 500 and takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan."
- [ ] **AC-1.2** Given Free at 550 or more When such a page opens Then it reads "You have N different printings. The Free plan includes 500, so no new printing can be added. Everything already here can still be viewed, edited, moved and exported. Remove some, or ask whoever runs this site for a larger plan."
- [ ] **AC-1.3** Given households show for the member When the banner shows Then its subject is "The household has" in either collection, and its count is the household's.
- [ ] **AC-1.4** Given Free at 500, a household with no printing limit holding 600, or a visitor When any page opens Then there is no banner.
- [ ] **AC-1.5** Given a household past its limit When an admin page, the household page, the licences page or a scanner page opens Then it carries no banner.
- [ ] **AC-1.6** Given a household past its limit When enough printings are removed to bring it to 500 Then the next page has no banner.
- [ ] **AC-1.7** Given a count of six digits When the banner is drawn 360px and 375px wide in either theme Then nothing scrolls sideways and the whole sentence can be read.

### Story 2: No way of adding goes past the margin

**As** the operator
**I want** every way of adding to honour the ceiling
**So that** a plan means what it says

The refusal sentence, R, is: "Nothing was added. You have N different printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan." (N the live count.)

For AC-2.1 to AC-2.6: at a count of 500 or 549 a new printing is added; at 550 or past it, it is refused with R, status 422, and nothing at all is written; a held printing is added at any count.

- [ ] **AC-2.1** Add a copy: the form is drawn again with what was typed and R.
- [ ] **AC-2.2** The card search's and card page's quick add: R in the status line, the page otherwise unchanged; without scripting, the card page with R.
- [ ] **AC-2.3** The scanner's add: the selection stays open with R in the status line, and a refused first add opens no sitting. A reading already added answers as before, at any count.
- [ ] **AC-2.4** Number entry: the line comes back as typed with R, and a refused first line opens no list. A wishlist line is never refused.
- [ ] **AC-2.5** Got it on a wish: the form is drawn again with R; the wish is as it was, and an earlier Got it can still be undone.
- [ ] **AC-2.6** A proxy's Add a new copy: the form is drawn again with R, and the proxy's count is as it was.
- [ ] **AC-2.7** Given the household collection is the working collection, and a printing only a member's own collection holds When it is added there Then it is added at any count: the household holds it already.
- [ ] **AC-2.8** Given Free at 549 When two requests each add a different new printing at once Then exactly one is added, the other is refused, and the count is 550.
- [ ] **AC-2.9** Given Free at 540 and a file that would add 20 new printings When it is previewed Then the preview answers 200 and says, in place of "This file can be applied…": "This file can't be applied: you would have 560 different printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan." It offers no Apply and stores no upload; the rest of the preview is as today.
- [ ] **AC-2.10** Given a preview that could be applied, and the household has since gained printings so that applying would now be refused When Apply is sent Then 422 with the preview and AC-2.9's sentence, no row is applied, nothing of the collection changes, and the stored upload is removed.
- [ ] **AC-2.11** Given a file that would take the count to exactly 550 Then it applies in full. Given a household at 600: a file that adds no new printing applies; a file that removes 100 printings and adds 10 new ones applies (510); a file that removes ten and adds ten new ones is refused.
- [ ] **AC-2.12** Given an import into the household collection When it is judged Then the count is of all the household's accounts, as the file's replacement of the household collection would leave it.
- [ ] **AC-2.13** Given a stored plan key this version does not know, or a plan with no printing limit When anything is added Then it is never refused.

### Story 3: Nothing else is restricted

**As a** member of a household past its margin
**I want** to use everything I have
**So that** a limit never costs me my collection

Each with Free at 600.

- [ ] **AC-3.1** Given a lot When its quantity, finish, condition, price or location is edited, its copies are moved, or bulk move and bulk condition change are used Then each works.
- [ ] **AC-3.2** When a lot, a selection or a deck is moved between a member's collection and the household's, copies are borrowed into a deck or returned, or marked returned Then each works.
- [ ] **AC-3.3** When a deck is created, its format changed, free copies or a proxy added to it, a proxy swapped for an owned copy, or the deck checked or removed Then each works.
- [ ] **AC-3.4** When a lot or a selection is removed, a number-entry line or a scanner entry is undone, or a Got it is undone Then each works.
- [ ] **AC-3.5** When the collection is exported Then the file holds everything, and names no plan and no limit.
- [ ] **AC-3.6** Given a bulk removal in a household at or under its ceiling before it When its Undo is sent, however many new printings were added meanwhile Then every lot is restored.
- [ ] **AC-3.7** Given Free, a household at 550 that removes all 550 printings and adds 550 new ones When Undo is sent Then every lot is restored: 1,100 is exactly twice the ceiling.
- [ ] **AC-3.8** Given a household that held 601 before removing all of them, and has added 500 new ones since When Undo is sent Then 422 on the collection page with "Nothing restored. You would have 1,101 different printings, and the Free plan takes no new one past 550.", and nothing changes.
- [ ] **AC-3.9** Given a household that held 3,000 before removing 2,900 of them (past both the ceiling and twice it) When Undo is sent with nothing added since Then every lot is restored. When one new printing was added first Then it is refused as AC-3.8, with 3,001.

### Story 4: A full household takes no one

**As** the operator
**I want** the member limit to hold at the join
**So that** a Free household stays one person

A household is full when hosted mode is on and it has at least as many members as its plan allows.

- [ ] **AC-4.1** Given a manager of a Free household of one When they open the household page Then in place of "Create an invitation code" it reads "The Free plan allows 1 member, so nobody can join. Ask whoever runs this site for a larger plan.", and a send of that button answers 303 to the page with that sentence as the alert and makes no code.
- [ ] **AC-4.2** Given a full household with a live code When someone enters it Then 422 on their household page with "That household is full. Ask its manager." under the field, neither household changes, and the code stays.
- [ ] **AC-4.3** Given someone on the confirmation page, and the household has since become full (an operator set a smaller plan) When they confirm Then AC-4.2's answer, and nothing changes.
- [ ] **AC-4.4** Given a full household with a live code When its manager opens the household page Then the code and "Withdraw code" show with AC-4.1's sentence, its figure the plan's ("6 members").
- [ ] **AC-4.5** Given a household with more members than its plan allows When the manager opens the household page Then nobody is removed and it reads as AC-4.4 or AC-4.1.
- [ ] **AC-4.6** Given a plan with room When a person joins Then the join is as it is today, whatever either household's printing count.
- [ ] **AC-4.7** Given a member of a household past a limit When they leave, a manager removes them, or an admin deletes a user Then it works as today.

### Story 5: The stored count stays right

**As** the operator
**I want** the count kept and recountable
**So that** pages show the truth at little cost

- [ ] **AC-5.1** Given a household When any way of adding, removing, importing or undoing has answered Then its stored count equals its count of distinct printings, or is empty.
- [ ] **AC-5.2** Given a join, a leave, a removal, a deleted user, or a set plan followed by writes When a page of each household affected is next opened Then the banner reflects its count as it is now.
- [ ] **AC-5.3** Given stored counts that are wrong When `households:recount` runs Then every household's stored count equals its count, and it says how many households it recounted. It changes nothing else, `updated_at` included.
- [ ] **AC-5.4** Given a limited household whose count is stored When a page is opened Then the banner reads no lot.

### Story 6: A self-hosted instance is unchanged

All with hosted mode off.

- [ ] **AC-6.1** Given a household holding 600 printings on any stored plan key When each way of adding of Story 2 is used, and an import applied Then nothing is refused and there is no banner.
- [ ] **AC-6.2** Given such a household When a person joins it with a code and when its manager opens the household page Then both are as today.
- [ ] **AC-6.3** Given any page or write When it runs Then it makes no query it did not make before this feature, and stores no count.

## Functional Requirements

### FR-1: The household count and the ceiling

**Must:**
- Count by the Terms, over the household's accounts, inside the write that is being judged, holding the write lock before it reads, and past the query cache. The same for "is this printing already held".
- Ask `Hosted.on?` first, loading nothing when it is off, then `Household#limits`, so an unknown key and a plan without a limit mean unlimited.

**Must not:**
- Name a collectible type.
- Read the stored count to admit or refuse.

### FR-2: Refusals

**Must:**
- Leave the collection exactly as it was: no lot, list, sitting, wish change, proxy change or undo record. (A refused apply removes its stored upload, AC-2.10.)
- Say the refusal where the action's other refusals are said.

**Must not:**
- Offer anything for sale, or name a price or a paid plan.
- Refuse an edit, a move, a removal, an export or deck building.

### FR-3: The stored count and its task

**Must:**
- Follow decision 6, and never touch a household's `updated_at` for it.
- Recount one household at a time, each in its own short write.

### FR-4: The member limit

**Must:**
- Be asked inside the join's write, past the query cache.

## Design and Contracts

### Data Model

- `households.entry_count`: integer, nullable, no default. Nothing means not counted. No backfill: it is counted on first read.
- `bulk_removals.entries_before`: integer, nullable: the household count just before the removal, recorded in hosted mode on any plan, so a plan set between a removal and its Undo leaves the guard in place. With nothing there, the Undo is not guarded.
- One migration adds both; its way down drops the columns in place, rebuilding no table.
- Neither is collector data: the export is unchanged, and the backup holds them with the primary database.
- `Household::Plan::Limits` gains `margin` (Free 50; `nil` where `entries` is `nil`).

### Interface Contracts

- No new route or parameter. The refusals are new answers of existing actions, listed in Stories 2 and 4.
- **The gate's error** is a class of its own (not `ActiveRecord::RecordInvalid`, which the quick add and the scanner answer as the 9,999 cap), carrying the live count and the plan.
- **The import's verdict** is not a `CollectionImport::Refusal`: a file over the ceiling is still previewed. In apply it is a new outcome, judged inside the write after "nothing to change" and before the stale and unconfirmed checks. The preview's fingerprint cannot catch it (another member's adds don't change this collection's plan), which is why apply judges again.
- `bin/rails households:recount`: recounts every household; prints "Recounted N households."; exit 0.
- **Scanner files touched:** `Scanner::Sittings::EntriesController`, one more refusal of its add, and a comment in `Scanner::Sitting`.

## Non-Functional Requirements

### Performance

Added queries, at most:

| Where | Hosted off | Hosted, no printing limit | Hosted, limited |
|---|---|---|---|
| A page of a collection | 0 | 1 (the household) | 1; 2 more when nothing is stored (one counting store, one read) |
| An add of a held printing | 0 | 1 | 2 |
| An add of a new printing | 0 | 1 | 3 |
| After a non-`GET` request of a collection | 0 | 1 read; 1 write only when a stored count must be forgotten | 1 read; 1 write only when it changed |
| An import preview or apply, a bulk removal, its Undo | 0 | 1 to 2 | one household count and at most one read of the household's lot keys |

### Security

- The count and banner are the household's own, and decision 15 says what a member can infer from them. No admin page shows a count of a household's printings.
- No limit, count or plan is read from a request.

### Reliability

- The migration is safe to run unattended from any earlier version.
- The ceiling holds under concurrent writes, because writes are serialized and the count is read inside them.

## Hosted-door rules

- **Source terms allow hosting:** no new source. The Free cap is the figure to be put to Scryfall (#391), which may change it: it is one number in the registry.
- **The operator is not the user:** no admin view of a count or of contents.
- **Collector choices per account or user:** none added.
- **Bounded cost per account:** one integer per household, one per bulk-removal record, and the queries above; no background work.

## Supersedes

Each in part:

- [Spec 162](../162-household-plan/spec.md): decision 4 and FR-2's "Must not … refuse, warn about or count anything" (now enforced); its Non-Goal and AC-4.3 that no page a collector sees names a plan (in hosted mode the banner, the refusals and a full household's page name the household's own plan); AC-2.1's limits gain a margin.
- [Spec 120](../120-join-household-with-code/spec.md): its Non-Goal "A member limit" and AC-2.13 (hosted mode); decision 4 and AC-1.1 (a manager of a full household creates no code).
- [Spec 123](../123-household-shared-collection/spec.md) decision 8: decision 15 here says what the count reveals.
- [Spec 006](../006-collection-list-view/spec.md) AC-7.4: an Undo can be refused, far past the limit (decision 9).
- [Spec 025](../025-import-preview/spec.md) and [spec 028](../028-apply-import/spec.md) decision 13: a preview that can't be applied for the plan, and an apply outcome for it.
- Specs 004, 009, 026, 070 and 117: each way of adding gains a refusal.

## Area docs this changes

[Tenancy and accounts](../../architecture/tenancy-and-accounts.md) (the limits, the count, the join, "There is no member limit", the cross-account reads), [collection and lots](../../architecture/collection-and-lots.md) (the gate every add goes through, Undo), [data portability](../../architecture/data-portability.md) (the import's verdict), [scanner](../../architecture/scanner.md) (the refused add), `.claude/rules/multi-tenancy.md` (the count is read across a household's accounts), the design system (the banner), the README's "Hosted mode" section, `CLAUDE.md`'s Project Status line and the [specs index](../README.md).

## Error Scenarios

| Scenario | Expected behaviour |
|----------|--------------------|
| A refused add inside a larger write (number entry, scanner, Got it, Add a new copy) | The whole write rolls back |
| The stored count is empty or wrong | Adds are judged on a live count; the banner is right after the next write or recount |
| The database is busy when a count is stored or forgotten | The write is skipped and logged; a page shows the count it just made |
| A request of a page drawn before the household filled | Judged when it arrives |

## Open Questions

None. The margin, the wording of the way to upgrade, what the household-wide count may reveal and when an Undo may be refused were ruled by the maintainer on 2026-12-27 (decisions 1, 2, 9 and 15).

## Verification plan

- Request specs per way of adding (AC-2.1 to AC-2.12), each at counts of 500, 549, 550 and past it, in both hosted modes; request specs for Stories 1, 3, 4 and 6.
- A concurrency spec with two real connections for AC-2.8.
- A spec that every way of adding answers the gate's refusal, and the upgrade proof's next seed (`script/upgrade/seeds/next.rb`) carrying both new columns.
- Model specs for the count, the gate, the margin, the recount and the task; a migration spec.
- The queries added per page, measured and stated in `verification.md`.
- Screenshots of the banner and a refusal at phone and wide widths in both themes.

## Out of Scope

- #396, #397, #398.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-27 | Written from issue #394 and the households and hosted service design; two review rounds; approved at Gate A with the maintainer's four rulings |
