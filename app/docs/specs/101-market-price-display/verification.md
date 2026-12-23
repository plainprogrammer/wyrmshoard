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

What the first look at these shots found: the source's name ("Scryfall") in the source line and in the table's note drew in the browser's default link colour (blue on light, cyan on dark), not the brand colour. Fixed with a rule in the "Market price (spec 101)" block of `additions.css` and a sentence in `docs/design-system/components/MarketPrice.md`; the shots above are taken after it, and `spec/system/market_price_spec.rb` checks the colour in both themes (it failed with the default blue before the rule).

## System specs

- `bin/rspec spec/system/market_price_spec.rb`: 6 examples, 0 failures (the card page in light and dark at wide and phone widths; the table's Market column wide and the price in the name line on a 390 frame; a visitor of an open catalog; contrast of the price text, the finish label and the muted source line, and the brand-coloured source link, in both themes; no sideways scroll at 360 px on the card page and the table).
- Proof that the narrow and contrast assertions can fail: with `.c-price__source` coloured `var(--line)` and `.c-price__amount { min-width:500px }` the file went red (the contrast example, the card page's 390 px example and its 360 px example); the CSS was reverted and the file went green.
- First run of `bin/rspec spec/system/collection_table_spec.rb spec/system/collection_row_place_spec.rb spec/system/collection_table_fit_spec.rb spec/system/card_page_spec.rb`: 46 examples, 11 failures, all the wide table's fit with the new Market column in containers of 640 to 800 px (a table of 668.9 px in a 640.5 px container at a 735 px frame; 736.0 against 705.5 at 800 px). The column needs about 90 px the other columns cannot give in that band, so it and the note under the table are now hidden for a `collection` container of 640 to 799 px (`c-table__market`, one container query in the "Market price (spec 101)" block); below 640 px the price is in the phone line and from 800 px the column shows. The fit failures are resolved: see the final runs below.
- `bin/rspec spec/system/market_price_spec.rb` gained an example for the band (an 800 px frame hides the Market header, cells and note and fits; a 900 px frame shows them); it failed with the rule's declaration neutralised and passes with it.

Final runs, after the fix: `bin/rspec spec/system/market_price_spec.rb` 7 examples, 0 failures; `bin/rspec spec/system/collection_table_spec.rb spec/system/collection_row_place_spec.rb spec/system/collection_table_fit_spec.rb spec/system/card_page_spec.rb` 46 examples, 0 failures; `bin/rspec spec/system/collection_views_spec.rb spec/system/narrow_pages_spec.rb spec/system/narrow_bulk_pages_spec.rb spec/system/bulk_mode_spec.rb spec/system/collection_spec.rb` 19 examples, 0 failures; `bin/rspec spec/design_system_files_spec.rb spec/requests/collection_prices_spec.rb` 33 examples, 0 failures (the request spec's class list for the header and cells gained `c-table__market`).

## Acceptance criteria and their evidence

Every criterion of spec 101 (version 0.3.2) and the spec file whose examples prove it, found by the criterion's tag in the example or, where marked, by the behaviour it names. AC-7.1 is also the eight screenshots above; AC-7.2 is the design-system guard (`design_system_files_spec.rb`) plus a reading of `MarketPrice.md`, its preview and the README entry (AC-7.2's README clause is a document criterion, verified by reading, not by RSpec: `.claude/rules/testing.md`).

| Criterion | Evidence |
|-----------|----------|
| AC-1.1 | `models/prices/sources_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.2 | `models/prices/sources_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.3 | `models/prices_spec.rb`, `price_display_guard_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.4 | `models/prices/sources_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.5 | `models/prices/sources_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.6 | `models/prices_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-1.7 | `requests/catalog/card_page_prices_spec.rb` |
| AC-1.8 | `requests/catalog/card_page_prices_spec.rb`, `requests/query_counts_spec.rb` |
| AC-2.1 | `requests/collection_prices_spec.rb` |
| AC-2.2 | `requests/collection_prices_spec.rb` |
| AC-2.3 | `requests/collection_prices_spec.rb` |
| AC-2.4 | `requests/collection_prices_spec.rb`, `system/market_price_spec.rb` |
| AC-2.5 | `requests/collection_prices_spec.rb` |
| AC-2.6 | `requests/collection_prices_spec.rb` |
| AC-2.7 | `requests/collection_prices_spec.rb` |
| AC-2.8 | `system/market_price_spec.rb` (by behaviour; the example names no AC) |
| AC-3.1 | `requests/catalog/card_page_prices_spec.rb`, `requests/collection_prices_spec.rb` |
| AC-3.2 | `design_system_files_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-3.3 | `requests/catalog/card_page_prices_spec.rb`, `requests/query_counts_spec.rb` |
| AC-3.4 | `requests/collection_prices_spec.rb` |
| AC-3.5 | `requests/catalog/card_page_prices_spec.rb` |
| AC-3.6 | `price_display_guard_spec.rb` |
| AC-3.7 | `lib/wyrms_hoard/currency_names_spec.rb` (by behaviour; the example names no AC) |
| AC-4.1 | `models/price_refresh_run_spec.rb`, `models/prices/reader_twin_spec.rb`, `price_source_core_spec.rb`, `requests/catalog/card_page_prices_spec.rb` |
| AC-4.2 | `models/price_refresh_run_spec.rb`, `requests/collection_prices_spec.rb` |
| AC-4.3 | `design_system_files_spec.rb` |
| AC-4.4 | `models/prices/reader_twin_spec.rb` (by behaviour; the example names no AC) |
| AC-4.5 | `requests/catalog/card_page_prices_spec.rb` |
| AC-4.6 | `models/prices/reader_twin_spec.rb` (by behaviour; the example names no AC) |
| AC-4.7 | `models/prices/reader_twin_spec.rb`, `models/prices/sources_spec.rb` (by behaviour; the example names no AC) |
| AC-4.8 | `models/prices/reader_twin_spec.rb` |
| AC-5.1 | `models/prices/reader_spec.rb` (by behaviour; the example names no AC) |
| AC-5.2 | `requests/collection_prices_spec.rb` |
| AC-5.3 | `requests/catalog/card_page_prices_spec.rb`, `requests/collection_prices_spec.rb`, `requests/query_counts_spec.rb` |
| AC-5.4 | `requests/query_counts_spec.rb` |
| AC-5.5 | `requests/catalog/card_page_prices_spec.rb` |
| AC-5.6 | `models/prices/reader_spec.rb` (by behaviour; the example names no AC) |
| AC-5.7 | `design_system_files_spec.rb` |
| AC-5.8 | `requests/catalog/card_page_prices_spec.rb`, `requests/collection_prices_spec.rb` |
| AC-5.10 | `models/prices/reader_spec.rb` (by behaviour; the example names no AC) |
| AC-5.11 | `requests/collection_prices_spec.rb` |
| AC-5.9 | `models/prices/reader_spec.rb` (by behaviour; the example names no AC) |
| AC-6.1 | `price_display_guard_spec.rb`, `requests/query_counts_spec.rb` |
| AC-6.2 | `design_system_files_spec.rb`, `price_display_guard_spec.rb` |
| AC-6.3 | `requests/collection_prices_spec.rb`, `requests/query_counts_spec.rb` |
| AC-6.4 | `price_display_guard_spec.rb` |
| AC-6.5 | `models/mtg/scryfall/price_quotes_labels_spec.rb`, `models/prices/sources_spec.rb` |
| AC-6.6 | `price_display_guard_spec.rb` (by behaviour; the example names no AC) |
| AC-6.7 | `design_system_files_spec.rb`, `migrations/catalog_entries_twin_index_spec.rb`, `models/prices/reader_twin_spec.rb`, `price_display_guard_spec.rb` |
| AC-6.8 | `requests/collection_prices_spec.rb` |
| AC-7.1 | `system/market_price_spec.rb` |
| AC-7.2 | `design_system_files_spec.rb` |

## Implementation review

NEEDS CHANGES (round 1 of 2, Opus 5.x read-only, high effort, at 920b59de; the fix and round 2 follow below)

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
