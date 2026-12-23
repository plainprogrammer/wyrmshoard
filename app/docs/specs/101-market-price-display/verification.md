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

Collection table, light, 390 px: look at the price in the line under the name ("... · EN · $1.42", "... · JA · $3.10"), no Market header, no tag in the phone line, and the note under the table. Factory data, placeholder printings.

![Collection table, dark, 390 px](screenshots/table-dark-390.png)

Collection table, dark, 390 px: look at the same lines and note in the dark theme. Factory data, placeholder printings.

What the first look at these shots found: the source's name ("Scryfall") in the source line and in the table's note drew in the browser's default link colour (blue on light, cyan on dark), not the brand colour. Fixed with a rule in the "Market price (spec 101)" block of `additions.css` and a sentence in `docs/design-system/components/MarketPrice.md`; the shots above are taken after it, and `spec/system/market_price_spec.rb` checks the colour in both themes (it failed with the default blue before the rule).

## System specs

- `bin/rspec spec/system/market_price_spec.rb`: 6 examples, 0 failures (the card page in light and dark at wide and phone widths; the table's Market column wide and the price in the name line on a 390 frame; a visitor of an open catalog; contrast of the price text, the finish label and the muted source line, and the brand-coloured source link, in both themes; no sideways scroll at 360 px on the card page and the table).
- Proof that the narrow and contrast assertions can fail: with `.c-price__source` coloured `var(--line)` and `.c-price__amount { min-width:500px }` the file went red (the contrast example, the card page's 390 px example and its 360 px example); the CSS was reverted and the file went green.
- First run of `bin/rspec spec/system/collection_table_spec.rb spec/system/collection_row_place_spec.rb spec/system/collection_table_fit_spec.rb spec/system/card_page_spec.rb`: 46 examples, 11 failures, all the wide table's fit with the new Market column in containers of 640 to 800 px (a table of 668.9 px in a 640.5 px container at a 735 px frame; 736.0 against 705.5 at 800 px). The column needs about 90 px the other columns cannot give in that band, so it and the note under the table are now hidden for a `collection` container of 640 to 799 px (`c-table__market`, one container query in the "Market price (spec 101)" block); below 640 px the price is in the phone line and from 800 px the column shows. The fit failures are resolved: see the final runs below.
- `bin/rspec spec/system/market_price_spec.rb` gained an example for the band (an 800 px frame hides the Market header, cells and note and fits; a 900 px frame shows them); it failed with the rule's declaration neutralised and passes with it.

Final runs, after the fix: `bin/rspec spec/system/market_price_spec.rb` 7 examples, 0 failures; `bin/rspec spec/system/collection_table_spec.rb spec/system/collection_row_place_spec.rb spec/system/collection_table_fit_spec.rb spec/system/card_page_spec.rb` 46 examples, 0 failures; `bin/rspec spec/system/collection_views_spec.rb spec/system/narrow_pages_spec.rb spec/system/narrow_bulk_pages_spec.rb spec/system/bulk_mode_spec.rb spec/system/collection_spec.rb` 19 examples, 0 failures; `bin/rspec spec/design_system_files_spec.rb spec/requests/collection_prices_spec.rb` 33 examples, 0 failures (the request spec's class list for the header and cells gained `c-table__market`).
