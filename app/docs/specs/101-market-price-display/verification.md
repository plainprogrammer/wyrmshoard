# Verification, spec 101

## Screenshots

Taken by a throwaway system spec in headless Firefox (not committed), from factory data and placeholder printings: Lightning Bolt (MH3 214), an English nonfoil copy priced $1.42, and a Japanese foil copy priced through its English twin at $3.10; the clock fixed at 2026-12-23 so the date reads "Nov 12". `data-theme` is set explicitly for light too. The 390 px shots are taken in a 390 px frame, since headless Firefox won't open a window under 500 px.

![Card page, light, 1280 px](screenshots/card-page-light-1280.png)

Card page, light, 1280 px: look at the Market price block under the details. The finish labels are on the left and the amounts line up on the right in mono type; the source line and the attribution are muted small text beneath, and "Scryfall" is a brand-coloured link. Factory data, placeholder printings.

![Card page, dark, 1280 px](screenshots/card-page-dark-1280.png)

Card page, dark, 1280 px: look at the same block; the labels, amounts and source line are readable on the dark surface and the link is the dark brand colour. Factory data, placeholder printings.

![Card page, light, 390 px](screenshots/card-page-light-390.png)

Card page, light, 390 px (the frame is scrolled to the block): look at the rows spanning the width with the amounts at the right edge, and the source line and attribution wrapping with no clipping. Factory data, placeholder printings.

![Card page, dark, 390 px](screenshots/card-page-dark-390.png)

Card page, dark, 390 px (scrolled to the block): look at the same block in the dark theme. Factory data, placeholder printings.

![Collection table, light, 1280 px](screenshots/table-light-1280.png)

Collection table, light, 1280 px: look at the Market column after Paid, right-aligned, the dashed "English printing" tag beside the Japanese copy's price, and the one note under the table. Factory data, placeholder printings.

![Collection table, dark, 1280 px](screenshots/table-dark-1280.png)

Collection table, dark, 1280 px: look at the same column, tag and note on the dark surface. Factory data, placeholder printings.

![Collection table, light, 390 px](screenshots/table-light-390.png)

Collection table, light, 390 px: look at the price in the line under the name ("... · EN · $1.42", "... · JA · $3.10 English printing", the tag wrapping to a second line), no Market header, and the note under the table. Factory data, placeholder printings.

![Collection table, dark, 390 px](screenshots/table-dark-390.png)

Collection table, dark, 390 px: look at the same lines and note in the dark theme. Factory data, placeholder printings.

The 1280 px table shots were not retaken after the hidden band moved to 899 px: their container is 1185 px, outside the band, and the cell's markup is as it was.

What the first look at these shots found: the source's name ("Scryfall") in the source line and in the table's note drew in the browser's default link colour (blue on light, cyan on dark), not the brand colour. Fixed with a rule in the "Market price (spec 101)" block of `additions.css` and a sentence in `docs/design-system/components/MarketPrice.md`; the shots above are taken after it, and `spec/system/market_price_spec.rb` checks the colour in both themes (it failed with the default blue before the rule).

## System specs

- `bin/rspec spec/system/market_price_spec.rb`: 13 examples, 0 failures: the card page in light and dark at wide and phone widths and no sideways scroll at 360 px; the table's Market column wide and the price in the name line on a 390 frame; the column and the note hidden from 640 to 899 px and shown from 900 px; the widest realistic row at the 900, 994, 995, 1024 and 1280 px frames and in the phone line; a visitor of an open catalog; contrast of the price text, the finish label and the muted source line, and the brand-coloured source link, in both themes.
- The examples can fail: with `.c-price__source` coloured `var(--line)` and `.c-price__amount { min-width:500px }` the contrast and the narrow examples went red; with the hidden band's bound put back to 799 px the 900 and 994 px examples went red (the table is 859.5 px wide in a 805 px container); with it raised to 999 px the 995 and 1024 px examples and the band example went red.
- Table width of the widest realistic row (a 20-character name, a place, a paid price of £12.00, the twin's foil price of "$120.00 USD" with its tag, in a GBP account), measured at each frame (container = frame minus 95 px): with the column hidden up to 799 px, `table / container / min-content`: 800 px 749.7 / 705 / 749.7 (column hidden); 900 px 859.5 / 805 / 859.5 (shown, overflowing); 994 px 899 / 899 / 859.5; 995 px 900 / 900 / 859.5; 1024 px 929 / 929 / 859.5; 1280 px 1185 / 1185 / 859.5. With it hidden up to 899 px: 800 px 749.7 / 705 / 749.7; 900 px 805 / 805 / 749.7; 994 px 899 / 899 / 749.7 (hidden); 995 px 900 / 900 / 859.5; 1024 px 929 / 929 / 859.5; 1280 px 1185 / 1185 / 859.5 (shown). The table fits from a 900 px container with the column shown (40 px to spare) and from 805 px with it hidden. At the 800 px frame (container 705 px) this row's table is 749.7 px wide even with the column hidden, 45 px over: that is the name and place columns, not the Market column (their rules are #208's and spec 048's, which this spec leaves alone), and the 800 px example uses the short-named row, which fits.
- The wide table's fit with the new Market column first failed 11 examples of `collection_table_fit_spec.rb` and `collection_row_place_spec.rb` in containers of 640 to 800 px; the column and the note are hidden in a band of the container instead (`c-table__market`, one container query in the "Market price (spec 101)" block), first 640 to 799 px and, after the widest row was measured, 640 to 899 px.

Final runs (batch H): `bin/rspec spec/system/market_price_spec.rb` 13 examples, 0 failures; `bin/rspec spec/system/collection_table_spec.rb spec/system/collection_row_place_spec.rb spec/system/collection_table_fit_spec.rb spec/system/card_page_spec.rb spec/system/collection_views_spec.rb` 49 examples, 0 failures; `bin/rspec spec/requests/collection_prices_spec.rb spec/requests/catalog/card_page_prices_spec.rb spec/helpers/market_price_helper_spec.rb spec/design_system_files_spec.rb spec/price_display_guard_spec.rb` 79 examples, 0 failures; `bin/ci checks` passed.

A mixed page (prices from a loaded source and another source with no finished refresh) shows its prices and source lines and not "not loaded": asserted at the reader (`spec/models/prices/reader_spec.rb:290`, not loaded and a note present); no request example, since a page of two types needs a second collectible's lots, which the collection and the card page can't render.

## Acceptance criteria and their evidence

Every criterion of spec 101 (version 0.3.4) with the `file:line` of the example that asserts it, found by reading the examples and not by their AC tags (other specs reuse the same numbers). An example that proves a criterion in the browser is `spec/system/market_price_spec.rb`; a clause proven only by reading a document, a screenshot or a source file says so in its row. The widest realistic row fits a container from 900 px up with the column shown, and the column is hidden below (`market_price_spec.rb:153` and `:164`; the measured widths are in System specs above).

| Criterion | Evidence |
|-----------|----------|
| AC-1.1 | `spec/requests/catalog/card_page_prices_spec.rb:45` |
| AC-1.2 | `spec/requests/catalog/card_page_prices_spec.rb:207` (visitor of an open catalog, no account statement), `spec/requests/catalog/card_page_prices_spec.rb:186` (default currency), `spec/system/market_price_spec.rb:184` (the same block in the browser) |
| AC-1.3 | `spec/requests/catalog/card_page_prices_spec.rb:73` (free account and admin see the same), `spec/price_display_guard_spec.rb:154` (no role, admin or hosted setting in the reader, helper and views), `spec/price_display_guard_spec.rb:159` (the pattern can flag) |
| AC-1.4 | `spec/requests/catalog/card_page_prices_spec.rb:63` (attribution once, link with `rel=noopener`), `spec/helpers/market_price_helper_spec.rb:36` and `spec/helpers/market_price_helper_spec.rb:45` (https address only, otherwise plain text) |
| AC-1.5 | `spec/requests/catalog/card_page_prices_spec.rb:93` |
| AC-1.6 | `spec/requests/catalog/card_page_prices_spec.rb:84` |
| AC-1.7 | `spec/requests/catalog/card_page_prices_spec.rb:138` |
| AC-1.8 | `spec/requests/catalog/card_page_prices_spec.rb:284` |
| AC-2.1 | `spec/requests/collection_prices_spec.rb:57` (finish and condition), `spec/requests/collection_prices_spec.rb:202` (a Japanese row's language) |
| AC-2.2 | `spec/requests/collection_prices_spec.rb:74` |
| AC-2.3 | `spec/requests/collection_prices_spec.rb:47` (header "Market"), `spec/requests/collection_prices_spec.rb:84` (the note once) |
| AC-2.4 | `spec/requests/collection_prices_spec.rb:94` (the price in the phone line before the place; the header and cells are `is-opt`), `spec/system/market_price_spec.rb:95` (a 390 px frame: no Market header, the price in the line) |
| AC-2.5 | `spec/requests/collection_prices_spec.rb:103` (bulk mode), `spec/requests/collection_prices_spec.rb:113` and `spec/requests/collection_prices_spec.rb:123` (the two refused re-renders) |
| AC-2.6 | `spec/requests/collection_prices_spec.rb:66` |
| AC-2.7 | `spec/requests/collection_prices_spec.rb:138` |
| AC-2.8 | `spec/system/market_price_spec.rb:113` (an 800 px frame: header, cells and note hidden and the table no wider than its container; a 995 px frame, a container of 900 px: shown), `spec/system/market_price_spec.rb:153` (the widest realistic row: hidden and fitting at 900 and 994 px frames), `spec/system/market_price_spec.rb:164` (shown and fitting at 995, 1024 and 1280 px); `spec/system/collection_table_fit_spec.rb` measures the fit at 735 to 800 px frames and is not tagged with this spec |
| AC-3.1 | `spec/requests/catalog/card_page_prices_spec.rb:160` (card page), `spec/requests/collection_prices_spec.rb:183` (table) |
| AC-3.2 | `spec/requests/catalog/card_page_prices_spec.rb:145`, `spec/models/prices/reader_spec.rb:174` |
| AC-3.3 | `spec/requests/catalog/card_page_prices_spec.rb:170` |
| AC-3.4 | `spec/requests/collection_prices_spec.rb:191` |
| AC-3.5 | `spec/requests/catalog/card_page_prices_spec.rb:186`, `spec/helpers/market_price_helper_spec.rb:77` (no "converted" clause for a visitor) |
| AC-3.6 | `spec/price_display_guard_spec.rb:154` (no `currency_unit` or `Current.account` in the reader, helper and views), `spec/currency_reads_spec.rb:9` and `:15` (the instance default is read only by `Account` and the initializer, and by `Account` once, in `Account.default_currency_code`), `spec/models/account_default_currency_spec.rb:9` and `:17` |
| AC-3.7 | `spec/lib/wyrms_hoard/currency_names_spec.rb:6` (a name for exactly the codes of `SYMBOLS`), `:15` (every currency a registered source declares has one; added in batch G, the clause had no example) |
| AC-4.1 | `spec/requests/catalog/card_page_prices_spec.rb:226`, `spec/models/prices/reader_twin_spec.rb:29` |
| AC-4.2 | `spec/requests/collection_prices_spec.rb:202`, `spec/system/market_price_spec.rb:95` (the tag in the Market cell of a wide table) |
| AC-4.3 | `spec/models/prices/reader_twin_spec.rb:40` |
| AC-4.4 | `spec/models/prices/reader_twin_spec.rb:69` |
| AC-4.5 | `spec/requests/catalog/card_page_prices_spec.rb:234`, `spec/models/prices/reader_twin_spec.rb:88` |
| AC-4.6 | `spec/models/prices/reader_twin_spec.rb:48`, `spec/models/prices/reader_twin_spec.rb:58` |
| AC-4.7 | `spec/models/prices/reader_twin_spec.rb:105` |
| AC-4.8 | `spec/models/prices/reader_twin_spec.rb:120` |
| AC-4.9 | `spec/requests/collection_prices_spec.rb:202` (the phone line reads "MH3 · 214 · Foil · JA · $3.00 English printing · Binder": the price, its tag, then the place), `spec/system/market_price_spec.rb:174` (the same in a 390 px frame, with a three-digit price); the preview and the screenshots `table-light-390.png` and `table-dark-390.png` show it |
| AC-5.1 | `spec/models/prices/reader_spec.rb:62` |
| AC-5.2 | `spec/models/prices/reader_spec.rb:53` (the run's day, not the row's `reported_on`), `spec/requests/catalog/card_page_prices_spec.rb:121`, `spec/requests/catalog/card_page_prices_spec.rb:131` (the year in another year), `spec/helpers/market_price_helper_spec.rb:58` |
| AC-5.3 | `spec/requests/catalog/card_page_prices_spec.rb:257`, `spec/requests/collection_prices_spec.rb:218` |
| AC-5.4 | `spec/models/prices/reader_spec.rb:110` (a price of 0 cents is no reading) |
| AC-5.5 | `spec/requests/catalog/card_page_prices_spec.rb:102`, `spec/requests/catalog/card_page_prices_spec.rb:113` |
| AC-5.6 | `spec/models/prices/reader_spec.rb:124` |
| AC-5.7 | `spec/models/prices/reader_spec.rb:132` |
| AC-5.8 | `spec/requests/catalog/card_page_prices_spec.rb:273`, `spec/requests/collection_prices_spec.rb:238` |
| AC-5.9 | `spec/models/prices/reader_spec.rb:117` (a series no longer declared), `spec/models/prices/reader_spec.rb:91` (an entry whose language the latest run did not read) |
| AC-5.10 | `spec/models/prices/reader_spec.rb:84`, `spec/models/prices/reader_spec.rb:91`, `spec/models/prices/reader_twin_spec.rb:98` |
| AC-5.11 | `spec/requests/collection_prices_spec.rb:227` |
| AC-6.1 | `spec/requests/query_counts_spec.rb:294`, `spec/requests/query_counts_spec.rb:306`, `spec/requests/query_counts_spec.rb:317` (the table, with and without a twin, and the bulk table, with few and many lots), `spec/price_display_guard_spec.rb:62` |
| AC-6.2 | `spec/requests/query_counts_spec.rb:336`, `spec/requests/query_counts_spec.rb:347` (the card page, with and without a twin), `spec/price_display_guard_spec.rb:96` |
| AC-6.3 | `spec/requests/collection_prices_spec.rb:148` (no statement of the reader's while the rows render), `spec/price_display_guard_spec.rb:62`, `spec/price_display_guard_spec.rb:96`, `spec/price_display_guard_spec.rb:106`, `spec/models/prices/reader_spec.rb:256`, `spec/models/prices/reader_spec.rb:281` |
| AC-6.4 | `spec/price_source_core_spec.rb:19` (the core files, the helper and the partials name no collectible, source or marketplace), `:24` (the list covers them) |
| AC-6.5 | `spec/models/mtg/scryfall/price_quotes_labels_spec.rb:6`, `:16`, `:24`, `:31` (Scryfall's labels and reference language), `spec/models/prices/sources_spec.rb:99` to `:138` (`PriceSource.sync!` verification raises `ConfigurationError` naming the member), `:142` (the fake source's members and `ArgumentError` for an undeclared series), `spec/models/price_source_spec.rb:42` (`PriceSource.sync!` writes nothing for a source that fails the contract) |
| AC-6.6 | `spec/price_display_guard_spec.rb:85` (the pages render with WebMock blocking any request) |
| AC-6.7 | `spec/models/prices/reader_twin_spec.rb:132` (the twin statement's plan uses the composite index), `spec/migrations/catalog_entries_twin_index_spec.rb:10`, `:16`, `:20`; that the migration is reversible and an upgrade proof passes is the CI's migration guard (`ruby script/upgrade/guard.rb`, a `bin/ci checks` step) and `bin/upgrade-smoke`, not an example of this spec |
| AC-6.8 | `spec/requests/collection_prices_spec.rb:157` |
| AC-7.1 | `spec/system/market_price_spec.rb:69` (card page, light and dark, wide and 390 px), `spec/system/market_price_spec.rb:95` (table wide and 390 px), `spec/system/market_price_spec.rb:83` and `spec/system/market_price_spec.rb:129` (no sideways scroll at 360 px), `spec/system/market_price_spec.rb:153` and `spec/system/market_price_spec.rb:164` (the table fits at 900 to 1280 px), `spec/system/market_price_spec.rb:216` (the card page's contrast of the price text, the finish label and the source line, and the brand-coloured link, in both themes); the table's note, cell and tag use the same ink tokens, verified by reading the CSS; and the eight screenshots above, read by eye |
| AC-7.2 | `spec/design_system_files_spec.rb:68` (one block with token variables only, above the reduced-motion block) and `:76` (the document and the preview exist); the README entry and the content of `MarketPrice.md` and its preview are verified by reading |

## Implementation review

SPEC-ALIGNED WITH MINOR FINDINGS (final verdict, 2026-12-23: round 1 and round 2 each returned NEEDS CHANGES, every finding was fixed or ruled, and the coordinator checked the result against the measured numbers below and accepted it; a round 3 was skipped on the coordinator's word, the limit being two rounds)

Round 1 of 2: NEEDS CHANGES (Opus read-only, high effort, at 920b59de). Round 2 and the resolution follow below the nine findings.

The reviewer found the reader, tenancy, escaping, the statement counts, the strict locals and the Review Focus pins 1, 2, 4 and 5 sound (251 targeted examples, 0 failures), and nine findings:

1. **Blocking.** A phone row showed a twin's price with no "English printing" label (`lot_row_summary` left the tag out, the cell that carries it is hidden on a phone): Story 4's misreading.
2. **Major (estimated).** "From 800px the column fits" was proven only for cells with no price; a tagged price is about 105px wider, so a 800 to about 840px container with a Location column probably scrolls sideways.
3. **Minor.** The evidence table below matched bare AC numbers and cited other specs' examples for some criteria.
4. **Minor.** The 800px example asserted no width; AC-2.8's fit rested on an uncited file.
5. **Minor, recorded not changed.** The twin statement loads the sets-by-numbers cross product as full `Catalog::Entry` rows (the shape spec decision 5 prescribes so the statement doesn't grow with an `OR` per lot); a row-value `IN (VALUES …)` lookup would load only the twins. No measurement exists of the cost on a large collection.
6. **Minor, not reachable today.** With two sources for a type, one unloaded source would hide the other's prices behind "haven't been loaded yet".
7. **Minor.** The MarketPrice preview and doc were stale after the 640 to 799px rule.
8. **Minor.** The specs index rows 038 and 085 don't say "Superseded by 101" (the distillation step writes it).
9. **Nit.** One area-doc line cited AC-2.5 for the band; it is AC-2.8.

Not reached by the reviewer: `bin/upgrade-smoke` (CI's image job owns it), system specs, a browser.

### Round 2 (Opus, high effort, read-only, at e4304ba2)

NEEDS CHANGES. Round 1's findings 1 (the phone line labels a twin's price, AC-4.9), 6 (loaded and notes states of both partials) and 9 (AC citation) are resolved; 3, 4 and 7 are resolved apart from nits. One **major** finding remains, and the brief's limit of two review rounds is used, so it went to the coordinator:

- **Major.** Round 1's finding 2 is only partly fixed. The 900px examples measure a plain row (no price paid, a 14 character name) at 796.6px minimum against an 805px container; the reviewer computed that a paid price of £12.00 (about +18px), a market price of $120.00 USD (about +16px) or a 20 character name (about +37px) push the same table past its container from 800px up, and that the docs' "widest row" and "still fits a container of 800px" claims are wrong. Not measured in a browser by the reviewer.
- **Minor.** The header comment of `_lot_cells.html.erb` still said a twin's price is not in the phone line; the AC-4.9 examples have no place, so "before the place" isn't asserted for a tagged price.
- **Nits.** Citations of AC-2.1, AC-3.6 (`currency_reads_spec.rb:9` and `:16`), AC-6.5 (`price_source_spec.rb:43`) and AC-7.1 fall short of their criterion; line 54 says version 0.3.2; only the 900px width example guards the new CSS (the 1024 and 1280 examples passed before it).

The reviewer's other checks (the reader, both partials in all four states, bulk mode, other tables, the design-system guard) held; 296 targeted examples passed.

### Resolution (2026-12-23)

- Round 2's major finding was fixed by option A, the coordinator's ruling under the maintainer's delegation (spec 0.3.4, AC-2.8): the Market column and the table's note are hidden for a container of 640 to 899px; commits 65af8fc9 and bbdbc9c6. Measured in headless Firefox, table width / container / min-content in px, for the worst realistic row (a 20-character name, a place, 12.00 paid, a Japanese foil priced through its English twin as $120.00 USD, tagged, in a GBP account):

| Frame (container) | Band to 799px | Band to 899px (final) |
|---|---|---|
| 800 (705) | 749.7 / 705 / 749.7, hidden | 749.7 / 705 / 749.7, hidden |
| 900 (805) | 859.5 / 805 / 859.5, shown, overflows | 805 / 805 / 749.7, hidden, fits |
| 994 (899) | 899 / 899 / 859.5, shown | 899 / 899 / 749.7, hidden, fits |
| 995 (900) | 900 / 900 / 859.5, shown | 900 / 900 / 859.5, shown, 40px to spare |
| 1024 (929) | 929 / 929 / 859.5 | 929 / 929 / 859.5, shown, fits |
| 1280 (1185) | 1185 / 1185 / 859.5 | 1185 / 1185 / 859.5, shown, fits |

- At the 800 frame the same row is 44.7px over its container even with the column hidden: the name and place columns under the issue 208 and spec 048 sizing. It predates this feature; the coordinator ruled it not fixed here, and it is GitHub issue #536.
- Finding 1 (the phone line labels a twin's price, AC-4.9, spec 0.3.3), 3, 4, 6, 7 and 9 are fixed (a1403162, 04a2e832, 393a4756, 31e18dc0, 65af8fc9, bbdbc9c6); the criterion table above was rebuilt from spec 101's own examples and corrected after round 2.
- Finding 5 (the twin statement loads the sets-by-numbers cross product as full entries) stays as spec decision 5 prescribes it; no cost is measured. A row-value `IN (VALUES …)` lookup is the alternative if a large table render is ever slow.
- Finding 8 (the index rows of specs 038 and 085 naming spec 101 as superseding) is written by the distillation step.
- Not done by the reviewers: `bin/upgrade-smoke` (the image job of CI proves the upgrade; its result is recorded when the pull request's CI has run), AC-7.2's README clause is a document criterion verified by reading, not by RSpec (`.claude/rules/testing.md`).
- Final evidence on the branch: `bin/ci fast` exit 0 (four workers, 1338, 1260, 1351 and 1237 examples, 0 failures); `bin/rspec spec/system/market_price_spec.rb` 13 examples, the table and card page system files 49 examples, 0 failures; `bin/ci checks` passed.

### Distillation (distill-feature, 2026-12-23)

The area docs were written with the feature (task T11) and checked against the code in both review rounds: `prices.md` (the reader, the display rules, the two contract members, the currency rules, the twin rule, the statements and constants), `collection-and-lots.md` (the Market column, its tag, the phone line, the hidden band of 640 to 899px) and `catalog-core.md` (the card page's price block, `CardPrices`, the twin's index), each with its Sources entry and a Distillation log row whose pull request is still "spec 101's pull request"; the design system's README lists `MarketPrice` and `CLAUDE.md`'s status paragraph points to `prices.md`. The index row of spec 101 now reads Frozen, plan "retirement owed", and the rows of specs 038, 085 and 089 name 101 under "Superseded by". No ADR was proposed: the decisions are the spec's and the area docs carry the rules. The plan is retired after the pull request merges (`distill-feature` state 1).

### CI result of the first push (2026-12-23)

Shard 3 of the first CI run failed one example, `market_price_spec.rb` "hides the Market column and fits a 994px frame": on CI's Linux Firefox the frame-to-container offset is a little smaller than on the Mac that took the measurements above, so a 994px frame had a container of 900px or more and showed the column. The 899px edge can't be asserted to the pixel across platforms; the hidden-side example now uses a 980px frame, well inside the band (the shown side at 995, 1024 and 1280px is unaffected, a smaller offset only widens the container).
