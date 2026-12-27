# Feature 163: Set a language for a scanner sitting

**Type:** architectural
**Status:** Approved
**Version:** 1.0.5
**Created:** 2026-12-26
**Last Updated:** 2026-12-26
**Branch:** `163-sitting-language`
**Issue:** [#58](https://github.com/plainprogrammer/wyrmshoard/issues/58) (roadmap item 21c)
**Area docs that change:** [scanner](../../architecture/scanner.md); the design system's [Scanner](../../design-system/components/Scanner.md) and [StatusBand](../../design-system/components/StatusBand.md)
**Plan:** retired in `1698db4b0732270ea93a231c3b0004e3e47ff69e`; read it with `git show 1698db4b0732270ea93a231c3b0004e3e47ff69e^:./docs/specs/163-sitting-language/plan.md`
**Frozen:** the current rules are in [`scanner.md`](../../architecture/scanner.md), [`catalog-core.md`](../../architecture/catalog-core.md) and [`catalog-operations.md`](../../architecture/catalog-operations.md) (whole spec); see the [specs index](../README.md)

---

## Problem Statement

A collector with a pile of cards in one language, say Japanese, gets English printings offered by the scanner, or one Japanese printing followed by English ones when the collector line was read. They have no way to say which language the pile is in, so each card takes a search for the right printing, or goes in as the wrong one. A sitting already holds the condition and the place for its cards; language is the third thing that is the same across a pile.

A language belongs to the catalog entry, not to the lot (ADR 0019), so setting it chooses among printings. It records nothing new about a copy.

## Goals

- A collector sets one language for a sitting, sees it on the scanner's top bar, and each card with a printing in it is offered in it.
- A printing that isn't in the sitting's language is never offered without the page saying so.
- With no language set, the scanner reads, offers and adds as it did before.

## Non-Goals

- Recognising non-English cards: no new OCR model, no non-English names in the name index ([#55](https://github.com/plainprogrammer/wyrmshoard/issues/55); decision 2 says what that limits).
- Any change to how a card is read or ranked.
- A default language for an account or user, or a language outside the scanner (number entry has its own).
- Changing the language of copies already added.
- A way to add one card in another language without changing the sitting's language (decision 7).
- Continuous capture ([#54](https://github.com/plainprogrammer/wyrmshoard/issues/54)).
- A stale forgery token on add, Set or Undo ([#612](https://github.com/plainprogrammer/wyrmshoard/issues/612)), though it touches the same sheet.

## Users and Context

**Primary users:** a collector scanning a pile of cards in one language, on an instance whose catalog holds that language (`WYRMS_HOARD_MTG_LANGUAGES`).
**Secondary users:** the self-hoster, who chooses which languages the catalog holds.
**Usage context:** set once before or during a sitting, on a phone, and left until the pile is done.
**User mental model:** "these cards are Japanese", as "these cards are near mint" and "these go in the blue binder".

## Terms

- **Sitting's language:** the language chosen for a sitting, one of the catalog's language codes, or none.
- **Held languages:** the languages of the last applied refresh of the scanned collectible's catalog. None before a first applied refresh.
- **Read printing:** a candidate's printing as the reading ranked it, before the language step.
- **Line's set, number and language:** what the collector line was read as, any of which may be missing.
- **Twin:** the card's searchable printing in the sitting's language whose set and collector number equal the **read printing's**, compared as stored; were there two, the first in catalog order. A read printing already in that language and not retired is its own twin, searchable or not (a token or an art card can be read by its collector line).
- **Language step:** turning read printings into the printings offered, in the sitting's language. It runs after reading and ranking.
- **No printing:** the card has no twin and no searchable printing in the sitting's language.

## Decisions

Decision 1 is the maintainer's ruling. The others were proposed by the spec's author and approved at Gate A (2026-12-26, the coordinator under the maintainer's delegation). The coordinator listed decision 3 step 3, decision 7's last line and the first accepted limit for the maintainer, who may still change them.

### 1. This runs ahead of the spikes (ruled)

Roadmap item 21 is ordered after the spikes [#52](https://github.com/plainprogrammer/wyrmshoard/issues/52) to [#55](https://github.com/plainprogrammer/wyrmshoard/issues/55), and spec 040 decision 1 and spec 042 decision 1 let 21a and 21b run first. **Ruling (maintainer, 2026-12-26): 21c runs ahead of them too.**

The assessment the ruling was given (read from the code and the issues, nothing run): no spike outcome forces rework of the stored choice, the sheet's field, the top bar or the add path, because the language is applied after recognition and ranking (decision 3).

| Spike | What it could change | Contact with this spec |
|---|---|---|
| #52 art margin | `MTG::Reading::ART_MARGIN`, or a gap rule in the art evidence | None: art evidence ranks English printings, before the language step |
| #53 detection on live frames | The page's scripts | None: the reading request is unchanged |
| #54 continuous capture | Whether an add needs a tap | No code contact. **For #54's build spec:** this spec relies on the collector's tap when the offered printing may not be what is in hand (no printing, or a card that reads as another language). An add with no tap must stop and ask there |
| #55 Japanese cards | Japanese name candidates, perhaps a second OCR model | The one point of contact, and additive. A candidate that arrives already in the sitting's language is its own twin. The sitting's language is a natural input for choosing a model. Were detection per card ruled instead, a set language stays as the collector's override |

Measurement mode records the reading, so what it records of a reading doesn't change. Its add events rank the offered printing, so a measured sitting is run with no language set, as the spikes are.

### 2. The limit until #55

The language step chooses a printing after a card has been identified. It identifies nothing. The scanner reads names with an English model against English names (ADRs 0001, 0003), so **a card whose printed name isn't English is identified only by its collector line** (set code and number, printed on cards from M15 on; how well it reads on non-English cards is not measured) **or by art matching**, which an instance opts into and which knows only artwork that has an English printing. A card identified by neither gets "No card matches what was read", or, where a misread name resembles other names, those cards as possible cards, as today; with a language set they show in that language.

### 3. The language step runs after ranking

Reading and ranking take no language. The language step maps a candidate's read printing to:

1. its **twin**, else
2. the card's first printing in that language, in the order of the card's other printings (shared artwork, the line's set and number, the line's set, the line's number, the rest; newest first), else
3. with **no printing**, the read printing, unchanged.

In a printings row the other items are the card's printings in that language, or, with no printing, the row is the one today's rules draw. With no language set there is no language step.

### 4. When the sheet shows the field

The destination sheet has a "Language" select, after Location, when the catalog holds two or more languages, or the sitting holds a language. With one held language and none set there is no field and no new line, as Location has none for an account with no place. Its first option is "Not set"; then the held languages by name, in the vocabulary's order, which starts with English.

### 5. A dropped language is kept

A sitting's language that the catalog no longer holds stays stored. The field shows it as "Japanese (not in the catalog)", the top bar keeps its code, and every card is then "no printing", so each offer says so (decision 7). The collector clears it, or the operator brings the language back and it works again after the next refresh. Only a "Set" clears it. (A refresh that fails after retiring a language leaves it listed as held until the next one applies: the offers say "no printing" while the field still shows the plain name.)

### 6. Where the language shows

- **Top bar:** the destination value ends with the catalog's code, "Blue binder · NM · JA", "No location · JA". The code is never cut by the ellipsis that cuts a long value, and the button's accessible name has the language's name in the code's place.
- **Words:** the list sheet's title, its empty-list line and "Set"'s answer name it after the condition: "This sitting: 12 cards, Near mint, Japanese, in Blue binder", "Cards you scan now: Near mint, Japanese, in Blue binder." An unset language adds no words.
- **Panel:** each card's details line shows its printing's code as a tag beside the set and number. The band's hidden sentence ends with the language's name: "Printing 2 of 3: ‹name›, ‹set›, ‹SET · number›, Japanese." A name heading that shows a printed name in another language is marked with that language's tag (`lang`: `ja`, `zh-Hans`), where it has one.
- **After an add:** the line is unchanged when the printing added is in the sitting's language; otherwise it ends with the printing's language, "Added Lightning Bolt STA · 105, foil, English".

All of it applies only while the sitting has a language. The list sheet's entry lines are unchanged.

### 7. What the page says when the offer may not be what's in hand

In a printings row, the first item's band is the first of these that holds; the two new ones are warnings with the alert triangle:

| Order | When | Band |
|---|---|---|
| 1 | No printing | "No Japanese printing of this card." |
| 2 | The line's language is read and is not the sitting's, whether or not the catalog holds it | "Read as English, not Japanese. Check before you add." |
| 3 | The offered printing isn't the twin | "Printing not confirmed. Swipe to check." (today's) |
| 4 | Otherwise | today's band for the evidence |

A possible-cards row keeps "Not sure of this card. Check it against your capture." Its panels say rows 1 and 2 in a line each, "No Japanese printing of this card." and "Read as English, not Japanese.", and the same words join that panel's hidden band sentence, so they are announced with the card. The names in the sentences are the languages' own.

A card that is not in the sitting's language is added by changing the language in the sheet and scanning it again.

### 8. "Set" drops a shown result when it changes the language

The result on screen holds printings of the old language. A "Set" that changes the language while a selection shows therefore empties the selection and the pane's sentence, the camera is live again, and the sheet's sentence ends "Scan the card again." With no selection on screen the sentence has no such ending (AC-1.2). The selection carries a hidden field tied to the sheet's form, so the server knows that one shows, with no script-held state. A "Set" that leaves the language alone keeps the result, as today. A send failure stays, and "Send again" then reads under the new language.

An add always adds the printing its button was drawn for, whatever the sitting's language has become since, on this page or another. Where the two differ, the after-add line names the language (decision 6) and offers Undo. **Not chosen:** an add that carries the language its page showed and is refused on a mismatch. It would guard only a change made in another tab or device while a result shows, the printing tapped is the one on screen with its code, and it would need the same check on the selection frame.

### Accepted limits

- The twin takes the evidence's success band. Neither a line with no language read nor the art says anything about language, so an English card in a Japanese pile is offered as Japanese with no warning; the top bar and the code tag are what show it.
- A printing that exists only in the sitting's language is found by its collector line only when the language code is read too, as today.
- After the language is changed in another tab or device, "Show 20 more" or "All printings" draws the row in the new language while this page's top bar still shows the old code, until the page is loaded again.
- A selection says that it shows, not which language it was drawn in. A result drawn in Japanese stays, with no "Scan the card again.", when another tab or device sets English and this page then sets English; its code tag and the after-add line still name Japanese.
- A token or art card read in another language than the sitting's is said to have no printing in the sitting's, even where the catalog holds one, because only searchable printings are chosen from a language. Its add is refused today ([#623](https://github.com/plainprogrammer/wyrmshoard/issues/623)).

## User Stories

In the criteria, "Japanese set" means an open sitting on Japanese, in a catalog holding English and Japanese.

### Story 1: Choose the language

**As a** collector with a pile in one language
**I want** to set that language for the sitting
**So that** I don't pick the language again for every card

**Acceptance criteria:**

- [ ] **AC-1.1** Given a catalog holding English, German and Japanese When the destination sheet is opened Then it has a "Language" select after Location with "Not set" chosen, then "English", "German", "Japanese".
- [ ] **AC-1.2** Given no open sitting and an account with a place When "Japanese" is set Then a sitting opens holding it, the sheet's region says "Cards you scan now: condition not specified, Japanese, no location.", and the top bar's value ends "· JA" with no reload.
- [ ] **AC-1.3** Given a sitting on Japanese When the scanner is left and opened again Then the field and the top bar still show it, and the list sheet's title and empty-list line name it.
- [ ] **AC-1.4** Given a sitting with a language and no kept card, condition or place When "Not set" is set Then the sitting is gone and the top bar is as before any sitting.
- [ ] **AC-1.5** Given a sitting holding only a language and no cards When the scanner renders Then the sitting is kept.
- [ ] **AC-1.6** Given a "Set" with a language the catalog doesn't hold and the sitting doesn't hold Then 422, nothing is written, and the sheet's region says "That language isn't in this catalog. Choose again."; a failing condition's or location's message comes first.
- [ ] **AC-1.7** Given two members of a household in the household collection When one sets a language Then the other's sitting is unchanged.
- [ ] **AC-1.8** Given a viewport 360px wide and a long place name with a condition and Japanese set Then the top bar's "JA" is fully visible and nothing scrolls sideways.
- [ ] **AC-1.9** Given Japanese set Then the destination button's accessible name says "Japanese" and not "JA".

### Story 2: Offer printings in the language

**As a** collector with Japanese set
**I want** the Japanese printing offered first
**So that** one tap adds the card in my hand

**Acceptance criteria:**

- [ ] **AC-2.1** Given Japanese set and a reading sure of the card whose read printing is English and has a twin When the answer shows Then the first item is the twin, the row holds only the card's Japanese printings, the position counts them, and the band is the evidence's own.
- [ ] **AC-2.2** Given Japanese set and a read printing with no twin, of a card with other Japanese printings Then the first item is the first of those (decision 3) with "Printing not confirmed. Swipe to check.".
- [ ] **AC-2.3** Given Japanese set and a card with no printing Then the row is the one shown with no language set, its first band "No Japanese printing of this card.", and this is so also when the line was read as English.
- [ ] **AC-2.4** Given Japanese set and a collector line read with "EN" Then the first item is the Japanese printing decision 3 picks, with "Read as English, not Japanese. Check before you add.".
- [ ] **AC-2.5** Given Japanese set and a reading not sure of the card Then each possible card shows its printing by decision 3 with its code tag, and its panel and its hidden band sentence say rows 1 and 2 of decision 7 where they hold.
- [ ] **AC-2.6** Given Japanese set and a row shown with "Read as English, not Japanese" or "No Japanese printing of this card." When "Show 20 more" or a possible card's "All printings" is tapped Then the printings are by decision 3 and the first band by decision 7, and the same warning is there.
- [ ] **AC-2.7** Given English set and a collector line read with "JP" Then the first item is the English printing decision 3 picks, with "Read as Japanese, not English. Check before you add.".
- [ ] **AC-2.8** Given a language set Then each panel carries the printing's code, the band's hidden sentence ends with the language's name, and a printed name in another language is marked with it.
- [ ] **AC-2.9** Given Japanese set When a reading is answered for a card with 2 Japanese printings and for one with 25 Then both take the same number of statements.

### Story 3: Add in the language

**As a** collector
**I want** the tap to add what the page shows
**So that** the collection holds the printings in my hand

**Acceptance criteria:**

- [ ] **AC-3.1** Given Japanese set and an offered Japanese printing When an add button is tapped Then one copy of that printing, in that finish, is in the collection with the sitting's condition and place, and the after-add line has no language words.
- [ ] **AC-3.2** Given Japanese set and a card with no printing When "Add" is tapped Then the English copy is added and the after-add line ends ", English".
- [ ] **AC-3.3** Given a selection shown under Japanese When the language is set to "English" from the sheet Then the selection and its frozen frame are gone, the main button reads "Capture", the sheet's sentence ends "Scan the card again.", and nothing was added.
- [ ] **AC-3.4** Given a selection shown When "Set" changes only the condition or place Then it stays.
- [ ] **AC-3.5** Given a selection drawn under Japanese and the sitting since set to English elsewhere When an add button is tapped Then the printing on the button is added and the after-add line ends ", Japanese".

### Story 4: When the catalog can't serve a language

**As a** collector on an instance with its own language setting
**I want** the scanner to be plain about what it holds
**So that** I don't add the wrong printing without knowing

**Acceptance criteria:**

- [ ] **AC-4.1** Given a catalog holding one language and a sitting with none Then the destination sheet has no Language field; and given no applied refresh Then there is none either.
- [ ] **AC-4.2** Given a sitting on Japanese When a refresh without Japanese has applied Then the field shows "Japanese (not in the catalog)" chosen, the top bar shows "JA", and a reading offers English with "No Japanese printing of this card.".
- [ ] **AC-4.3** Given AC-4.2 When "Set" changes only the condition, sending the held language back Then it is accepted and the language is kept.
- [ ] **AC-4.4** Given AC-4.2 When a refresh with Japanese applies Then a reading offers the Japanese printing again, with nothing set anew.
- [ ] **AC-4.5** Given AC-4.2 When "Not set" is set Then the field is gone (one held language) and the offer is today's.

### Story 5: Nothing changes with no language set

**As a** collector who doesn't use it
**I want** the scanner as it was
**So that** a new field costs me nothing

**Acceptance criteria:**

- [ ] **AC-5.1** Given no language set, in a catalog holding English and Japanese, a card with printings in both and a collector line read with no language Then the row holds the English printings only, in today's order, with today's band; the panels, after-add line, list sheet, top bar and "Set" answer carry no language words; and the one difference on the page is the sheet's Language field.
- [ ] **AC-5.2** Given no language set and a collector line read with "JP" Then the Japanese printing is offered first and English printings follow, with today's band.
- [ ] **AC-5.3** Given the catalog of today's scanner examples Then they pass unchanged.

## Functional Requirements

### FR-1: The choice

**Must:**
- Store the language on the sitting (one per member and collection), read on the server for each reading and selection.
- Keep a sitting that holds only a language; delete it on a "Set" that leaves no kept card, condition, place or language.
- Take each of "Set"'s three keys on its own: absent keeps, empty clears; a request with none answers 400.

**Must not:**
- Put the language on a lot, in the export, or on an account or user.
- Clear a language by anything but a "Set".

### FR-2: The language step

**Must:**
- Run after reading and ranking, in the selection alone.
- Offer only searchable printings, and apply to both kinds of row, "All printings" and "Show 20 more".

**Must not:**
- Change a candidate's evidence, rank or order, or what measurement mode records of a reading.
- Name a collectible in the sitting's files (`spec/scanner_sitting_core_spec.rb`): the language names and their order come from the collectible's vocabulary.

### FR-3: Saying it

**Must:**
- Say every new state in words, with an icon where it is a band (never colour alone), in the live regions the scanner already has.
- Keep the destination sheet, pane and top bar within a 360px width with no sideways scroll, in both themes (evidence: screenshots in `verification.md`).

**Must not:**
- Add a live region or a script-held state.

## Design and Contracts

### Data Model

- `scanner_sittings.language`: a nullable string holding a language code; no default, no backfill. The migration only adds, and is reversible.
- Working state, as the condition and place are: left out of the export (its Coverage already leaves `scanner_sittings` out), destroyed with the sitting, held by the backup as part of the primary database.

### Interface Contracts

- **`PATCH /scanner/sitting`** also takes `sitting[language]`: a held language, the sitting's own, or empty. Anything else: 422 (AC-1.6). It also takes `shown`, which the selection on screen sends with the form (decision 8).
- **`POST /scanner/sitting/entries`** is unchanged.
- **`GET /scanner/printings`** also takes `read`, the line's language as the reading saw it; a code the collectible doesn't know is ignored. The page sends it only while the sitting has a language, so with none the frame's addresses are today's. The sitting's language is read from the sitting, never from the request. The frame applies decision 3 to `match` as to a read printing, and decision 7 with `band` as the evidence's state and `read` as the line's language. An item whose printing is the card's first in the language rather than the twin, in either kind of row, hands on the band state of a guess, which `band` already carries. With no printing the read printing is offered unchanged and keeps its state, so its evidence shows again if the language returns.
- **Held languages** of a collectible type: the `languages` of its last applied refresh run.
- **Collecting vocabulary** gains a language's name for people, its language tag for markup (or none: Phyrexian has none) and the order languages are listed in; `Catalog.collecting`'s comment states it. Magic's names every code its catalog source accepts. A code with no name shows as its code in capitals.
- No new route, gem, export field or instance setting.

## Non-Functional Requirements

### Performance

- A reading with a language set reads the candidate cards' printings in it by card (the index of spec 137), in statements that don't grow with the number of printings (AC-2.9). A page render adds one statement for the held languages. No background work; one short string per sitting.

### Security

- The language is judged against a closed list on write. The sitting stays the member's own in the working collection.

### Hosted-door rules

- No new source; no admin page; the choice is stored per user and collection; the cost per account is one short string and no background work.

## Error Scenarios

| Scenario | Expected Behavior |
|----------|-------------------|
| "Set" with an unknown or unheld language | 422, the sentence of AC-1.6, the form and top bar redrawn as the sitting holds them |
| The catalog drops the language mid-sitting | Decision 5 |
| The catalog drops the language between a reading and its add | The printing is retired, so the add is refused as today ("That card couldn't be added. Scan it again.") |
| A form drawn for the other collection | Refused as today, before the language is looked at |

## Open Questions

None.

## Out of Scope (Future Considerations)

- Reading non-English names ([#55](https://github.com/plainprogrammer/wyrmshoard/issues/55)).
- What a continuous add does at decision 7's warnings ([#54](https://github.com/plainprogrammer/wyrmshoard/issues/54)).
- A remembered language across sittings; a language on the list sheet's entry lines.

## Supersedes

Each in part, and only while a sitting has a language, except where said:

- Spec 009's deferral of sitting-wide defaults, for the language (specs 040 and 042 took the place and condition).
- Spec 040 AC-1.8 and spec 042 decision 4 and AC-3.3: a language keeps a sitting.
- Spec 042 decision 3: the words of the list sheet's title, its empty line and "Set"'s answer.
- Spec 082 decisions 7, 9 and 12: the destination's forms, the sheet's fields and the after-add line.
- Spec 088 decisions 2, 3, 10 and 15: the band states, the row's printings (which were English), the panel's details line and the frame's parameters.
- Spec 088 AC-5.2: the details line of a possible card wraps, so the not-sure pane's images are shorter and its body can scroll. At 360 × 640 with both notes the add buttons need a scroll (`verification.md`).

## Changelog

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-12-26 | Initial draft |
| 1.0.1 | 2026-12-26 | Decision 8 and `PATCH /scanner/sitting`: the drop and "Scan the card again." apply while a selection shows, which the selection reports as `shown`; decision 8 and AC-1.2 disagreed for a change with no result on screen |
| 1.0.2 | 2026-12-26 | `GET /scanner/printings`: the guess state goes to the first-in-language printing, not to the read printing offered with no printing (wording) |
| 1.0.3 | 2026-12-26 | Terms: a read printing already in the sitting's language is kept, searchable or not, so an English token or art card read by its collector line is not said to have no English printing |
| 1.0.4 | 2026-12-26 | Supersedes: names spec 088 AC-5.2, the layout departure accepted at Gate B |
| 1.0.5 | 2026-12-26 | Accepted limits: two the implementation review found (a result drawn before a change made elsewhere; a token or art card with a printing in the language that is not searchable) |
