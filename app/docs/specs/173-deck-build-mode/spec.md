# Feature 173: Build mode — whittle a deck on its page

**Type:** architectural
**Status:** Approved
**Version:** 1.2.0
**Created:** 2026-12-27
**Last Updated:** 2026-12-27
**Branch:** `173-deck-build-mode`
**Frozen:** the current rules are in [`collection-and-lots.md`](../../architecture/collection-and-lots.md), [`data-portability.md`](../../architecture/data-portability.md) and [`tenancy-and-accounts.md`](../../architecture/tenancy-and-accounts.md) (whole spec); see the [specs index](../README.md)
**Plan:** retired in `aa6502be42467f616eda3c45050e31f80b059670`; read it with `git show aa6502be42467f616eda3c45050e31f80b059670^:./docs/specs/173-deck-build-mode/plan.md`

---

## Problem Statement

A collector who cuts a deck down to size does it from the reading deck page today, where every change is a trip to another page: one lot at a time, choosing where each copy goes every time, with the count out of sight (#260). Build mode is a mode of the deck page in which every card has a Cut and a move button, the deck's count against its format stays in view, and cut copies go to a place chosen once.

## Goals

- Every card of a deck can be cut, or moved between Considering and the deck's other zones, with one tap.
- A format that allows several copies of a card changes a row's copies one at a time on the row.
- The count against the format's target is on screen and current after every action.
- Cut copies go to one place, chosen once per sitting and named on screen.
- The last action can be undone.
- Everything works with scripting off.

## Non-Goals

- Finding a card in the deck (#350), the Cards view (#351), One card at a time (#352), adding cards (#353).
- Planned cards, "To pull", "To get" and the pull list (#348, #358).
- Borrowing from the household or returning borrowed copies in build mode (spec 142 keeps both on the reading pages).
- Turning a proxy into an owned copy in build mode (spec 070 keeps that on the reading page).
- Any change to the reading deck page beyond the one "Build" link.
- Swipe gestures of any kind.

## Users and Context

**Primary users:** a collector building or trimming a deck, often on a phone beside a box of cards.
**Secondary users:** members of a household who build the household's decks.
**Usage context:** a sitting of many small changes: cut a card, check the count, cut the next.
**User mental model:** "cut" takes a card out of the deck and puts the physical copy back in a box; a proxy is only a slot, so cutting it throws it away.

## Words

- **Row:** one printing in one zone, as the deck page lists it: its owned copies, its borrowed copies and its proxies.
- **Cut:** take a row's owned copies and proxies out of the deck. Owned copies go to the cuts place; proxies are removed.
- **Cuts place:** where cut copies go: one of the collection's places, or "no location".
- **Sitting:** one member's run of building one deck in one collection, open from their first change (saving a cuts place is one) until "Done".
- **Counted zone:** the zone the count in view is of (Magic: Main).
- **Free copy:** a copy the collection owns that is in no deck and is not borrowed (spec 070, `Lot.free`).

## User Stories

### Story 1: Enter build mode and see where the deck stands

**As a** collector
**I want** to open my deck in build mode
**So that** I see its zones and how far it is from its format's size

**Acceptance criteria:**

- [ ] **AC-1.1** Given a deck of the working collection When the collector opens its page Then it has a "Build" link to the deck's build page and nothing else on the page differs from before this feature; the same link is on the Check deck results page, and neither page scrolls sideways at 360px.
- [ ] **AC-1.2** Given a deck with cards in several zones When the collector opens build mode Then every zone of the deck is on the page with its rows, grouped as the deck page groups them, each row with its name (linking to the card page), set and number, cost, proxy and borrowed tags and legality marker, and an empty zone says "No cards in <Zone> yet."
- [ ] **AC-1.3** Given build mode under 992px of the page container When it opens with no zone, or an unknown zone key, named Then the counted zone is on screen and its tab is marked current, and each tab shows its zone's card count.
- [ ] **AC-1.4** Given build mode under 992px When the collector takes another zone's tab Then that zone is on screen, the address names it, and the browser's Back does not walk back through the tabs where scripting runs.
- [ ] **AC-1.5** Given build mode from 992px of the page container When it is drawn Then the zones are columns, no tabs are shown, and the shape panel is beside them.
- [ ] **AC-1.6** Given a Commander deck with one commander and 62 cards in Main (51 owned, 11 proxy) When build mode is drawn Then the count reads "Main 62 of 99", the split reads "51 owned · 11 proxy", the facts read "37 to go" beside the average, and the other zone's target reads "Commander 1 of 1" (from 992px).
- [ ] **AC-1.7** Given a Commander deck whose Commander zone holds none Then Main's target is 99 and the other target reads "Commander 0 of 1"; given it holds two, Main's target is 98 and the line reads "Commander 2".
- [ ] **AC-1.8** Given a constructed deck (Standard, Pioneer, Modern, Legacy, Vintage or Pauper) with 64 cards in Main and 11 in the Sideboard When build mode is drawn Then the count reads "Main 64 of 60", the facts name neither "to go" nor "over" (as at 60), and the other target reads "Sideboard 11 of 15".
- [ ] **AC-1.9** Given a constructed deck with 40 cards in Main When build mode is drawn Then the count reads "Main 40 of 60" and the facts read "20 to go".
- [ ] **AC-1.10** Given a Casual deck, or a deck whose format the instance no longer registers When build mode is drawn Then the count reads "Main N" with no target and no "to go".
- [ ] **AC-1.13** Given a Commander deck with 101 cards in Main and one commander Then the facts read "2 over".
- [ ] **AC-1.14** Given a split part of none (no proxy, or no borrowed copy) Then the split leaves it out, and a counted zone with no cards has no split line.
- [ ] **AC-1.15** Given a row of another collectible than the deck's (kept through a change of format) Then it has Cut and move only and is left out of the count and split, as Check deck leaves it out; its zone's tab still counts it.
- [ ] **AC-1.11** Given a deck with borrowed copies in the counted zone When build mode is drawn Then the split names them after owned ("2 borrowed") and never counts them as owned.
- [ ] **AC-1.12** Given build mode When the collector takes "Done" Then the deck's reading page opens and the sitting is over: the next visit to build mode reads "Cuts go to no location" and offers no Undo.

### Story 2: Cut a card and move a card

**As a** collector
**I want** a Cut and a move button on every card
**So that** I whittle the deck without leaving the page

**Acceptance criteria:**

- [ ] **AC-2.1** Given a sitting whose cuts place is "Bulk box 2" and a row of 2 owned copies When the collector takes Cut Then both copies are in Bulk box 2 with their finish, condition and price paid kept, merged into a matching lot there, the row is gone, the count has fallen by 2 and the last action reads as the table of sentences gives.
- [ ] **AC-2.2** Given no cuts place When the collector takes Cut on an owned row Then the copies have no location and the last action says "to no location".
- [ ] **AC-2.3** Given a row of proxies only When the collector takes Cut Then the proxies are removed and no lot is written.
- [ ] **AC-2.4** Given a row with owned copies and proxies When the collector takes Cut Then the owned copies go to the cuts place and the proxies are removed.
- [ ] **AC-2.5** Given a row with owned and borrowed copies When the collector takes Cut Then the owned copies and proxies leave, the borrowed copies stay in the row, and the last action says they stay until returned.
- [ ] **AC-2.6** Given a row of borrowed copies only When build mode is drawn Then the row has no Cut, move or stepper button and says in words that borrowed copies leave by a return.
- [ ] **AC-2.7** Given a row in Considering of a deck whose other zones are Main and Sideboard When it is drawn Then it has one button for each, "To Main" and "To Sideboard" ("Move to Main" and "Move to Sideboard" under 992px); a Commander deck's has "To Commander" and "To Main".
- [ ] **AC-2.8** Given a row in a zone that is not Considering When it is drawn Then it has one move button, to Considering.
- [ ] **AC-2.9** Given a row with owned copies and proxies When the collector takes a move button Then all of them are in the target zone, merged with that zone's matching lots and proxy lines, the source row is gone, and any borrowed copies stay, which the last action says.
- [ ] **AC-2.10** Given a move or a Cut that would put more than 9,999 copies or proxies in one lot or proxy line When the collector takes it Then nothing changes and the page says so.
- [ ] **AC-2.11** Given build mode When the collector takes "Change" beside the cuts line Then a page offers the collection's places and "no location", with Save and Cancel; after Save the cuts line names the chosen place and later cuts go there.
- [ ] **AC-2.12** Given a sitting whose cuts place is removed from the Locations page When build mode is next drawn Then the line reads "Cuts go to no location".
- [ ] **AC-2.13** Given two decks, or two members building one household deck When one sets a cuts place Then the other sitting's cuts place is unchanged.
- [ ] **AC-2.14** Given a row holding a copy whose stored finish or condition its collectible no longer offers When the collector takes Cut, a move or "One fewer" Then the copy moves as it is, with that finish and condition.
- [ ] **AC-2.15** Given a deck of a collectible that answers nothing for build mode When build mode is drawn Then rows have Cut and move and no stepper, and the count is the first zone's with no target.
- [ ] **AC-2.16** Given scripting is on and an action has just changed the rows When a second press by pointer or touch lands, within a short moment of the change, on a row other than the one acted on (or on "Undo") Then nothing is sent. Presses on the surviving row that was acted on act at once, so the stepper can be pressed repeatedly; a keyboard press is never held back; after the moment every press acts.
- [ ] **AC-2.17** Given scripting is on and a key is held on a row button (or "Undo") When the keyboard repeats the press Then the repeats send nothing, so a held Enter acts once; each separate deliberate press acts at once.
- [ ] **AC-2.18** Given a row of more than 300 lots (a named constant) When any of its buttons is pressed Then 422 and nothing changes, the sitting and its last action included, with "This row holds too many separate lots to change at once. Move them in bulk mode from your collection." ("from the household collection" there); given exactly 300 the button acts. "Undo" returns what the action recorded, however many lots the row holds by then.

### Story 3: Step a row's copies

**As a** collector building a format that allows several copies
**I want** to add or take one copy on the row
**So that** I settle on two or three without leaving the list

**Acceptance criteria:**

- [ ] **AC-3.1** Given a row whose card may have more than one copy in the deck's format (in Casual every card may) When it is drawn Then it has a stepper with the row's copy count (owned, borrowed and proxy).
- [ ] **AC-3.2** Given a Commander or Vintage-restricted row whose card may have one copy and that holds one Then it has no stepper; given the row's total is two or more, it has one; given a basic land, or a card whose text allows any number, in a Commander deck, it has one.
- [ ] **AC-3.3** Given a row with 1 proxy and 3 owned copies When the collector takes "One fewer" Then the proxy goes first (of two proxy lines, the one with the higher id); taken again, one owned copy goes to the cuts place, from the row's lot with the higher id.
- [ ] **AC-3.4** Given a row of one owned copy or one proxy When the collector takes "One fewer" Then the row leaves the zone, as with Cut.
- [ ] **AC-3.5** Given a row of borrowed copies plus none owned or proxied Then "One fewer" is not offered (AC-2.6).
- [ ] **AC-3.6** Given a free copy of the row's printing When the collector takes "One more" Then one such copy is in the row's zone, taken in Add to deck's order among that printing's free lots, and the last action says which place it came from.
- [ ] **AC-3.7** Given free copies of another printing of the card but none of the row's printing When the row is drawn Then "One more" is disabled and the row says "No free copy of this printing to add."
- [ ] **AC-3.8** Given a card at its copy limit in the zones the limit counts (the deck check's limit and zones: for example 4 across Main and Sideboard, counting owned, borrowed and proxy of any printing) When one of its rows in those zones is drawn Then "One more" is disabled and the row says "At the limit of 4 copies." ("of 1 copy"; "At the limit: restricted to 1." where the rules give that reason); a row in Considering is never held to the limit.
- [ ] **AC-3.9** Given "One more" is enabled Then the row names the place the next copy comes from and the free copies of the printing there ("2 free in Binder 2", "1 free with no location"); the reason of a disabled "One more" is text on the row and the button's accessible description.
- [ ] **AC-3.10** Given a request for "One more" that the page would not offer (at the limit, or no free copy) When it arrives Then nothing changes and the answer says why.
- [ ] **AC-3.11** Given the next free copy in order has a finish or condition no longer offered When "One more" is taken Then nothing changes and the answer says it can't be moved into the deck, as Add to deck says.
- [ ] **AC-3.12** Given that next free copy When the row is drawn Then "One more" is disabled and the row says the same.

### Story 4: Undo the last action

**As a** collector
**I want** to undo what I just did
**So that** a wrong tap costs nothing

**Acceptance criteria:**

- [ ] **AC-4.1** Given any Cut, move, "One fewer" or "One more" When build mode is drawn Then the foot bar says what happened and has "Undo", and only the latest action is offered.
- [ ] **AC-4.2** Given a Cut or a move, and nothing it touched changed since When the collector takes "Undo" Then the zone holds the same copies by printing, finish, condition and price paid as before and the same proxy quantities, merged into what is there now, the bar says it was undone and no Undo is offered. Lot ids and added times are not restored.
- [ ] **AC-4.3** Given any lot identity the action moved now has fewer copies where the action left it than the action moved, or a proxy line it added to now holds fewer than it added When the collector takes "Undo" Then nothing changes and the bar says it can't be undone.
- [ ] **AC-4.4** Given other copies or proxies were added since to the place or zone the action left things in, or to the row it came from When the collector takes "Undo" Then exactly the action's own numbers go back, merged, and the rest stay.
- [ ] **AC-4.5** Given putting them back would pass 9,999 in a lot or proxy line When "Undo" is taken Then nothing changes and the answer names the limit.
- [ ] **AC-4.6** Given a place a copy came from has been removed since When the collector undoes a "One more" or "One fewer" Then the copy goes back with no location, or to the zone it left.
- [ ] **AC-4.7** Given an Undo sent twice, or sent from a page drawn before a later action When it arrives Then it changes nothing: the second finds nothing to undo, and an older page's Undo never undoes the later action.
- [ ] **AC-4.8** Given the zone the action touched is gone (a change of format) When Undo is sent Then nothing changes and the answer says it can't be undone; a removed deck answers 404.

### Story 5: A change is made once, in the right collection

**As a** collector
**I want** double taps and old tabs to do no harm
**So that** my inventory stays right

**Acceptance criteria:**

- [ ] **AC-5.1** Given any row action sent twice When the second arrives Then the row no longer matches what the page showed, nothing changes, and the answer (422) is the build page with "That card changed since this page was drawn. Nothing was changed." above it.
- [ ] **AC-5.2** Given a page drawn before the cuts place changed When its Cut or "One fewer" arrives Then nothing changes and the answer says the cuts place changed; a move or "One more" from that page still acts, since it uses no cuts place.
- [ ] **AC-5.3** Given another account's deck or place, a zone key the deck doesn't have, or a printing id the catalog doesn't have When any build page or action names it Then the answer is 404 and nothing changes; a known printing with no row in that zone is a changed row (AC-5.1).
- [ ] **AC-5.4** Given a page drawn for the member's own collection When its form is sent while they work in the household collection (or the reverse) Then it is refused as every other write is (spec 123 decision 7).
- [ ] **AC-5.5** Given the household collection When a member acts in build mode Then every last-action line ends "in the household collection." and the cuts places offered are the household's.
- [ ] **AC-5.6** Given a signed-out visitor When they ask for any build page or action Then they are sent to sign in.
- [ ] **AC-5.7** Given a borrowed lot When any build action runs Then the lot's quantity, place and loan are unchanged, and every new write route has its row in `spec/requests/borrowed_lot_closed_spec.rb`.
- [ ] **AC-5.8** Given the core build-mode files Then they are in the list `spec/deck_core_spec.rb` reads, which finds no format, collectible or zone key but `considering` in them.

### Story 6: Phones, no scripting and large decks

**As a** collector on a phone
**I want** build mode to stay usable
**So that** I can cut with one hand beside the box

**Acceptance criteria:**

- [ ] **AC-6.1** Given scripting is off When the collector takes any button, tab, "Change", "Undo" or "Done" Then it does what it does with scripting on, and the answered page shows the last action and the zone acted in.
- [ ] **AC-6.2** Given scripting is on When an action succeeds Then the page updates in place at the same scroll position, the count, tabs and rows are current, the last action is announced by the status region, and focus stays on the pressed button when it is still there and enabled, or else moves to the same button of the next row in the zone (the previous row when it was the last, the zone's empty sentence when none is left), and to "Undo" only when none of those exists.
- [ ] **AC-6.3** Given a 360px-wide screen, both themes, a 60-character deck name, place name and card name, and a row with every button When build mode is drawn Then nothing scrolls sideways, every button is at least 44px high and wide and fully shows its words, and a focused control is not under the count block or the foot bar.
- [ ] **AC-6.4** Given a deck of 20 rows and one of 200 rows When build mode is drawn Then both run the same number of database queries.
- [ ] **AC-6.5** Given a deck of 20 rows and one of 200 rows When the same action is taken on a row of each Then both run the same number of database queries.

## Functional Requirements

### FR-1: The build page

**Must:**
- Be its own address under the deck, `/decks/:id/build`, with the zone on screen named in the query by its key (`?zone=`).
- Use the build-mode patterns of spec 164 as drawn (`BuildMode`, `BuildRow`), with the app bar's deck name and "Done" on a phone and the page head from 640px, and keep "Check deck", which opens the existing check page.
- Take the counted zone and every target from the collectible's extension, and each card's copy limit and the zones it counts across from the same rules Check deck uses, so the two can't disagree.
- Put "Done" in a form (no fetch of a link changes state) and "Change" as a link, so both work without scripting.

**Must not:**
- Name a format, a zone key other than `considering`, or a collectible in a core build-mode file.
- Draw a view switch, a find box, an add field or a pull-list link.
- Store anything when the page is only read.

### FR-2: The targets and row controls of Magic

| Format | Counted zone | Target | Other targets | Copy limit, counted across |
|---|---|---|---|---|
| Commander | Main | 100 minus the commanders held, taken as 1 when none, exact (never below 0) | Commander "N of 1"; "Commander N" from two | 1; Commander and Main |
| Standard, Pioneer, Modern, Legacy, Vintage, Pauper | Main | at least 60 | Sideboard "N of 15" | 4; Main and Sideboard |
| Casual, or a format the extension no longer registers | Main | none | none | none |

**Must:**
- Apply each card's own limit as the deck check does (spec 079 decision 3): basic lands and any-number cards are never limited, a stated number holds, Vintage's restricted cards have 1.
- Show the count as "<Zone> N of T" whenever there is a target, "T minus N to go" under it, "N minus T over" above an exact target, and nothing at it or above a minimum.
- Count only the counted zone in the count and its split, and only the deck's own collectible.
- Show the average, the curve and the curve's words as the deck's shape gives them (spec 069), whose zones may be more than the counted one (Magic: Commander and Main), the curve drawn small under 992px.

**Must not:**
- Refuse a move because of a copy limit or a zone's size: the check stays on demand (spec 079).

### FR-3: Actions

**Must:**
- Write each action all or nothing, in one write.
- Re-read the row and the free copies inside the write, and refuse the action when the row's owned, borrowed or proxy count is not what the page showed. Cut and "One fewer" also refuse when the cuts place is not the one shown.
- Move lots as they are in Cut, move, "One fewer" and Undo, whatever finish or condition they hold, as bulk Move to… does; "One more" keeps Add to deck's refusal.
- Treat a row that is gone as a changed row, not as a missing page.

**Must not:**
- Change a borrowed lot (spec 142).
- Borrow from the household, or take a copy out of another deck, to satisfy "One more".

### FR-4: The sitting

**Must:**
- Keep the cuts place and the last action per member, per collection and per deck, across page loads and devices, from the first change until "Done".
- End with the deck (removed, or moved to the other collection), with the member (deleted, or leaving the household, for the household collection) and with an import apply that writes a lot or a proxy, which ends every member's build sitting in that collection.

**Must not:**
- Appear in an export; it is working state, listed as left out in the export document's Coverage.

## The last-action sentences

The card is named without its set, and a zone without its deck, as the design's lines are: the page is the deck. A count of 1 is left out of Cut and Move.

| Action | Sentence |
|---|---|
| Cut, owned copies | "Cut Evolution Sage to Bulk box 2." / "Cut 4 Evolution Sage to Bulk box 2." ("to no location") |
| Cut, proxies only | "Cut Evolution Sage: removed 1 proxy." / "… removed 2 proxies." |
| Cut, both | "Cut 2 Evolution Sage to Bulk box 2 and removed 1 proxy." |
| Move | "Moved Evolution Sage to Sideboard." / "Moved 4 Evolution Sage to Sideboard." (owned and proxies) |
| Cut or move leaving borrowed copies | adds " 1 borrowed copy stays until returned." / " 2 borrowed copies stay until returned." |
| One fewer, a proxy | "Removed 1 proxy of Evolution Sage." |
| One fewer, an owned copy | "Took 1 Evolution Sage out to Bulk box 2." |
| One more | "Added 1 Evolution Sage from Binder 2." ("from no location") |
| Undone | "Undone: Evolution Sage is back as it was." |

In the household collection each sentence ends "in the household collection." before its full stop. A household's deck holds no borrowed copy, so the two additions never meet.

## Design and Contracts

### Data Model

- **Build sitting:** the collection (`account_id`), the member, the deck; an optional cuts place (nulled when the place goes); the latest action, or none. At most one per collection, member and deck. It goes with its deck.
- The latest action records enough to put back what it changed and to tell whether that still holds: the copies it moved (from where, to where, how many, their lot identity) and the proxy quantities it added or removed (zone, printing, finish). It is judged as Got it's Undo is (spec 117): each identity must still hold at least the moved number where the action left it.
- Lots, proxies, loans and decks are unchanged in shape.
- Build mode is a new writer of proxies (Cut, move, "One fewer", Undo); the area doc's list of them and `spec/models/lot_proxy_isolation_spec.rb` gain it.

### Interface Contracts

Under `/decks/:deck_id`, the zone by its key and the printing by its catalog id:

| Request | Does |
|---|---|
| `GET build` | The build page |
| `DELETE build` | Done |
| `GET build/cuts_place`, `PATCH build/cuts_place` | The picker and its save |
| `POST build/zones/:zone/cards/:entry_id/cut` | Cut |
| `POST build/zones/:zone/cards/:entry_id/move` (`to` = zone key) | Move |
| `POST` and `DELETE build/zones/:zone/cards/:entry_id/copy` | One more, one fewer |
| `POST build/undo` | Undo |

- Every write is a form that carries the collection it was drawn for; a row's also carries the counts it showed (and, for Cut and "One fewer", the cuts place); Undo carries which action it means.
- Success: 303 back to the build page on the same zone. Refusal, "nothing to undo" included: 422 with the build page and the sentence in the page's alert region. Unknown or foreign record: 404.
- The collectible extension gains an optional answer on the collecting vocabulary: for a deck's format key, registered or not, and the deck's zone counts, the counted zone's key and each target (a zone key, a number, and whether it is exact, a minimum or a maximum). Limits come from the existing `deck_rules`. With no such answer, or one naming a counted zone the deck doesn't have, the count is the first zone in page order with no target; with no answer no row steps. The contract is written once, in the seam's comment.

## Non-Functional Requirements

### Performance

- The build page's queries don't grow with rows, lots, proxies or zones (AC-6.4); an action's don't grow with the deck (AC-6.5).

### Security

- Every read and write is scoped to the working collection; the sitting also to the signed-in member. Writes need the CSRF token and the drawn-for collection like every form.

### Reliability

- A repeat or a stale page changes nothing (AC-4.7, AC-5.1, AC-5.2). Two accepted limits, as specs 154, 159 and 165 record them: a row that is back at the shown counts (Cut, Undo, the old Cut sent again) is acted on; and a double click with scripting off shows the refusal although the first send acted (the refused page still shows that action and its Undo).

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| The row changed or is gone since the page was drawn | 422, "That card changed since this page was drawn. Nothing was changed." |
| The cuts place changed since the page was drawn | 422, "The cuts place changed since this page was drawn. Nothing was changed." |
| A lot or proxy line would pass 9,999 (Cut, move, "One more", Undo) | 422, nothing changed, the sentence names the limit |
| "One more" whose copy has a finish or condition no longer offered | 422, the sentence Add to deck gives |
| "One more" with no free copy, or at the limit | 422, the row's own reason |
| Undo after the copies changed | 422, "That can't be undone: those copies have changed since. Nothing was changed." |
| Undo with nothing to undo, or for an older action | 422, "There's nothing to undo." |
| The chosen cuts place is gone when saved | 404 |
| The deck is another account's or gone; a row action names a zone the deck doesn't have | 404 |

## Decisions

Made while writing and on review; the coordinator and maintainer can change them. D1 and D2 are the coordinator's rulings of 2026-12-27.

| # | Decision | Why |
|---|---|---|
| D1 | A Considering row has one move button per other zone; other rows only "To Considering" | The issue's outcome: one tap between Considering and the other zones |
| D2 | "One more" takes only free copies of the row's printing, else is disabled and says why | Choosing a proxy is the collector's act; adding proxies is #353 |
| D3 | Cut and move act on the whole row; splitting one row between zones is not offered in build mode | "Cut: take a card out of the deck" (design system); the stepper takes single copies |
| D4 | A row holding only borrowed copies has no buttons; a mixed row's buttons leave the borrowed copies | A borrowed copy changes only by a return (spec 142) |
| D5 | A row steps when its card may have more than one copy, or its total is already more than one | A one-copy format still has basic lands, and an illegal second copy needs a way out |
| D6 | Commander: Main's target is 100 minus the commanders held (1 when none); "Commander N of 1", and "Commander N" from two | Agrees with Check deck (commander plus Main exactly 100) once a commander is held; with none, the target of 99 assumes the one still to come, as drawn. Partners don't read "2 of 1" |
| D7 | The cuts place and last action are kept per member, collection and deck until "Done", however long; the default is no location; a deck or zone is never a cuts place | "A place set once per sitting, as the scanner keeps a sitting's destination" (design); the scanner's has no clock either |
| D8 | One Undo, of the latest of any of the four actions | The design asks Undo of every Cut or move; a stepper press is the same kind of change |
| D9 | Lots move as they are, without judging their stored finish or condition again | Otherwise such a card could never leave the deck |
| D10 | The count keeps "of T" above a minimum ("Main 64 of 60") | `BuildMode.md`: "Main 62" alone is the no-target state |
| D11 | After a row leaves, focus goes to the next row's same button | Whittling a list by keyboard stays in the list |
| D12 | A row button acts on at most 300 lots; bulk mode moves a larger row | A limit on one write, as spec 140 decision 9 sets for a bulk move; measured inside spec 006's bar for a write |

## Areas and supersessions

- Area docs: [collection and lots](../../architecture/collection-and-lots.md) (decks: build mode and its sitting; the writers of proxies; a sitting per member, collection and deck, beside the working state that is one per member and collection) and [data portability](../../architecture/data-portability.md) where it covers what an apply ends; `docs/export-format/README.md` Coverage (a left-out table).
- Design system: the "Build mode" section of its README, `BuildMode.md` and `BuildRow.md` stop saying no view draws them, and take what differs: "Done" in a form, "Change" as a link, a stepper on a one-copy format's basic land, the borrowed-only row's sentence, the refusal line.
- Supersedes spec 068 AC-7.11 in part: an apply that writes a proxy and no lot ends the build sittings, and still clears no list that points at lots. Nothing else in behaviour is superseded. The reading deck page (spec 066) gains one link. The list of a member's working state (spec 123 decision 9) gains the build sitting.

## Out of Scope (Future Considerations)

- #348, #350, #351, #352, #353, #358. Their seams: a zone's rows are drawn by their own parts, so a view switch and find box can stand above them; the sitting's cuts place serves every view; an added card is one more kind of last action.

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-27 | Initial spec |
| 1.1.0 | 2026-12-27 | AC-2.17, a held key acts once (Gate B) |
| 1.2.0 | 2026-12-27 | AC-2.18 and D12, the most lots one row button acts on (ruled by the coordinator after the implementation review); the supersession of 068 AC-7.11 stated |
