# Roadmap

**Last ruled on:** 2026-12-26. Goal, 1.0 test and rules: [north-star.md](north-star.md).

The roadmap has one main line, built in order, with a research lane and a housekeeping lane beside it. Each numbered item is a **candidate spec** sized to the north star's one-outcome rule. Candidates are refined, split or dropped when their turn comes; they are not specified ahead.

**Tracking.** Every candidate has a GitHub issue on the [1.0 milestone](https://github.com/plainprogrammer/Collector/milestone/1), labelled by theme (`theme: data-safety`, `theme: typed-entry`, `theme: locations`, `theme: scanner`, `theme: prices`, `theme: households`, `theme: hosted`) or `housekeeping`, with `spike` on the spikes and `design-system` on candidates that change the design system. Work recorded for after 1.0 has issues on the [2.0 milestone](https://github.com/plainprogrammer/Collector/milestone/2). This file holds the order and the reasons; the issues hold the state. A candidate that is added, split or dropped changes both in the same PR. A spec's PR closes its issue. Build specs that follow a spike get their issue after the maintainer's ruling. Specs 001–015 are done and aren't listed here.

## Main line

### Theme A: Data safety

Foundation principle 2. Spec 004 named export and import as the next priority; specs 007–015 went elsewhere.

1. Record whether Scryfall's terms permit a public, possibly paid, instance (research note; hosted-door rule 1). **Done 2026-10-11:** [research 016](../app/docs/specs/016-scryfall-hosting-terms/research.md), ruled on in decision log 27–29.
2. [#37](https://github.com/plainprogrammer/Collector/issues/37) Define the export format: versioned, keyed by external ids (enabling slice). **Done 2026-10-11:** [the format](../app/docs/export-format/README.md), [ADR 0020](../app/docs/adr/0020-export-format.md) and [spec 017](../app/docs/specs/017-export-format/spec.md), ruled on in decision log 32.
3. [#38](https://github.com/plainprogrammer/Collector/issues/38) Export a collection as a file. **Done 2026-10-14:** [spec 022](../app/docs/specs/022-export-collection/spec.md), [PR #97](https://github.com/plainprogrammer/Collector/pull/97).
4. [#39](https://github.com/plainprogrammer/Collector/issues/39) Preview an import: per-row errors, nothing written. **Done 2026-10-15:** [spec 025](../app/docs/specs/025-import-preview/spec.md), [ADR 0021](../app/docs/adr/0021-export-format-rules-in-the-app.md), [PR #113](https://github.com/plainprogrammer/Collector/pull/113).
5. [#40](https://github.com/plainprogrammer/Collector/issues/40) Apply an import: all or nothing, idempotent, with a round-trip test. **Done 2026-10-20:** [spec 028](../app/docs/specs/028-apply-import/spec.md), [ADR 0022](../app/docs/adr/0022-stored-import-upload-retention.md).
6. [#41](https://github.com/plainprogrammer/Collector/issues/41) Back up and restore an instance, documented and tested. **Done:** [spec 030](../app/docs/specs/030-backup-restore/spec.md), [ADR 0024](../app/docs/adr/0024-backup-with-vacuum-into.md).
7. [#42](https://github.com/plainprogrammer/wyrmshoard/issues/42) Prove an upgrade from the previous release in CI (supports the 1.0 test's third check). **Done 2026-10-25:** [spec 031](../app/docs/specs/031-upgrade-from-previous-release/spec.md), [PR #133](https://github.com/plainprogrammer/wyrmshoard/pull/133); this completes theme A.

### Theme B: Typed entry

8. [#43](https://github.com/plainprogrammer/Collector/issues/43) Enter cards from a set by collector number and quantity, keyboard only. Nothing in it is specific to one collectible type. **Done 2026-10-15:** [spec 026](../app/docs/specs/026-typed-entry/spec.md), [PR #114](https://github.com/plainprogrammer/Collector/pull/114).

### Theme C: Locations

The design system's "where is it" ([docs/design-system/README.md](../app/docs/design-system/README.md)). The comics research findings feed this design if the research has run by then; it is deferred (ruling 26), and locations don't wait for it.

9. [#44](https://github.com/plainprogrammer/wyrmshoard/issues/44) Manage locations (create, rename, remove). **Done 2026-10-23:** [spec 029](../app/docs/specs/029-manage-locations/spec.md), [ADR 0023](../app/docs/adr/0023-locations-make-export-format-version-2.md), [PR #123](https://github.com/plainprogrammer/wyrmshoard/pull/123): locations make the export format version 2.
10. [#45](https://github.com/plainprogrammer/wyrmshoard/issues/45) Put a lot in a location. **Done 2026-10-25:** [spec 032](../app/docs/specs/032-lot-in-a-location/spec.md), [ADR 0025](../app/docs/adr/0025-a-lots-location-is-part-of-its-identity.md), [PR #137](https://github.com/plainprogrammer/wyrmshoard/pull/137): a lot's location is part of its identity, so a printing in two places is two lots ([ADR 0019](../app/docs/adr/0019-lot-as-the-unit-of-ownership.md) named the question). It raises the export format to version 3 (locations alone made version 2, [ADR 0023](../app/docs/adr/0023-locations-make-export-format-version-2.md), superseding [ADR 0020](../app/docs/adr/0020-export-format.md)'s consequence).
11. [#46](https://github.com/plainprogrammer/wyrmshoard/issues/46) Show the location on tiles and rows. **Done 2026-10-27:** [spec 033](../app/docs/specs/033-location-on-tiles-and-rows/spec.md), [PR #140](https://github.com/plainprogrammer/wyrmshoard/pull/140): a tile names the place with most copies and counts the others, a row has a Location column.
12. [#47](https://github.com/plainprogrammer/wyrmshoard/issues/47) Filter the collection by location. **Done 2026-11-06:** [spec 037](../app/docs/specs/037-filter-collection-by-location/spec.md), [PR #174](https://github.com/plainprogrammer/wyrmshoard/pull/174): a Location select in the filter bar (all, one location or "No location"), honoured by the grid, the table and bulk mode's selection.
13. [#48](https://github.com/plainprogrammer/wyrmshoard/issues/48) Move many lots at once (the "Move to…" deferred in spec 006). **Done 2026-11-06:** [spec 041](../app/docs/specs/041-move-many-lots/spec.md), [PR #197](https://github.com/plainprogrammer/wyrmshoard/pull/197): "Move to…" in bulk mode, for the selected lots or every matching lot, to a location or none.
14. Decks, one candidate per outcome, scoped on 2026-11-09 in the [decks and locations issue design](../app/docs/superpowers/specs/2026-11-09-decks-and-locations-issues-design.md) from the maintainer's v1 design and an interview with mock-ups. The design-system candidates go first, so later candidates build on written patterns; 14c and 14d are independent and may run beside them. The later work (deck checks first) is on the [2.0 milestone](https://github.com/plainprogrammer/Collector/milestone/2): [#258](https://github.com/plainprogrammer/Collector/issues/258), [#259](https://github.com/plainprogrammer/Collector/issues/259), [#260](https://github.com/plainprogrammer/Collector/issues/260), [#261](https://github.com/plainprogrammer/Collector/issues/261).
    - 14a. [#248](https://github.com/plainprogrammer/wyrmshoard/issues/248) Design system: deck rules, navigation and pickers. **Done 2026-11-10:** [spec 057](../app/docs/specs/057-deck-design-rules/spec.md), [PR #282](https://github.com/plainprogrammer/wyrmshoard/pull/282).
    - 14b. [#249](https://github.com/plainprogrammer/wyrmshoard/issues/249) Design system: deck components and previews (after 14a). **Done 2026-11-10:** [spec 060](../app/docs/specs/060-deck-components/spec.md), [PR #295](https://github.com/plainprogrammer/wyrmshoard/pull/295).
    - 14c. [#187](https://github.com/plainprogrammer/wyrmshoard/issues/187) Open a location's lots in bulk mode from its refusal page (the shortcut spec 041 decision 5 left out). **Done 2026-11-10:** [spec 059](../app/docs/specs/059-bulk-mode-from-location-refusal/spec.md), [PR #280](https://github.com/plainprogrammer/wyrmshoard/pull/280): a "Move them in bulk mode" button on the refusal page opens the bulk table filtered to the location with every lot selected.
    - 14d. [#250](https://github.com/plainprogrammer/wyrmshoard/issues/250) Store each card's mana value from the catalog. **Done 2026-11-10:** [spec 058](../app/docs/specs/058-mtg-mana-value/spec.md), [PR #279](https://github.com/plainprogrammer/wyrmshoard/pull/279).
    - 14e. [#49](https://github.com/plainprogrammer/wyrmshoard/issues/49) Create, rename and remove a deck (after 14a and 14b). It raises the export format to version 4. **Done 2026-11-10:** [spec 062](../app/docs/specs/062-create-rename-remove-a-deck/spec.md), [PR #300](https://github.com/plainprogrammer/wyrmshoard/pull/300).
    - 14f. [#251](https://github.com/plainprogrammer/wyrmshoard/issues/251) Change a deck's format (after 14e). **Done 2026-11-11:** [spec 064](../app/docs/specs/064-change-deck-format/spec.md), [PR #303](https://github.com/plainprogrammer/wyrmshoard/pull/303).
    - 14g. [#252](https://github.com/plainprogrammer/wyrmshoard/issues/252) Deck zones in every location picker and in the collection filter (after 14e). **Done 2026-11-11:** [spec 065](../app/docs/specs/065-deck-zones-in-pickers/spec.md), [PR #304](https://github.com/plainprogrammer/wyrmshoard/pull/304).
    - 14h. [#253](https://github.com/plainprogrammer/wyrmshoard/issues/253) Deck page: owned cards by zone (after 14b, 14e and 14g). **Done 2026-11-11:** [spec 066](../app/docs/specs/066-deck-page-owned-cards-by-zone/spec.md), [PR #311](https://github.com/plainprogrammer/wyrmshoard/pull/311).
    - 14i. [#254](https://github.com/plainprogrammer/wyrmshoard/issues/254) Proxies: add, change and remove a proxy in a deck zone (after 14h). **Done 2026-11-11:** [spec 068](../app/docs/specs/068-deck-proxies/spec.md), [PR #313](https://github.com/plainprogrammer/wyrmshoard/pull/313).
    - 14j. [#255](https://github.com/plainprogrammer/Collector/issues/255) Add to deck from the card page (after 14i). **Done 2026-11-11 ([#325](https://github.com/plainprogrammer/Collector/pull/325), merged):** [spec 071](../app/docs/specs/071-add-to-deck-from-card-page/spec.md): an "Add to deck" action in the card page's head opens a page that moves the card's free copies (any printing, in the order the spec states, all or nothing through `Lot::MoveIntoZone`) or records a proxy of the shown printing, one option per finish, into a zone of a deck of that card's type; "Free to use" and "In decks" on the card page stay with #50.
    - 14k. [#256](https://github.com/plainprogrammer/wyrmshoard/issues/256) Deck shape panel: mana curve, card types and coloured mana symbols (after 14d, 14h and 14i). **Done 2026-11-11:** [spec 069](../app/docs/specs/069-deck-shape-panel/spec.md), [PR #322](https://github.com/plainprogrammer/wyrmshoard/pull/322).
    - 14l. [#257](https://github.com/plainprogrammer/wyrmshoard/issues/257) Replace a proxy with a copy (after 14i). **Done 2026-11-11:** [spec 070](../app/docs/specs/070-replace-proxy-with-copy/spec.md), [PR #323](https://github.com/plainprogrammer/wyrmshoard/pull/323): a proxy row's menu gains "Use my copy" (free copies moved into the zone, the proxy lowered by the copies used) and "Add a new copy" (the Add a copy form for the proxy's printing); the shared `Lot.free` and `Lot::MoveIntoZone` are what 14j builds on.
    - 14m. [#302](https://github.com/plainprogrammer/wyrmshoard/issues/302) Open a deck's lots in bulk mode from its removal refusal page (the shortcut spec 062 decision 7 and spec 065 left out; after 14g). **Done 2026-11-11:** [spec 067](../app/docs/specs/067-deck-refusal-bulk-mode/spec.md), [PR #309](https://github.com/plainprogrammer/wyrmshoard/pull/309).
    - 14n. [#258](https://github.com/plainprogrammer/wyrmshoard/issues/258) Deck checks, the first of the 2.0 milestone's deck work (after 14h, 14i and 14k). **Done 2026-11-12:** [spec 079](../app/docs/specs/079-deck-checks/spec.md), [PR #341](https://github.com/plainprogrammer/wyrmshoard/pull/341): a "Check deck" link on the deck page shows, on demand and stored nowhere, the deck's size and copy limits judged by its format's rules (Magic's in code in its extension) and every card with owned copies and proxies in one zone, for any deck.
15. [#50](https://github.com/plainprogrammer/Collector/issues/50) "Free to use" and "In decks" on the card page (after 14e and 14i). **Done 2026-11-12 ([#333](https://github.com/plainprogrammer/Collector/pull/333), merged):** [spec 073](../app/docs/specs/073-card-page-deck-stats/spec.md): the card page's stats (Owned, In decks, Free to use) and an "In decks" table of the decks and zones that hold the card's copies and proxies.
16. [#51](https://github.com/plainprogrammer/wyrmshoard/issues/51) Choose a location during typed entry. **Done 2026-10-26:** [spec 034](../app/docs/specs/034-location-in-typed-entry/spec.md), [PR #139](https://github.com/plainprogrammer/wyrmshoard/pull/139).

The deck builder follows on the [2.0 milestone](https://github.com/plainprogrammer/Collector/milestone/2) (maintainer, 2026-11-12; [design](../app/docs/superpowers/specs/2026-11-12-deck-builder-design.md)), design system before features. It rewrites #260 as build mode. Build mode and its views need no data change; planned cards raise the export format again, after the version 5 that [#490](https://github.com/plainprogrammer/wyrmshoard/issues/490) takes.

- [#347](https://github.com/plainprogrammer/wyrmshoard/issues/347) Design system: the deck builder. **Done 2026-12-27:** [spec 164](../app/docs/specs/164-deck-builder-design-system/spec.md), [PR #626](https://github.com/plainprogrammer/wyrmshoard/pull/626).
- [#260](https://github.com/plainprogrammer/wyrmshoard/issues/260) Build mode: whittle a deck on its page (after #347). **Done 2026-12-27:** [spec 173](../app/docs/specs/173-deck-build-mode/spec.md), [PR #641](https://github.com/plainprogrammer/wyrmshoard/pull/641).
- [#350](https://github.com/plainprogrammer/Collector/issues/350) Find a card in build mode (after #260).
- [#351](https://github.com/plainprogrammer/Collector/issues/351) Build mode: the cards view (after #260).
- [#352](https://github.com/plainprogrammer/Collector/issues/352) Build mode: one card at a time (after #351).
- [#348](https://github.com/plainprogrammer/Collector/issues/348) Planned cards: a deck slot that is planned, not proxied (after #347).
- [#349](https://github.com/plainprogrammer/Collector/issues/349) A planned slot fills itself when a copy arrives (after #348).
- [#353](https://github.com/plainprogrammer/Collector/issues/353) Add cards from inside build mode (after #348 and #260).
- [#354](https://github.com/plainprogrammer/Collector/issues/354) The pull list (after #348).
- [#355](https://github.com/plainprogrammer/Collector/issues/355) Start a deck from a pasted list (after #348).
- [#356](https://github.com/plainprogrammer/Collector/issues/356) Start a Commander deck from its commander (after #353).

Not yet placed: [#358](https://github.com/plainprogrammer/Collector/issues/358) suggested cards in build mode, recorded on 2026-11-12 from the deck builder design. The maintainer places it.

### Theme D: Scanner bulk entry

The scanner as built (specs 005 and 007–011) stays as it is until this theme. The spikes may run earlier as measurement only.

The phone-first layout comes first (maintainer, 2026-11-12; [design](../app/docs/superpowers/specs/2026-11-12-scanner-phone-first-design.md)), design system before features, each depending on the one before:

- [#343](https://github.com/plainprogrammer/wyrmshoard/issues/343) Design system: the phone-first scanner. **Done 2026-11-13:** [spec 080](../app/docs/specs/080-phone-first-scanner-components/spec.md), [PR #360](https://github.com/plainprogrammer/wyrmshoard/pull/360).
- [#344](https://github.com/plainprogrammer/wyrmshoard/issues/344) Scanner: capture always in view. It changes the guide's geometry; the maintainer withdrew its paired re-measure (spec 082, 1.1.0). **Done 2026-11-13:** [spec 082](../app/docs/specs/082-scanner-capture-always-in-view/spec.md), [PR #409](https://github.com/plainprogrammer/wyrmshoard/pull/409).
- [#345](https://github.com/plainprogrammer/wyrmshoard/issues/345) Scanner: the selection pane. **Done 2026-11-14:** [spec 088](../app/docs/specs/088-scanner-selection-pane/spec.md), [PR #428](https://github.com/plainprogrammer/wyrmshoard/pull/428).

The spikes' build specs and 21c then build on that layout.

17. [#52](https://github.com/plainprogrammer/Collector/issues/52) Spike: the art margin on unseen cards (the 300-bit threshold, kept by ruling in spec 011).
18. [#53](https://github.com/plainprogrammer/Collector/issues/53) Spike: detection on live frames. A build spec follows if the maintainer rules for it.
19. [#54](https://github.com/plainprogrammer/Collector/issues/54) Spike: continuous capture (trigger, duplicates, rate). The build spec follows.
20. [#55](https://github.com/plainprogrammer/Collector/issues/55) Spike: recognising Japanese cards. The build spec follows.
21. Sitting-wide choices, one spec each. This reverses spec 009's deferral of sitting-wide defaults.
    - 21a. [#56](https://github.com/plainprogrammer/wyrmshoard/issues/56) Scan a sitting into a location. **Done 2026-11-06:** [spec 040](../app/docs/specs/040-sitting-into-location/spec.md), [PR #172](https://github.com/plainprogrammer/wyrmshoard/pull/172). It ran before the spikes (17–20) by the maintainer's ruling of 2026-11-03 (spec 040 decision 1): the control and the add path are server-rendered and independent of capture; only 21c keeps the order (spec 042 amends this: 21b ran first as well; spec 163 too: so did 21c).
    - 21b. [#57](https://github.com/plainprogrammer/wyrmshoard/issues/57) Set a condition for a sitting. **Done 2026-11-06:** [spec 042](../app/docs/specs/042-sitting-condition/spec.md), [PR #193](https://github.com/plainprogrammer/wyrmshoard/pull/193). It ran before the spikes (17–20) by the maintainer's ruling of 2026-11-06 (spec 042 decision 1), for spec 040's reason: the control and the add path are server-rendered and independent of capture.
    - 21c. [#58](https://github.com/plainprogrammer/wyrmshoard/issues/58) Set a language for a sitting. **Done 2026-12-26:** [spec 163](../app/docs/specs/163-sitting-language/spec.md), [PR #624](https://github.com/plainprogrammer/wyrmshoard/pull/624). It ran before the spikes (17–20) by the maintainer's ruling of 2026-12-26 (spec 163 decision 1): the language is applied after recognition and ranking.

Not yet placed: [#262](https://github.com/plainprogrammer/Collector/issues/262) separate "add" and "look up" scanning modes, recorded on 2026-11-09 from the v1 decks design. The maintainer places it.

### Theme E: Comics

Last on the line, so that it can leave 1.0 without reordering anything. Its candidates are written after the maintainer rules on the research. The ruling has three outcomes: in 1.0 at a stated scope, after 1.0, or more research.

## Research lane

Runs beside the main line, when the maintainer starts it.

- **Comics source research** ([issue #23](https://github.com/plainprogrammer/Collector/issues/23)), **deferred on 2026-10-11** (ruling 26); no start is set. It will report the candidate sources, their terms against hosted-door rule 1, and what the data supports for reading state and barcodes.
- Theme D's spikes (items 17–20).

## Prices lane

Runs beside the main line, when the maintainer starts it (rulings 35–41; [design](../app/docs/superpowers/specs/2026-11-13-price-data-design.md)). Market prices were parked until after 1.0 by ruling 14; the maintainer moved them into 1.0 on 2026-11-13, because price history can only be recorded from the day an instance starts recording it. In 1.0 the data has one use, a basic display. Each candidate depends on the ones before it:

- [#361](https://github.com/plainprogrammer/Collector/issues/361) Spike: prices on non-English printings. Done: [research 083](../app/docs/specs/083-non-english-printing-prices/research.md), ruling 41.
- [#362](https://github.com/plainprogrammer/Collector/issues/362) Ask Scryfall in writing about recording prices and showing their history. Not code; it doesn't block the rest.
- [#363](https://github.com/plainprogrammer/wyrmshoard/issues/363) A prices database that the backup holds. **Done 2026-11-13:** [spec 081](../app/docs/specs/081-prices-database-in-backup/spec.md), [PR #405](https://github.com/plainprogrammer/wyrmshoard/pull/405).
- [#375](https://github.com/plainprogrammer/Collector/issues/375) A start refuses a volume that holds a prices database and no primary (after #363; spec 081 decision 8). Done: [spec 086](../app/docs/specs/086-start-refuses-orphan-prices/spec.md).
- [#364](https://github.com/plainprogrammer/Collector/issues/364) A price source contract, and Scryfall's prices through it (after #361 and #363). Done: [spec 085](../app/docs/specs/085-price-source-contract/spec.md).
- [#365](https://github.com/plainprogrammer/Collector/issues/365) Prices refresh once a day, and each change is recorded once. Done: [spec 089](../app/docs/specs/089-daily-price-refresh/spec.md).
- [#366](https://github.com/plainprogrammer/wyrmshoard/issues/366) Each price refresh records what it did and how large the database is. **Done 2026-12-24:** [spec 111](../app/docs/specs/111-price-refresh-run-record/spec.md), [PR #545](https://github.com/plainprogrammer/wyrmshoard/pull/545).
- [#367](https://github.com/plainprogrammer/wyrmshoard/issues/367) An admin reads the price refresh log. **Done 2026-12-25:** [spec 132](../app/docs/specs/132-admin-price-refresh-log/spec.md), [PR #578](https://github.com/plainprogrammer/wyrmshoard/pull/578).
- [#368](https://github.com/plainprogrammer/Collector/issues/368) An operator chooses how much price history the instance keeps (after #365). Done: [spec 119](../app/docs/specs/119-price-history-level/spec.md).
- [#369](https://github.com/plainprogrammer/wyrmshoard/issues/369) A card's market price on its page and in the collection (after #365). **Done 2026-12-23:** [spec 101](../app/docs/specs/101-market-price-display/spec.md), [PR #538](https://github.com/plainprogrammer/wyrmshoard/pull/538).
- [#370](https://github.com/plainprogrammer/Collector/issues/370) Operator documentation: what each price history level costs (after #366 and #368).

After 1.0: [#371](https://github.com/plainprogrammer/Collector/issues/371) prices follow a printing that Scryfall merges into another (it needs `/migrations`, parked below).

## Households lane

Runs beside the main line (rulings 43 and 44; [design](../app/docs/superpowers/specs/2026-11-13-households-and-hosted-service-design.md)). Personal and household collections side by side were parked until after 1.0 by ruling 6; the maintainer moved them into 1.0 on 2026-11-13, alongside the deck and location work, because the change to who owns a row gets dearer with each table added. An account stays the unit of ownership and privacy, and a household is a group of accounts: each member's own and one the household shares. Design system before features:

- [#379](https://github.com/plainprogrammer/wyrmshoard/issues/379) Design system: households. **Done 2026-12-24:** [spec 113](../app/docs/specs/113-households-design-system/spec.md), [PR #546](https://github.com/plainprogrammer/wyrmshoard/pull/546).
- [#380](https://github.com/plainprogrammer/wyrmshoard/issues/380) Every user has a household. Its spec writes the ADR that supersedes the one-user half of [ADR 0017](../app/docs/adr/0017-row-level-tenancy-one-user-per-account.md). **Done 2026-11-13:** [spec 090](../app/docs/specs/090-every-user-has-a-household/spec.md), [PR #426](https://github.com/plainprogrammer/wyrmshoard/pull/426).
- [#381](https://github.com/plainprogrammer/wyrmshoard/issues/381) Join a household with an invitation code (after #379 and #380). **Done 2026-12-24:** [spec 120](../app/docs/specs/120-join-household-with-code/spec.md), [PR #558](https://github.com/plainprogrammer/wyrmshoard/pull/558).
- [#382](https://github.com/plainprogrammer/wyrmshoard/issues/382) Leave a household, or be removed from it (after #381). **Done 2026-12-24:** [spec 122](../app/docs/specs/122-leave-or-be-removed/spec.md), [PR #565](https://github.com/plainprogrammer/wyrmshoard/pull/565).
- [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383) Hand the manager role to another member (after #381). **Done 2026-12-25:** [spec 130](../app/docs/specs/130-manager-role-toggle/spec.md), [PR #581](https://github.com/plainprogrammer/wyrmshoard/pull/581). It was built as making a member a manager, or stopping being one, with several managers allowed.
- [#384](https://github.com/plainprogrammer/wyrmshoard/issues/384) Work in the household's shared collection (after #379 and #381). It amended export format version 5, with no new version (spec 123 decision 12). **Done 2026-12-25:** [spec 123](../app/docs/specs/123-household-shared-collection/spec.md), [PR #567](https://github.com/plainprogrammer/wyrmshoard/pull/567), and its wording in [spec 127](../app/docs/specs/127-household-collection-wording/spec.md), [PR #569](https://github.com/plainprogrammer/wyrmshoard/pull/569).
- [#385](https://github.com/plainprogrammer/wyrmshoard/issues/385) Move copies between my collection and the household's (after #384). **Done 2026-12-25:** [spec 139](../app/docs/specs/139-move-copies-between-collections/spec.md), [PR #587](https://github.com/plainprogrammer/wyrmshoard/pull/587).
- [#386](https://github.com/plainprogrammer/wyrmshoard/issues/386) Move many lots between collections from bulk mode (after #385). **Done 2026-12-26:** [spec 140](../app/docs/specs/140-bulk-move-between-collections/spec.md), [PR #599](https://github.com/plainprogrammer/wyrmshoard/pull/599).
- [#387](https://github.com/plainprogrammer/wyrmshoard/issues/387) Move a deck between my collection and the household's (after #385). **Done 2026-12-25:** [spec 141](../app/docs/specs/141-move-deck-between-collections/spec.md), [PR #588](https://github.com/plainprogrammer/wyrmshoard/pull/588).
- [#388](https://github.com/plainprogrammer/wyrmshoard/issues/388) Borrow copies from the household's collection (after #384 and #385). In 1.0 by ruling 47: a household doesn't work well without it. Lending outside the household stays on the 2.0 milestone ([#259](https://github.com/plainprogrammer/wyrmshoard/issues/259)). **Done 2026-12-25:** [spec 142](../app/docs/specs/142-borrow-household-copies/spec.md), [PR #591](https://github.com/plainprogrammer/wyrmshoard/pull/591).
- [#389](https://github.com/plainprogrammer/wyrmshoard/issues/389) Households on the admin users page (after #380). **Done 2026-12-25:** [spec 131](../app/docs/specs/131-households-on-admin-users/spec.md), [PR #576](https://github.com/plainprogrammer/wyrmshoard/pull/576).

## Hosted lane

Runs beside the main line, after #380 (rulings 42 and 45; the same [design](../app/docs/superpowers/specs/2026-11-13-households-and-hosted-service-design.md)). Hosted-service features were parked until after 1.0 by ruling 14; the maintainer moved them into 1.0 on 2026-11-13, to take a hosted service to market sooner. Wyrm's Hoard stays AGPL-3.0 as one codebase (ruling 42): each candidate is a feature of that code, switched on by configuration, and a self-hosted instance loses nothing. Ruling 46 narrows ruling 27: the plan and billing code is built behind hosted mode, and no paid plan is offered at a hosted instance until #390 closes.

- [#390](https://github.com/plainprogrammer/Collector/issues/390) Settle Wizards of the Coast's position on charging for a hosted instance. Not code.
- [#391](https://github.com/plainprogrammer/Collector/issues/391) Ask Scryfall in writing about the free plan's cap. Not code.
- [#392](https://github.com/plainprogrammer/wyrmshoard/issues/392) Hosted mode: one operator setting. **Done 2026-12-23:** [spec 102](../app/docs/specs/102-hosted-mode-setting/spec.md), [PR #533](https://github.com/plainprogrammer/wyrmshoard/pull/533).
- [#393](https://github.com/plainprogrammer/wyrmshoard/issues/393) A household has a plan (after #392 and #380). **Done 2026-12-26:** [spec 162](../app/docs/specs/162-household-plan/spec.md), [PR #622](https://github.com/plainprogrammer/wyrmshoard/pull/622).
- [#394](https://github.com/plainprogrammer/wyrmshoard/issues/394) A plan's limits are enforced (after #393). **Done 2026-12-27:** [spec 174](../app/docs/specs/174-enforce-plan-limits/spec.md), [PR #642](https://github.com/plainprogrammer/wyrmshoard/pull/642).
- [#395](https://github.com/plainprogrammer/wyrmshoard/issues/395) Reset a password by email. The first email the app sends. **Done 2026-12-25:** [spec 126](../app/docs/specs/126-reset-password-by-email/spec.md), [PR #566](https://github.com/plainprogrammer/wyrmshoard/pull/566).
- [#396](https://github.com/plainprogrammer/wyrmshoard/issues/396) Public sign-up that resists abuse (after #395). **Done 2026-12-27:** [spec 175](../app/docs/specs/175-public-sign-up/spec.md), [PR #643](https://github.com/plainprogrammer/wyrmshoard/pull/643).
- [#397](https://github.com/plainprogrammer/Collector/issues/397) Pay for a plan, manage it and cancel it (after #394 and #395). Not offered at a hosted instance before #390 closes (ruling 46).
- [#398](https://github.com/plainprogrammer/Collector/issues/398) What a household keeps after a downgrade (after #397).
- [#399](https://github.com/plainprogrammer/Collector/issues/399) Off-host backups for a hosted instance, with a restore drill (after #392).
- [#400](https://github.com/plainprogrammer/Collector/issues/400) Terms, privacy and refund pages, with the rule for children's sign-ins. Before the first sale.
- [#441](https://github.com/plainprogrammer/wyrmshoard/issues/441) Restore from a Litestream replica on first boot, with Litestream bundled in the image (related to #399). Open.
- [#442](https://github.com/plainprogrammer/wyrmshoard/issues/442) Boot in production without `config/master.key`. **Done 2026-12-24:** [spec 103](../app/docs/specs/103-boot-without-master-key/spec.md), [PR #535](https://github.com/plainprogrammer/wyrmshoard/pull/535).
- [#443](https://github.com/plainprogrammer/wyrmshoard/issues/443) `/up` reads the database. **Done 2026-12-16:** closed with no pull request, because [the health check](../app/app/controllers/health_controller.rb) already read and wrote every configured database.
- [#444](https://github.com/plainprogrammer/wyrmshoard/issues/444) Configure the mailer from the environment (`WYRMS_HOARD_SMTP_*` and `WYRMS_HOARD_MAILER_FROM_ADDRESS`). **Done 2026-12-24:** [spec 112](../app/docs/specs/112-mailer-from-smtp-env/spec.md), [PR #547](https://github.com/plainprogrammer/wyrmshoard/pull/547).
- [#478](https://github.com/plainprogrammer/wyrmshoard/issues/478) The image carries `LABEL service="wyrms-hoard"`, so that Kamal can deploy the published image. Open.

The source offer on every page is [#374](https://github.com/plainprogrammer/wyrmshoard/issues/374). **Done 2026-11-13:** [spec 084](../app/docs/specs/084-version-and-licence-in-app/spec.md), [PR #378](https://github.com/plainprogrammer/wyrmshoard/pull/378).

## Wish list lane

Runs beside the main line. Wishlists were parked until after 1.0 by ruling 14; the maintainer moved them into 1.0 on 2026-12-24. Lending outside the household stays after 1.0. [Spec 094](../app/docs/specs/094-wish-list/spec.md) splits [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357), the wish list section, into these candidates. All seven have merged, the last on 2026-12-24; #357 itself is still open:

- [#488](https://github.com/plainprogrammer/wyrmshoard/issues/488) Design system: the wish list. Done: [spec 105](../app/docs/specs/105-wish-list-design-system/spec.md).
- [#489](https://github.com/plainprogrammer/wyrmshoard/issues/489) Keep a wish list (after #488). **Done 2026-12-24:** [spec 110](../app/docs/specs/110-keep-a-wish-list/spec.md), [PR #549](https://github.com/plainprogrammer/wyrmshoard/pull/549).
- [#490](https://github.com/plainprogrammer/wyrmshoard/issues/490) Wishes in the export and import (after #489). It raises the export format to version 5, and no release was to be cut before it merged (ruling 49). **Done 2026-12-24:** [spec 116](../app/docs/specs/116-wishes-in-export-import/spec.md), [PR #557](https://github.com/plainprogrammer/wyrmshoard/pull/557).
- [#491](https://github.com/plainprogrammer/wyrmshoard/issues/491) Prices on the wish list (after #489 and #369). **Done 2026-12-24:** [spec 124](../app/docs/specs/124-prices-on-the-wish-list/spec.md), [PR #564](https://github.com/plainprogrammer/wyrmshoard/pull/564).
- [#492](https://github.com/plainprogrammer/wyrmshoard/issues/492) Got it: a wished card moves into the collection (after #489). **Done 2026-12-24:** [spec 117](../app/docs/specs/117-got-it-wish-to-copies/spec.md), [PR #554](https://github.com/plainprogrammer/wyrmshoard/pull/554).
- [#493](https://github.com/plainprogrammer/wyrmshoard/issues/493) Tracked price history covers wishes (after #489 and #368). Done: [spec 125](../app/docs/specs/125-tracked-history-covers-wishes/spec.md).
- [#494](https://github.com/plainprogrammer/wyrmshoard/issues/494) Add by number to the wish list (after #489). **Done 2026-12-24:** [spec 118](../app/docs/specs/118-add-by-number-to-wish-list/spec.md), [PR #552](https://github.com/plainprogrammer/wyrmshoard/pull/552).

## Housekeeping lane

Taken between specs.

- [#34](https://github.com/plainprogrammer/Collector/issues/34): show the unofficial-content notice and the source attribution in a footer on every page (research 016). **Done 2026-10-12:** [spec 018](../app/docs/specs/018-content-notice-footer/spec.md), [PR #67](https://github.com/plainprogrammer/Collector/pull/67).
- [#35](https://github.com/plainprogrammer/Collector/issues/35): fit card images without cropping (research 016). **Done 2026-10-12:** [spec 019](../app/docs/specs/019-uncropped-card-images/spec.md), [PR #66](https://github.com/plainprogrammer/Collector/pull/66).
- [#59](https://github.com/plainprogrammer/wyrmshoard/issues/59): browse the catalog without signing in: search and card pages open to everyone, with the collection parts shown only to a signed-in collector (ruling 27). It is an operator setting, off by default (ruling 30), and a hosted instance turns it on. **Done 2026-10-14:** [spec 023](../app/docs/specs/023-signed-out-catalog-browsing/spec.md), [PR #98](https://github.com/plainprogrammer/wyrmshoard/pull/98).
- [#19](https://github.com/plainprogrammer/Collector/issues/19): tighten `app/bin/image-smoke`'s `catalog:status` check. **Done 2026-10-13:** [PR #82](https://github.com/plainprogrammer/Collector/pull/82).
- [#21](https://github.com/plainprogrammer/Collector/issues/21): record the remaining spec 012 evidence.
- [#31](https://github.com/plainprogrammer/Collector/issues/31): local image builds contain the OCR engine twice. **Done 2026-10-13:** [PR #82](https://github.com/plainprogrammer/Collector/pull/82).
- [#60](https://github.com/plainprogrammer/Collector/issues/60): the catalog page reads "Running." after a crash until a retry or 15 minutes pass (noted in spec 015). **Done 2026-10-13:** [PR #69](https://github.com/plainprogrammer/Collector/pull/69).
- [#61](https://github.com/plainprogrammer/Collector/issues/61): a retried job shows "Attempts 0" (noted in spec 015). **Done 2026-10-13:** [PR #70](https://github.com/plainprogrammer/Collector/pull/70).
- [#62](https://github.com/plainprogrammer/Collector/issues/62): the catalog search system spec that times out on GitHub CI only. **Done 2026-10-13:** [PR #71](https://github.com/plainprogrammer/Collector/pull/71).
- [#63](https://github.com/plainprogrammer/Collector/issues/63): the README introduction still says accounts and collections aren't built. **Done 2026-10-13:** [spec 020](../app/docs/specs/020-readme-introduction/spec.md), [PR #72](https://github.com/plainprogrammer/Collector/pull/72).
- [#64](https://github.com/plainprogrammer/wyrmshoard/issues/64): currency is an instance setting and should be a per-account one (hosted-door rule 3). **Done 2026-11-06:** [spec 038](../app/docs/specs/038-currency-per-account/spec.md), [PR #173](https://github.com/plainprogrammer/wyrmshoard/pull/173).
- [#65](https://github.com/plainprogrammer/Collector/issues/65): decide whether fading the tiles of unowned cards fits Scryfall's image guidelines, and mark them another way if it doesn't (found while specifying #35; research 016 didn't examine it). **Done 2026-10-13:** ruled on in decision log 33, [spec 021](../app/docs/specs/021-unowned-tile-marker/spec.md), [PR #88](https://github.com/plainprogrammer/Collector/pull/88).
- [#73](https://github.com/plainprogrammer/Collector/issues/73): the art index reads "Building." after a crashed build until the build goes stale (issue #60's flaw in the art operation; found while fixing #60). **Done 2026-10-13:** [PR #75](https://github.com/plainprogrammer/Collector/pull/75).
- [#74](https://github.com/plainprogrammer/Collector/issues/74): the Scryfall client sleeps for whatever `Retry-After` says, with no upper bound (found while fixing #60). **Done 2026-10-13:** [PR #76](https://github.com/plainprogrammer/Collector/pull/76).
- [#77](https://github.com/plainprogrammer/wyrmshoard/issues/77): an admin can run a waiting rate-limit retry now; discarding one from `/admin/jobs` is out of scope (review of PR #76). **Done 2026-11-09:** [spec 055](../app/docs/specs/055-rate-limit-retry-now/spec.md), [PR #244](https://github.com/plainprogrammer/wyrmshoard/pull/244).
- [#78](https://github.com/plainprogrammer/Collector/issues/78): a second refresh can ask the source while another waits out a rate limit (review of PR #76). **Done 2026-10-14:** [spec 024](../app/docs/specs/024-refresh-rate-limit-wait/spec.md), [PR #96](https://github.com/plainprogrammer/Collector/pull/96).
- [#79](https://github.com/plainprogrammer/Collector/issues/79): a hung art build reads "Interrupted" with a disabled button, where a refresh reads as stalled (review of PR #75). **Done 2026-10-13:** [PR #85](https://github.com/plainprogrammer/Collector/pull/85).
- [#80](https://github.com/plainprogrammer/Collector/issues/80): the art index panel reads plain "Queued." while its retry waits, with no reason and no time (reviews of PR #76). **Done 2026-10-13:** [PR #85](https://github.com/plainprogrammer/Collector/pull/85).
- [#81](https://github.com/plainprogrammer/Collector/issues/81): after a 429 with no usable `Retry-After`, the Scryfall client retries inside the 30 seconds the rate limit lasts (noted by the author of PR #76). **Done 2026-10-13:** [PR #87](https://github.com/plainprogrammer/Collector/pull/87).
- [#84](https://github.com/plainprogrammer/Collector/issues/84): the admin catalog shows raw exception classes when a refresh or build fails (found in the review of the fix for #79 and #80). **Done 2026-10-14:** [PR #95](https://github.com/plainprogrammer/Collector/pull/95).
- [#86](https://github.com/plainprogrammer/wyrmshoard/issues/86): rate-limit retries count over a job's whole life, so a long build can run out (found in the review of the fix for #81). **Done 2026-11-06:** [spec 043](../app/docs/specs/043-rate-limit-retry-progress/spec.md), [PR #191](https://github.com/plainprogrammer/wyrmshoard/pull/191).
- [#102](https://github.com/plainprogrammer/wyrmshoard/issues/102): keep the current architecture in area docs, starting with catalog operations, with a specs index, frozen specs and plans retired after merge (maintainer rulings 2026-10-15). **Done 2026-10-15:** [spec 027](../app/docs/specs/027-architecture-area-docs/spec.md), [PR #110](https://github.com/plainprogrammer/wyrmshoard/pull/110).
- [#103](https://github.com/plainprogrammer/wyrmshoard/issues/103): adopt YARD for the Ruby code's documentation, with the area docs linked in (spec 027 slice B). **Done 2026-11-09:** [spec 054](../app/docs/specs/054-adopt-yard/spec.md), [ADR 0027](../app/docs/adr/0027-yard-for-api-documentation.md), [PR #245](https://github.com/plainprogrammer/wyrmshoard/pull/245).
- [#104](https://github.com/plainprogrammer/wyrmshoard/issues/104): area doc for catalog core (spec 027 slice C). **Done 2026-11-06:** [catalog core](../app/docs/architecture/catalog-core.md), [PR #207](https://github.com/plainprogrammer/wyrmshoard/pull/207).
- [#105](https://github.com/plainprogrammer/wyrmshoard/issues/105): area doc for collection and lots (spec 027 slice C). **Done 2026-10-27:** [collection and lots](../app/docs/architecture/collection-and-lots.md), [PR #144](https://github.com/plainprogrammer/wyrmshoard/pull/144).
- [#106](https://github.com/plainprogrammer/wyrmshoard/issues/106): area doc for tenancy and accounts (spec 027 slice C). **Done 2026-11-06:** [tenancy and accounts](../app/docs/architecture/tenancy-and-accounts.md), [PR #221](https://github.com/plainprogrammer/wyrmshoard/pull/221).
- [#107](https://github.com/plainprogrammer/wyrmshoard/issues/107): area doc for the scanner (spec 027 slice C). **Done 2026-11-06:** [scanner](../app/docs/architecture/scanner.md), [PR #222](https://github.com/plainprogrammer/wyrmshoard/pull/222).
- [#108](https://github.com/plainprogrammer/wyrmshoard/issues/108): area doc for data portability (spec 027 slice C). **Done 2026-10-23:** [data portability](../app/docs/architecture/data-portability.md), [PR #129](https://github.com/plainprogrammer/wyrmshoard/pull/129).
- [#109](https://github.com/plainprogrammer/wyrmshoard/issues/109): area doc for release and deploy (spec 027 slice C). **Done 2026-10-23:** [release and deploy](../app/docs/architecture/release-and-deploy.md), [PR #130](https://github.com/plainprogrammer/wyrmshoard/pull/130).
- [#118](https://github.com/plainprogrammer/Collector/issues/118): system specs follow the host's dark mode, so light-theme examples fail; the default driver is pinned to light, and the dark drivers take the first driver's Firefox binary (found while running `app/bin/ci` for spec 028). **Done 2026-10-20.**
- [#145](https://github.com/plainprogrammer/Collector/issues/145): spike: why `app/bin/ci` grew from minutes to 20–30, and why the pre-push hook stopped gating past its timeout. **Done 2026-10-31:** findings in [research.md](../app/docs/specs/035-ci-shards/research.md); the fixes in [#147](https://github.com/plainprogrammer/Collector/pull/147) (the parity example) and [#148](https://github.com/plainprogrammer/Collector/pull/148) (the hooks block on a timeout).
- Spec 035, from #145: `app/bin/ci` groups, used by GitHub's RSpec shards and by the pre-push hook, which skips RSpec for a documentation-only branch. **Shipped 2026-11-01:** [spec 035](../app/docs/specs/035-ci-shards/spec.md), [PR #149](https://github.com/plainprogrammer/Collector/pull/149), with its verification, review fixes and four shards in a follow-up pull request; GitHub's verdict went from a median 348 s to 140 s.
- [#164](https://github.com/plainprogrammer/Collector/issues/164): dependency advisories: Dependabot's security updates for the Ruby gems as one group, a daily scheduled run of both audits on `main`, and the response to a red audit written into the release-and-deploy area doc (found on 2026-11-03, when five Dependabot pull requests failed on advisories for gems that no Dependabot pull request covered). **Done 2026-11-03:** [spec 036](../app/docs/specs/036-advisory-response/spec.md), [PR #163](https://github.com/plainprogrammer/Collector/pull/163); the maintainer's post-merge checks are in its `verification.md`.
- [#401](https://github.com/plainprogrammer/Collector/issues/401): contribution policy: a sign-off on every commit, and licence identifiers in the source (accounts design, 2026-11-13).
- [#402](https://github.com/plainprogrammer/wyrmshoard/issues/402): CI fails on a dependency whose licence isn't allowed (accounts design, 2026-11-13). **Done 2026-11-13:** [spec 091](../app/docs/specs/091-licence-check-in-ci/spec.md), [PR #422](https://github.com/plainprogrammer/wyrmshoard/pull/422): an `app/bin/ci checks` step judges the gems and the manifest's JavaScript, OCR, font and icon entries against an allowed list in `app/config/licence_policy.yml`, with named exceptions.
- [#122](https://github.com/plainprogrammer/wyrmshoard/issues/122): the art index panel and `catalog:status` say "ready" when the finished build's index file is missing (after a restore, or a lost directory). **Done 2026-11-06:** [spec 039](../app/docs/specs/039-art-index-missing-file/spec.md), [PR #175](https://github.com/plainprogrammer/wyrmshoard/pull/175).
- [#374](https://github.com/plainprogrammer/wyrmshoard/issues/374): show the running version, the commit it was built from and Wyrm's Hoard's licence (AGPL-3.0, with a link to the source of the running build) in the footer on every page (the scanner shows it in its sheets, spec 082); the image carries its build facts and `app/bin/image-smoke` checks them. **Done 2026-11-13:** [spec 084](../app/docs/specs/084-version-and-licence-in-app/spec.md), [PR #378](https://github.com/plainprogrammer/wyrmshoard/pull/378).
- [#376](https://github.com/plainprogrammer/wyrmshoard/issues/376): list the licences of the third-party software and assets in the image (the gems, the OCR engine, the JavaScript, the fonts), readable from the app (split from #374 by the maintainer's ruling of 2026-11-13, spec 084 decision 8). **Done 2026-11-13:** [spec 087](../app/docs/specs/087-third-party-licences-in-app/spec.md), [PR #412](https://github.com/plainprogrammer/wyrmshoard/pull/412).
- [#469](https://github.com/plainprogrammer/wyrmshoard/issues/469): RSpec in parallel workers, locally, in the pre-push hook and in each GitHub shard, with `app/bin/ci fast` for development loops and a weekly single-process run (found on 2026-12-13, when a full `app/bin/ci` took 12 min, within three minutes of the hook's timeout). **Done 2026-12-17:** [spec 093](../app/docs/specs/093-parallel-local-ci/spec.md), [PR #473](https://github.com/plainprogrammer/wyrmshoard/pull/473).
- [#433](https://github.com/plainprogrammer/wyrmshoard/issues/433): rename the application to Wyrm's Hoard, as a clean break ([ADR 0032](../app/docs/adr/0032-the-rename-is-a-clean-break.md), [ADR 0033](../app/docs/adr/0033-the-image-moves-to-a-new-package.md)). **Done 2026-12-15:** [spec 092](../app/docs/specs/092-rename-to-wyrms-hoard/spec.md), [PR #468](https://github.com/plainprogrammer/wyrmshoard/pull/468), [PR #470](https://github.com/plainprogrammer/wyrmshoard/pull/470), [PR #471](https://github.com/plainprogrammer/wyrmshoard/pull/471), [PR #472](https://github.com/plainprogrammer/wyrmshoard/pull/472), and release 0.4.0 under the new name, its evidence in [PR #475](https://github.com/plainprogrammer/wyrmshoard/pull/475).
- [#485](https://github.com/plainprogrammer/wyrmshoard/issues/485): move the repository to a monorepo in place, with the app in `app/` and the site in `site/` ([ADR 0034](adr/0034-the-repository-is-a-monorepo-in-place.md), [repository layout](repository-layout.md)). **Done 2026-12-18:** the decision ([PR #496](https://github.com/plainprogrammer/wyrmshoard/pull/496)), the app's move ([spec 095](../app/docs/specs/095-move-app-into-app/spec.md), [PR #498](https://github.com/plainprogrammer/wyrmshoard/pull/498)), the thin root and the `deploy/` guard ([spec 096](../app/docs/specs/096-thin-root/spec.md), [PR #509](https://github.com/plainprogrammer/wyrmshoard/pull/509)), the path references ([spec 097](../app/docs/specs/097-path-references/spec.md), [PR #512](https://github.com/plainprogrammer/wyrmshoard/pull/512)) and the site ([spec 098](../app/docs/specs/098-site-start/spec.md), [PR #516](https://github.com/plainprogrammer/wyrmshoard/pull/516)). The tracking issue closed on 2026-12-20, after the maintainer's own steps.

## Parked until after 1.0

| Item | Deferred by |
|---|---|
| Estimated value, price charts, value over time, price alerts, "Update prices" | Specs 002, 004, 006; ruling 2026-10-11. Market prices themselves moved into 1.0 on 2026-11-13 (rulings 35–40, the prices lane) |
| Lending outside the household | Spec 006; ruling 2026-10-11. Borrowing within a household is in 1.0 (ruling 47, [#388](https://github.com/plainprogrammer/Collector/issues/388)) |
| Importing files from other tools | Ruling 2026-10-11 |
| Art matching on the photo path | Spec 011; ruling 2026-10-11 |
| Native apps | Spec 005; ruling 2026-10-11 |
| Quick filters (set, finish, condition), grid sort | Specs 004, 006 |
| Scryfall `/migrations`, set-change probe, digital-only printings, search syntax | Spec 002 |
| A general jobs console, settings for schedule and languages in the app | Spec 015 |
| Attestations and SBOMs, GitHub Releases | Spec 012. The version shown in the app, deferred there too, is built ([spec 084](../app/docs/specs/084-version-and-licence-in-app/spec.md)) |

The second half of the table wasn't ruled on in the interview. Those items were deferred by their specs and no 1.0 theme needs them.

## Decision log

Rulings by the maintainer. Later planning builds on these and doesn't ask them again.

### 2026-10-11: north-star interview

| # | Question | Ruling |
|---|---|---|
| 1 | What outcome means success in a year? | The maintainer's own and family's collection hosted in Collector, and a hosted offering available. |
| 2 | What form does the hosted offering take? | Undecided. Keep the door open; no commitment to paid, free or invite-only. |
| 3 | What must exist before the family's real collection moves in? | Data safety, locations, comics. Market value is not a blocker. (Comics made conditional by ruling 18.) |
| 4 | In what order? | Data safety, then locations, with the comics source research alongside. (Typed entry placed between them by ruling 16.) |
| 5 | How do family members' collections relate? | Both personal collections and a shared household one. |
| 6 | When does that land? | After 1.0, with no early decision on the ownership model. A format bump and migrations are accepted then. |
| 7 | Where does the scanner stand? | The scanner as built is parked. Bulk entry is the 1.0 need. |
| 8 | Which bulk entry paths are needed for 1.0? | Continuous scanning and fast typed entry. Not importing other tools' files. (Sitting-wide defaults reversed by ruling 20.) |
| 9 | What does comics in 1.0 include? | It depends on the research; the maintainer rules on the scope from its findings. |
| 10 | Which rules keep a hosted service possible? | All four hosted-door rules in the north star. |
| 11 | What marks 1.0? | The three checks of the 1.0 test. No date. |
| 12 | How large is a spec? | One outcome, one PR. |
| 13 | What about foundational decisions with no ADR? | Backfill the load-bearing four: ADRs 0016–0019, each statement confirmed by the maintainer. Hotwire without Node and Solid Queue inside Puma stay as rules. |
| 14 | Which items are confirmed as after 1.0? | Market prices and value; wishlists and lending; hosted-service features. |
| 15 | Which parts of the scanner's tail are in 1.0? | Japanese cards, the unseen-card margin sitting, detection on live frames. Art on the photo path and native apps are after 1.0. |
| 16 | Where does bulk entry sit? | Typed entry after data safety; the scanner work after locations. |
| 17 | Are the instance settings a breach of rule 3? | Only currency. Catalog languages and art matching are operator settings. Scryfall's terms are unchecked and become item 1. |
| 18 | May comics leave 1.0? | Yes: comics may move out of 1.0 entirely on the research ruling. Theme E is last on the line. |
| 19 | Does new collector-owned data extend the export in the same PR? | Yes ("export covers it"). |
| 20 | What does a sitting set once? | Location, condition and language. |
| 21 | Which language does the non-English spike target? | Japanese. |
| 22 | What about the milestone titled "MTG & Comics"? | Renamed on 2026-10-11 to drop comics; they are added back if the ruling puts them in. |
| 23 | Spec 004's admin users page shows copy counts and deletes collections with their users. Is that a breach of "the operator is not the user"? | No. The rule is narrowed to the items in a collection: an admin page never shows or edits them. Account management and aggregate counts are allowed. |
| 24 | Does the goal name the hosted offering? | Yes, as an outcome wanted after 1.0, kept open and not scheduled. |
| 25 | What does issue #23's research produce? | Findings and a recommendation. The maintainer rules on them before any comics spec is written; the issue was updated to say so. |
| 26 | When does the comics source research start? | Deferred for now, with no start set. This replaces "alongside" in rulings 4 and 18; theme C doesn't wait for it. |
| 27 | Does Scryfall pass the "source terms allow hosting" rule? | Yes for a free hosted service. For a paid one: any Wizards of the Coast or Scryfall data is publicly accessible on a hosted instance, with search open to everyone including unauthenticated visitors, and no paid plan is built until Wizards' position is settled. |
| 28 | What about the notice, attribution and image-fit gaps? | A footer notice on every page (issue #34), and the image-fit fix (issue #35). |
| 29 | Are anonymous card pages parked with the hosted-service features? | No. Ruling 27 covers them: card pages are opened with search, as one housekeeping candidate. |
| 30 | Is the catalog open to visitors on every instance? | No. It is an operator setting, off by default; a hosted instance turns it on. |
| 31 | How is the backlog tracked ahead of 1.0? | In GitHub issues on the 1.0 milestone and in this roadmap: one issue per candidate, created on 2026-10-11 (#37–#64, with #19, #21, #31, #34 and #35). |

### 2026-10-11: export format (spec 017)

| # | Question | Ruling |
|---|---|---|
| 32 | What is the export format? | One JSON document per account, keyed by the catalog source's ids, holding the profile, one currency and the lots. Its version is a whole number that rises when an older reader would misread a file or lose the collector's data from it, so locations will make version 2. The rulings are decisions 1 to 20 of [spec 017](../app/docs/specs/017-export-format/spec.md), recorded in [ADR 0020](../app/docs/adr/0020-export-format.md). |

### 2026-10-13: unowned tiles (spec 021)

| # | Question | Ruling |
|---|---|---|
| 33 | Does fading the tile of an unowned card fit Scryfall's image guidelines? | The fade goes. The card image is shown as supplied, with nothing over it, and an unowned tile carries a visible "Not owned" marker under the image. Chosen from four rendered looks at desktop and phone width in both themes ([#65](https://github.com/plainprogrammer/Collector/issues/65), [spec 021](../app/docs/specs/021-unowned-tile-marker/spec.md)). Whether the quantity badge on the image counts as a "stamp" under the same guideline is not ruled on. |

### 2026-10-21: locations (spec 029)

| # | Question | Ruling |
|---|---|---|
| 34 | Do locations make the export format version 2, as ruling 32 says? | Yes: ruling 32 stands for the locations list (the places themselves, [spec 029](../app/docs/specs/029-manage-locations/spec.md) decision 1, [ADR 0023](../app/docs/adr/0023-locations-make-export-format-version-2.md)). Putting a lot in a location (item 10) is a further change to data the collector owns and raises the format to version 3. |

### 2026-11-13: market prices (price data design)

| # | Question | Ruling |
|---|---|---|
| 35 | Do market prices stay parked until after 1.0 (ruling 14)? | No. Recording prices, and a basic display of them, move into 1.0 as the prices lane ([design](../app/docs/superpowers/specs/2026-11-13-price-data-design.md)). Estimated value, charts, value over time and alerts stay after 1.0. |
| 36 | Where do prices come from? | Scryfall's bulk file, the catalog's own source. Sources are pluggable, and only Scryfall's is built. Card Kingdom's price list is left out because its terms for commercial use are unclear. |
| 37 | Who sees prices and their history? | Everyone who can see the card: anonymous visitors of an open catalog and free accounts as well as paid ones (ruling 27). No price API or dataset is published. |
| 38 | How much history is kept? | A hosted instance keeps it for the whole catalog. A self-hosted instance chooses a level, and the documentation says what each costs in disk. |
| 39 | How is history stored? | Changes only: a row when a price differs from the last one recorded. Thinning old history is a later concern. |
| 40 | What does the price refresh record about itself? | Each run's work and the prices database's size, to measure growth in the beta environment. This covers the price refresh only, not the catalog refresh. |

### 2026-11-13: prices on non-English printings (research 083)

| # | Question | Ruling |
|---|---|---|
| 41 | What price does a non-English printing show? | Option C of [research 083](../app/docs/specs/083-non-english-printing-prices/research.md): Scryfall's file carries no price of its language for a non-English printing that has an English twin (the English printing of the same set code and collector number), so such a printing shows the twin's price for the same finish, labelled as the English printing's, and nothing for a finish the twin hasn't. A printing with no twin is a product of its own and shows its own price. The consequences for [#364](https://github.com/plainprogrammer/Collector/issues/364), [#365](https://github.com/plainprogrammer/Collector/issues/365), [#368](https://github.com/plainprogrammer/Collector/issues/368) and [#369](https://github.com/plainprogrammer/Collector/issues/369) are listed in the research note. |

### 2026-11-13: households and the hosted service (accounts design)

| # | Question | Ruling |
|---|---|---|
| 42 | What form does the hosted offering take (ruling 2), and under which licence? | A paid service with a free plan, on the same AGPL-3.0 code. Collector stays one codebase with no proprietary add-ons, and a hosted instance differs from a self-hosted one by configuration only. The service sells hosting, backups, catalog upkeep, household sharing, support and, later, AI features on the operator's keys. Plans are priced per household ([design](../app/docs/superpowers/specs/2026-11-13-households-and-hosted-service-design.md), decisions 1 and 5 to 8). |
| 43 | Do personal and household collections side by side stay after 1.0 (ruling 6)? | No. They move into 1.0 as the households lane, alongside the deck and location work. |
| 44 | What is the ownership model? | A household of accounts: an account stays the unit of ownership and privacy, and a household has each member's own account and one shared account. A member or the household can own a deck, a binder or any other location. A kid's collection is treated like any other member's and isn't visible to other members by default. The ADR that supersedes the one-user half of ADR 0017 is written with [#380](https://github.com/plainprogrammer/Collector/issues/380). |
| 45 | Do hosted-service features stay after 1.0 (ruling 14)? | No. Hosted mode, plans, limits, billing, email, public sign-up and operator backups move into 1.0 as the hosted lane, to take a hosted service to market sooner. The 1.0 test is unchanged. |
| 46 | Does ruling 27's "no paid plan is built until Wizards' position is settled" hold the billing code back? | No. Ruling 27 is narrowed from "built" to "offered": the plan and billing code is built behind hosted mode while the position is being settled ([#390](https://github.com/plainprogrammer/Collector/issues/390)), and no paid plan is offered at a hosted instance before it is. The rest of ruling 27 stands. |
| 47 | Is borrowing from the household's collection in 1.0? | Yes ([#388](https://github.com/plainprogrammer/Collector/issues/388)). Borrowing and lending are needed for a household to work well, so the scope is accepted. |

### 2026-12-24: the wish list (spec 110)

| # | Question | Ruling |
|---|---|---|
| 48 | Are wishlists in 1.0? Ruling 14 puts them after it, while the 1.0 milestone holds [#357](https://github.com/plainprogrammer/wyrmshoard/issues/357). | Yes. Wishlists move into 1.0. This supersedes ruling 14 for wishlists only: lending outside the household stays after 1.0. |
| 49 | May the wish list be built before the export carries it, although "export covers it" (ruling 19) puts both in one pull request? | Yes, as a dated exception for the wish list alone ([spec 110](../app/docs/specs/110-keep-a-wish-list/spec.md) decision 12). Spec 110 lists wishes as left out of the export, [#490](https://github.com/plainprogrammer/wyrmshoard/issues/490) adds them as format version 5, and no release is cut until #490 has merged ([releasing](../app/docs/releasing.md)). `edge` images built between the two hold wishes that can't be exported; a backup holds them. The rule stands for every other spec. |
