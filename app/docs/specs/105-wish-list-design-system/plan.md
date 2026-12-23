# Implementation Plan: Design System: the Wish List

**Goal:** Draw the wish list in the design system (four documents, eleven previews, two CSS blocks, their guards and a browser proof) before #489 builds any view, with the app itself unchanged.
**Spec:** docs/specs/105-wish-list-design-system/spec.md (v0.3.1, approved at Gate A 2026-12-23; 0.3.1 is the status-line rule found by the plan review)
**Decisions:** none (spec decision 13: no ADR)
**Created:** 2026-12-23

Area doc touched: the design system (`docs/design-system/README.md` and its component documents), which is the area's doc; there is no `docs/architecture/` doc for it. Supersessions are in the spec's Supersedes section and the specs index (done in the spec's commit); nothing of a frozen spec is edited.

## Global Constraints

- The app does not change: no edit under `app/views`, `app/helpers`, `app/controllers`, `app/models`, `app/javascript`, `config`, `db` or `lib` (AC-4.6). All paths below are relative to `app/` (the folder the session runs in).
- Tokens and `c-*` classes only: no colour literal, no px spacing outside the scale, no font but a token's (every `font` or `font-family` declaration is `var(--font-…)` or `inherit`); no `!important`; `box-sizing: border-box` on every rule that sets a size; container queries answer the row's container (`@container collection`) at 640px, the app shell answers the viewport.
- Copy is sentence case, says "you", never "we", no emoji, no exclamation marks, exact numbers. Every sample is a Magic sample and the document says so. No capitalised "Collector" anywhere (the old-name check reads `spec/` and the stylesheets).
- The CSS blocks' headings are `/* ---------- Wish row (spec 105): … ---------- */` and `/* ---------- Header room for six links (spec 105): … ---------- */`; each is one block (no blank line followed by a `/* -` sub-heading inside it); their comments never write "spec 019", "spec 021", "spec 023" or "spec 087"; both sit before the "Reduced motion, app-wide (spec 080)" block, which stays last; the header block directly after the five-link block.
- Previews link `preview-fonts.css`, `tokens.css`, `components.css`, `additions.css` in that order and honour `?theme=dark`; a screen has `Name.html` and `NamePhone.html` with the same markup.
- Documents are verified by reading, recorded in `verification.md` (created in T4, appended by T5 to T8); RSpec never reads prose (`.claude/rules/testing.md`).
- Tests: targeted `bin/rspec <files>`, one test run at a time in this worktree. The seven-file targeted list under "Expected end state" is exempt from the slot rule (the coordinator allowed targeted runs); no full `bin/ci`, `bin/ci rspec`, other `spec/system` run of more than a few files, and no `git push` (the pre-push hook runs the full `bin/ci`) without a slot from the coordinator. `bin/ci checks` and `bin/ci fast` need none.
- Commits: `<type>(105): <message>`, one per task, each ending `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`; write the message to a file and `git commit -F`; one git operation per shell call.
- Expected end state: `bin/rspec spec/design_system_files_spec.rb spec/design_system_tokens_spec.rb spec/system/design_system_wish_list_spec.rb spec/system/design_system_deck_rules_spec.rb spec/system/design_system_deck_components_spec.rb spec/system/design_system_scanner_components_spec.rb spec/system/app_bar_headers_spec.rb` green, and `bin/ci checks` fully green (main has the rubyzip fix; the branch has merged it).

## Review Focus

1. **Six links fit, five are unchanged.** Pinned in T2: test case "five links keep their padding and fit as before".
2. **A row holds its worst case.** A 141-character name and a 200-character note with no space at a 313px container. Pinned in T3: test case "a long name and note stay inside a 313px row".
3. **The thumbnail is never altered.** Pinned in T3: test case "the thumbnail is contained and unfiltered", and T0's guard "no rule of the wish block sets opacity, filter or mix-blend-mode".
4. **The status line is reached.** Its rule is outside `main`'s scope. Pinned in T3: test case "a 60-character location in the real status line stays inside at 313px" (with a control without the class).
5. **The app is untouched.** Pinned in T9: test case "the diff over the app's code folders is empty".

## Wave 0: Contracts

### Task T0: Failing guards for the two CSS blocks

**Implements:** FR-1 | **Satisfies:** AC-5.2
**Files:** Modify `spec/design_system_files_spec.rb`
**Interfaces:**
- Consumes: the file's existing `root` and the `additions`/`block` reading used by its other describes.
- Produces: `describe "the wish list's blocks (spec 105)"` with one nested `describe` per block (`"Wish row"`, `"Header room for six links"`), each with a `block` helper that fails if the heading is absent or occurs other than once (`additions.scan("<Name> (spec 105)").size == 1`), so the negative examples cannot pass on a missing block.

**Test cases:**
- `finds the block once under its heading` — Given additions.css, when searched for the heading, then it occurs once and the block is non-empty.
- `sits in its place` — Given additions.css, then the header block's heading follows the five-link block ("Header room for five links") with nothing between them but its own block, both are before the "Reduced motion, app-wide (spec 080)" block, and the wish block is before it too, which is still the file's last block.
- `keeps tokens only` — Given the block with comments stripped, then no `#hex`, `rgb(`, `hsl(`, quote or `!important`, and every `font` or `font-family` declaration contains `var(--font-` or is `font:inherit`.
- `sets border-box on every sized rule` — Given the block, then every rule with a width or height of a digit other than a bare 0 has `box-sizing: border-box` (the spec 080 guard's reading).
- `the wish block's rules never fade, filter or blend` — Given the wish block with comments stripped, then none sets `opacity`, `filter` or `mix-blend-mode`.
- `the block's comments cite none of the counted specs` — Given the block, then none contains "spec 019", "spec 021", "spec 023" or "spec 087".

**Depends on:** nothing
**Wave:** 0

```ruby
# spec/design_system_files_spec.rb, beside the spec 087 describe; `:aggregate_failures` on multi-expectation examples.
describe "the wish list's blocks (spec 105)" do
  let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }

  def block(name)
    expect(additions.scan("#{name} (spec 105)").size).to eq(1)
    additions[%r{/\* -+ #{Regexp.escape(name)} \(spec 105\).*?(?=\n\n/\* -|\z)}m]
  end

  { "Wish row" => "wish", "Header room for six links" => "header" }.each_key do |name|
    describe name do
      it "finds the block once under its heading", :aggregate_failures do
        expect(block(name)).to be_present
      end
      # sits in its place; keeps tokens only; border-box; the wish block never fades; comments cite none of the counted specs
    end
  end
end
```

Run `bin/rspec spec/design_system_files_spec.rb`: the new examples FAIL (no blocks yet), the rest pass. RuboCop must pass (`bin/rubocop spec/design_system_files_spec.rb`). As committed (`77643dbd`): the per-block examples are in one nested describe per block, and one placement example covers both blocks, so it stays red until T3. Commit: `test(105): add the wish list's CSS guards`.

## Wave 1: The probe and the header

### Task T1: Move the shared system-spec helpers into the probe

**Implements:** FR-3
**Files:** Modify `spec/support/design_system_probe.rb`, `spec/system/design_system_deck_rules_spec.rb`, `spec/system/design_system_deck_components_spec.rb`, `spec/system/design_system_scanner_components_spec.rb`
**Interfaces:**
- Consumes: `DesignSystemProbe#evaluate`.
- Produces, each with a YARD summary (`@param`, `@return`, the page change it makes; `spec/support` is judged by the comment ratchet): `DesignSystemProbe#add_nav_links(*names)`, `#header_fit → Hash` (key `"links"` and the others the deck rules spec reads), `#header_fits?(fit) → Boolean`, `#blank_host(classes: "c-main c-page")` (the scanner spec passes `classes: "c-main"`, which is what its own copy sets), `#wrap(width, html, container: "page") → String`, `#mono_family → String`. The local copies are deleted.

**Test cases:**
- `the three specs still pass unchanged` — Given the helpers moved, when `bin/rspec` runs the deck rules, deck components and scanner components specs, then every example passes as before.
- `the comment ratchet and YARD accept the support file` — Given the moved helpers with summaries, when `bin/ci checks` runs, then the steps "Docs: new and changed public code has a comment" and "YARD builds without warnings" pass.

**Depends on:** T0
**Wave:** 1

Commit: `refactor(105): share the design system probe's header and host helpers`.

### Task T2: The six-link header

**Implements:** FR-1, FR-3 | **Satisfies:** AC-4.2, AC-4.3
**Files:** Create `spec/system/design_system_wish_list_spec.rb`; Modify `app/assets/stylesheets/wyrms_hoard/additions.css` (the block "Header room for six links (spec 105)", directly after the five-link block), `spec/system/design_system_deck_rules_spec.rb` (the sixth-link example becomes a seventh-link one), `docs/design-system/components/AppHeader.md`, `docs/design-system/components/TextWordmark.md`
**Interfaces:**
- Consumes: `DesignSystemProbe#add_nav_links`, `#header_fit`, `#header_fits?`, `#blank_host`, `#wrap`; `NarrowFrame#open_in_narrow_frame`, `#within_narrow_frame`; `spec/system/app_bar_headers_spec.rb` for the visitor header.
- Produces: the rule `.c-appbar:has(.c-appbar__nav > :nth-child(6))` (link padding `var(--space-2)` from 640px; the mark stands in to *W*−1, the text from *W*); the measured *F*, *W* and the spare at 640px, in the block's comment and in `AppHeader.md`.

**Order of work (the existing five-link rule hides the wordmark from 640 to 761px for any nav of two or more links, so *F* cannot be read from the unchanged page):**
1. Write the red example "six links fit at 640px" (fails: the sixth link does not fit).
2. Write the padding step only (`:nth-child(6)` scope) and see it go green at 640.
3. Measure *F* in a throwaway example that is not committed: step the frame's width up from 762px (where the five-link rule has ended and no six-link swap rule exists yet; use a 1200px-high frame), assert `logo == { "wordmark" => true, "mark" => false }` at each width, and record the first width at which `header_fits?` is true as *F*; *W* = *F* + 25px (expected near 770, so above 762). Only if six links already fit at 762px, inject the wordmark with `!important` in the frame (throwaway, never in a stylesheet) and step from 640. Record the spare at 640px (the room beside the mark). If six links do not fit at 640px even with the step, STOP and ask the coordinator; if the spare at 640px is under about 4px, tell the coordinator before committing (text widths differ by about a pixel between this Mac and the Linux runner).
4. Write the swap rule (a media query `(min-width:640px) and (max-width:W-1)`, the same specificity as the five-link rule and later in source) with the figures in the comment.
5. Add the committed examples below.

**Test cases:**
- `six links fit at 640, 700, W-1, W, W+1 and 1280` — Given the live header with a sixth link cloned in, at each width in a narrow frame, then the links and the account menu share one line (left-to-right order, overlapping vertical extents), `header_fits?` is true, the mark shows up to *W*−1 and the wordmark from *W*.
- `five links keep their padding and fit as before` — Given the live five-link header at 640px and 1280px, then the computed `padding-left` and `padding-right` of `.c-appbar__nav a` are 12px (`--space-3`), `header_fits?` is true, and the existing 640/761/762 examples of the deck rules spec still pass.
- `six links take the tighter padding` — Given a sixth link cloned in, then the computed padding of `.c-appbar__nav a` is 8px (`--space-2`).
- `a seventh link does not fit at 640px` — Given the six-link header with one more link ("Trade binder"), at 640px, then `header_fit["links"]` is 7 and `header_fits?` is false (the measure can fail; replaces the deck rules spec's sixth-link example, spec 062 AC-4.2's guard).
- `a visitor's one-link header keeps the text wordmark from 640px` — Given the signed-out header (`spec/system/app_bar_headers_spec.rb` already proves this on the real page; it is run, not copied), then it passes unchanged.

**Depends on:** T1
**Wave:** 1

Commit the block and examples: `feat(105): room for six header links`. After it the header block's guard examples are green; the placement example and the Wish row's stay red until T3.

## Wave 2: The wish row's CSS

### Task T3: The wish row, the card page's line and `c-wishes`

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.3, AC-2.2, AC-2.3, AC-2.4, AC-3.3 (the 313px part), AC-5.2
**Files:** Modify `app/assets/stylesheets/wyrms_hoard/additions.css` (the block "Wish row (spec 105)", before "Reduced motion"), `spec/system/design_system_wish_list_spec.rb`
**Interfaces:**
- Consumes: `DesignSystemProbe#blank_host`, `#wrap`, `#computed`, `#token`, `#mono_family`, `#evaluate`; `NarrowFrame#open_in_narrow_frame`, `#within_narrow_frame`; `CoarsePointer#apply_coarse_rules(needs:)` (`spec/support/coarse_pointer.rb`); `NarrowFrame#open_in_viewport_frame(path, viewport:, ready:)` for a measured container width.
- Setup: `visit locations_path` then `blank_host(classes: "c-main c-page c-wishes")`; rows go in `wrap(width, html, container: "collection")`; controls use `blank_host` without `c-wishes`. The row is placed with grid lines or flex (the committed guard forbids quotes, so no `grid-template-areas` and no `content:"·"`). The coarse rule is written alone as `.c-wishes .c-pick .c-check` (`needs:` matches the selector text exactly, as `additions.css` writes the Decks one).
- Produces: the classes of the spec's FR-1 (`c-wishlist`, `c-wish`, `__image`, `__body`, `__name`, `__printing`, `__counts`, `__note`, `__prices`, `__market`, `__pay`, `__menu`, `__onlist`), the page class `c-wishes` (title and `c-confirm` heading wrap, `p.c-field__label` and `.c-field__value` margin and wrap, the Printing radios' 44px floor on a coarse pointer) and `body:has(.c-wishes) .c-status__message { overflow-wrap:anywhere; }`. The row's markup (spec decisions 3 and 4) is the markup the previews copy.

**Test cases:** (red first, with a control that fails without the rule, for the cases FR-3 names: the row at 313px, the `c-wishes` page rules and the status line; the others pass on existing `Menu`, `Form` and `Badge` rules and are recorded as such)
- `a row from 640px is one line, below it the prices drop under the body` — Given a wrapper of 640px and of 639px, when a row is added, then at 640 the thumbnail, body, prices and menu are left to right with overlapping vertical extents, and at 639 the prices block is below the body and the menu is at the top end.
- `a long name and note stay inside a 313px row` — Given a 313px wrapper, a 141-character name and a 200-character note with no space, then each part's `scrollWidth <= clientWidth` and the row's right edge holds every part.
- `the widest figures fit at 313px` — Given the Force of Will row of spec decision 4 (no tag), at 313px, then no part is clipped (`scrollWidth <= clientWidth`, right edge inside the row).
- `rows read whole at 313, 343, 639 and 640` — Given the Sol Ring row (tag and note), then no part is clipped at each width, and the tag's box is one line high and inside the row.
- `the thumbnail is contained and unfiltered` — Given an image of other proportions, then `object-fit` is `contain`, `opacity` 1, `filter` and `mix-blend-mode` none.
- `the no-image slot is a sunken 63:88 box` — Given a row with the empty slot, then its width is 56px, its height/width ratio is 88/63 within a pixel, and its background is `--surface-sunken`.
- `figures are mono outside a table` — Given the counts and prices, then `font-family` starts with `mono_family`.
- `text takes token colours and the focus ring shows` — Given the row, a link and the menu trigger focused with the keyboard (`send_keys(:tab)`, as the deck components spec does), then the name, the muted lines and the tag compute to `--ink`, `--ink-muted` and `--success`, and the focus outline is 2px of `--focus`, in light and dark.
- `the card page's line is muted and its link is a link` — Given `p.c-wish__onlist` with a link, then the paragraph is `--ink-muted`, its margins are `--space-2` above and `--space-4` below, and the link shows the focus ring.
- `a long title and a confirm heading wrap inside a c-wishes page` — Given a 141-character name in `.c-pagehead__title` and a `.c-confirm` heading under `main.c-wishes` at 313px, then neither scrolls sideways.
- `the read-only field and its label have no margin and wrap` — Given `p.c-field__label` and `.c-field__value` with a 60-character word under `.c-wishes`, then margin is 0 and nothing scrolls.
- `a 60-character location in the real status line stays inside at 313px` — Given the layout's own `div#status.c-status` (outside `main`) holding the `--action` message markup, and `main` carrying `c-wishes`, in `open_in_viewport_frame(..., viewport: 345)` (assert it returns 345 and that `box("#status .c-status__message")["width"]` is 313 ± 1), then it does not scroll sideways; the control without `c-wishes` does.
- `the Location select holds a 60-character option at 313px` — Given a `c-field` select with a 60-character option under `c-wishes`, then it does not scroll the page.
- `the Printing radios take the coarse floor` — Given `apply_coarse_rules(needs: [".c-wishes .c-pick .c-check"])`, then each radio's label is at least 44px high; the control without the class raises or measures less.
- `the Location select holds a 60-character option` is a recorded pass on `.c-field select { min-width:0; max-width:100% }` (`additions.css`), with no new rule.

**Depends on:** T2
**Wave:** 2

Red first (T0's wish-block guards and these fail), then green. Commit: `feat(105): the wish row's CSS`.

## Wave 3: The documents and previews

Each task writes documents and previews from the spec's decisions, with no test of prose. After each task the implementer serves `docs/design-system/previews` through a local static server rooted at `app/` (so `../../../app/assets/...` resolves and a 390px frame is same-origin), opens each new preview in headless Firefox at 1280px and in a 390px frame, in both themes, reads `scrollWidth <= clientWidth`, and fixes overflow before committing. The scripts are throwaway files in the session's scratchpad, not in the repository. The row markup is T3's.

### Task T4: `WishRow` and `WishlistPage`

**Implements:** FR-2 | **Satisfies:** AC-1.1, AC-2.1, AC-2.5, AC-3.1
**Files:** Create `docs/design-system/components/WishRow.md`, `WishlistPage.md`, `docs/design-system/previews/WishRow.html`, `previews/WishlistPage.html`, `previews/WishlistPagePhone.html`, `docs/specs/105-wish-list-design-system/verification.md`
**Interfaces:**
- Consumes: T3's classes; the `AppHeader`, `FilterBar`, `FilterSelect`, `Pager`, `EmptyState`, `StatusMessage`, `TableActions` and `Badge` markup.
- Produces: the eight sample rows of spec decision 4 (exact words), the menu ("Actions for …" names), the head ("Wishlist", "128 cards"), the filter and the visible "Sort", the full-list part with the `Pager`, the empty part (no bar), the no-match part, the interim forms (documents only); each document links its previews; `verification.md` starts with the header, the red/green evidence and measurements of T0 to T3 (*F*, *W*, the spare at 640px, the example counts), the readings for these criteria and the preview overflow readings.

**Test cases:** (read against the text, recorded in `verification.md`)
- `each sample row reads as the table says` — Given the preview, then every row's printing line, counts, market, you'd pay, tag and note match decision 4 and no empty line sits where one is absent.
- `the page's parts exist` — Given WishlistPage.html, then the head, the bar, eight rows, the Pager part, the empty part and the no-match part are present; WishlistPagePhone.html has identical markup (`cmp`).
- `the tag is a success badge with the words` — Given the rows, then the tag is `c-badge c-badge--success` with the check icon and "At or under your price" and no new class.
- `the menu trigger is named for its row` — Given the rows, then each trigger reads "Actions for <card>, <printing or any printing>, <finish or any finish>".

**Depends on:** T3
**Wave:** 3

Commit: `docs(105): the wish row and the Wishlist page`.

### Task T5: `AddToWishlist` and `GotIt`

**Implements:** FR-2 | **Satisfies:** AC-1.1, AC-3.2, AC-3.3
**Files:** Create `docs/design-system/components/AddToWishlist.md`, `GotIt.md`, `previews/AddToWishlist.html`, `AddToWishlistPhone.html`, `GotIt.html`, `GotItPhone.html`; Modify `docs/specs/105-wish-list-design-system/verification.md`
**Interfaces:**
- Consumes: `Form`, `ChoicePage`, `AddToDeck`, `AddProxy`, `ConfirmPage`, `StatusMessage`, `StatusAction` markup; the `c-wishes` page class.
- Produces: the add form (decision 8), its four refusals, the Edit form and the Remove confirmation (decision 16), the Got it chooser, form and refusal, and the result line with Undo in its two wordings (decision 15); each document links its previews.

**Test cases:** (read, recorded)
- `the five fields are in spec 094's order with their hints` — Given AddToWishlist.html, then Printing (two radios, "Any printing" chosen), Finish ("Any finish" chosen), Quantity 1, Price you'd pay, Note appear in that order, with decision 8's hints.
- `the refusals read as the spec words them` — Given the refusal part, then the four sentences match decision 8 and each sits under its field with `aria-describedby`.
- `Edit and Remove are drawn` — Given the preview, then the Edit form (heading, "Save", Cancel) and the Remove confirmation (sentence, danger button, Cancel) are present.
- `Got it covers the wish shapes` — Given GotIt.html, then it shows the chooser (no name field, Set select and Pager kept), a form with read-only printing and finish, a form with a Finish select, "Enter a number from 1 to N." and both one-sentence result lines with Undo.

**Depends on:** T3, T4
**Wave:** 3

Commit: `docs(105): the add form, Edit, Remove and Got it`.

### Task T6: Navigation and the card page

**Implements:** FR-2 | **Satisfies:** AC-3.4, AC-4.1, AC-4.4, AC-4.5
**Files:** Create `previews/MorePage.html`; Modify `previews/AppHeader.html`, `previews/ItemPage.html`, `previews/ItemPagePhone.html`, `docs/design-system/components/MorePage.md`, `TabBar.md`, `ItemPage.md`, `ItemPagePhone.md`, `docs/specs/105-wish-list-design-system/verification.md` (`AppHeader.md` and `TextWordmark.md` were done in T2)
**Interfaces:**
- Consumes: T2's measured *F*, *W*; T3's `c-wish__onlist`.
- Produces: the six-link header with Wishlist after Locations and a second header with Wishlist current; the More list (Locations, Wishlist, Currency, …) at phone width; the line "On your wishlist: want 2" between the card head and the stats in both `ItemPage` files, which stay byte-identical.

**Test cases:** (read, recorded; `cmp`)
- `the header reads in order` — Given AppHeader.html at 1280px, then Collection, Decks, Search, Scan, Locations, Wishlist, and a second header marks Wishlist current (2px `brand` underline, `ink` text).
- `More lists Wishlist after Locations` — Given MorePage.html in `open_in_viewport_frame(…, viewport: 345)` (313px of container), then Locations, Wishlist, Currency in that order and no sideways scroll.
- `the card page's line` — Given both ItemPage files, then the line reads "On your wishlist: want 2", its link text is "your wishlist", and it sits between the head and `c-stats`.
- `the two ItemPage previews are identical` — `cmp previews/ItemPage.html previews/ItemPagePhone.html` reports no difference (spec 060 AC-7.4).
- `TabBar keeps five tabs` — Given TabBar.html and TabBar.md, then five tabs, and the text says Wishlist starts in More.

**Depends on:** T2, T3, T4
**Wave:** 3

Commit: `docs(105): Wishlist in the navigation and on the card page`.

## Wave 4: The other documents

### Task T7: The README and the remaining document lines

**Implements:** FR-2 | **Satisfies:** AC-1.2
**Files:** Modify `docs/design-system/components/Badge.md`, `UnownedTile.md`, `ImageFit.md`, `TableActions.md`, `FilterSelect.md`, `StatusAction.md`, `Pager.md`, `EmptyState.md`, `docs/design-system/README.md`, `docs/specs/105-wish-list-design-system/verification.md`
**Interfaces:**
- Consumes: T4 to T6's documents.
- Produces: the README's Navigation text (the order with Wishlist; the band sentence for six links; "Wishlist is planned" replaced), Components (the four new), "App additions (spec 105, in `wyrms_hoard/additions.css`)" naming the classes and the page class, Iconography (the bookmark); `Badge.md`'s longer-label exception; `UnownedTile.md`'s closing line rewritten (decision 2); one line each in the others (decisions 6, 7, 15).

**Test cases:** (read, recorded)
- `no stale line remains` — Given the design-system documents, when grepped for "Wishlist is planned" and "A wishlist or set checklist built later uses this pattern", then neither is found.
- `each document the spec lists has its line` — Given the Files table's document rows, then each changed document has the line the decisions it names call for.

**Depends on:** T4, T5, T6
**Wave:** 4

Commit: `docs(105): README, Badge, UnownedTile and the other design-system lines`.

## Wave 5: Evidence

### Task T8: Screenshots and the verification readings

**Implements:** FR-2, FR-3 | **Satisfies:** AC-5.1, AC-1.3
**Files:** Modify `docs/specs/105-wish-list-design-system/verification.md`; Create `docs/specs/105-wish-list-design-system/screenshots/*.png`
**Interfaces:**
- Consumes: every preview.
- Produces: the screenshots of AC-5.1 by file, width and theme, named `<Preview>-<width>-<theme>.png` (headless Firefox through the local static server; 390px through a same-origin frame; a 0.6s pause after a theme switch; `data-theme` set for light too), the verdict of every reading criterion with its evidence, the measurements (*F*, *W*, the spare at 640px, a row at 313px), the browser spec's example counts.

**Test cases:** (read, recorded)
- `a screenshot exists for every file, width and theme AC-5.1 lists` — Given the screenshots folder, then each is present.
- `each reading criterion has a verdict` — Given the document, then AC-1.1, 1.2, 1.3, 2.1, 2.5, 3.1 to 3.4, 4.1, 4.4 to 4.6 and 5.1 each have a verdict with its evidence.

**Depends on:** T7
**Wave:** 5

Commit: `docs(105): verification and screenshots`.

## Wave 6: Integration Verification

### Task T9: The whole, the review and the pull request

**Implements:** All FRs | **Satisfies:** All ACs
**Files:** Modify `docs/specs/105-wish-list-design-system/verification.md` (the `## Implementation review`), `docs/specs/README.md` (the row's status words, if distill-feature changes them), what `session-wrap` and `distill-feature` write (`.claude/memory/`, `docs/lessons/`), and any file a review finding names
**Interfaces:**
- Consumes: every earlier task's commit.
- Produces: the review verdict, the merged `origin/main`, the session-wrap and distillation commits, the draft pull request.
**Depends on:** All earlier waves
**Wave:** 6

**Test cases:**
- `the diff over the app's code folders is empty` — Given `git fetch origin` and then `git diff $(git merge-base HEAD origin/main) -- app/views app/helpers app/controllers app/models app/javascript config db lib` run from `app/` exactly as written (not `app/app/views`, which matches nothing), then it is empty; and the control `git diff --stat <base> -- app/assets spec docs` is not.
- `the targeted suite and the checks are green` — Given the expected end state of Global Constraints, then the targeted `bin/rspec` passes and `bin/ci checks` is fully green.

**Steps:**
1. Run the targeted suite and `bin/ci checks`; check every acceptance criterion against evidence.
2. Dispatch the read-only Opus implementation review (`sdd-review` Mode B, `effort: high`); record it under `## Implementation review` with the verdict on its first line (`distill-feature` reads that heading). Fix its findings and, if it asks, re-review once (two rounds at most; then ask the coordinator).
3. `git fetch origin`, merge `origin/main`, resolve any conflict in `additions.css` or the specs index, rerun the targeted suite and `bin/ci checks`.
4. Run `sdd-superpowers:session-wrap`, then `distill-feature`; commit each.
5. Ask the coordinator for a slot (the push runs the full `bin/ci` through the pre-push hook), push, open the draft PR (`gh pr create --draft --body-file`, "Closes #488", screenshots through `blob/<sha>?raw=true`, ending with the Claude Code line), wait for CI, then `gh pr ready` and `gh pr edit --add-assignee @me`; send "slot released" with the SHA and result.
6. The maintainer's visual review of the screenshots is the maintainer's, through the PR. `worker_done` reports: the PR URL, the commit range and head SHA, test counts and the CI run, the review verdict and rounds, *F*, *W* and the spare, deviations from the plan, and what is owed (the visual review; spec 094 decisions 7 to 10 unruled).

Final commit if anything remains: `docs(105): complete the wish list design system`.
