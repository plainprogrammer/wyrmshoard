# Implementation Plan: Design System: the Wish List

**Goal:** Draw the wish list in the design system (four documents, eleven previews, two CSS blocks, their guards and a browser proof) before #489 builds any view, with the app itself unchanged.
**Spec:** docs/specs/105-wish-list-design-system/spec.md (v0.3.0, approved at Gate A 2026-12-23)
**Decisions:** none (spec decision 13: no ADR)
**Created:** 2026-12-23

Area doc touched: the design system (`docs/design-system/README.md` and its component documents), which is the area's doc; there is no `docs/architecture/` doc for it. Supersessions are in the spec's Supersedes section and the specs index (done in the spec's commit); nothing of a frozen spec is edited.

## Global Constraints

- The app does not change: no edit under `app/views`, `app/helpers`, `app/controllers`, `app/models`, `app/javascript`, `config`, `db` or `lib` (AC-4.6). All paths below are relative to `app/`.
- Tokens and `c-*` classes only: no colour literal, no px spacing outside the scale, no font but a token's; no `!important`; `box-sizing: border-box` on every rule that sets a size; container queries answer the row's container (`@container collection`) at 640px, the app shell answers the viewport.
- Copy is sentence case, says "you", never "we", no emoji, no exclamation marks, exact numbers. Every sample is a Magic sample and the document says so.
- The CSS blocks' headings are `/* ---------- Wish row (spec 105): … ---------- */` and `/* ---------- Header room for six links (spec 105): … ---------- */`; their comments never write "spec 019", "spec 021", "spec 023" or "spec 087"; both sit before the "Reduced motion, app-wide (spec 080)" block, which stays last; the header block directly after the five-link block.
- Previews link `preview-fonts.css`, `tokens.css`, `components.css`, `additions.css` in that order and honour `?theme=dark`; a screen has `Name.html` and `NamePhone.html` with the same markup.
- Documents are verified by reading, recorded in `verification.md`; RSpec never reads prose (`.claude/rules/testing.md`).
- Tests: `bin/rspec <file>` targeted, one test run at a time in this worktree; no full `bin/ci`, `bin/ci rspec`, or `spec/system` run of more than a few files, and no `git push`, without a slot from the coordinator. `bin/ci checks` and `bin/ci fast` need none. Commit: `<type>(105): <message>`, one per task, each ending `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Expected suite result at the end: `bin/rspec spec/design_system_files_spec.rb spec/design_system_tokens_spec.rb spec/system/design_system_wish_list_spec.rb spec/system/design_system_deck_rules_spec.rb spec/system/design_system_deck_components_spec.rb` all green; `bin/ci checks` green apart from the rubyzip advisory that PR #531 fixes on main.

## Review Focus

1. **Six links fit, five are unchanged.** The scoped rule must make six links fit from 640px and leave five-link and visitor headers as they are. Pinned in T2: test case "the five-link header measures as before".
2. **A row holds its worst case.** A 141-character name and a 200-character note with no space at a 313px container. Pinned in T3: test case "a long name and note stay inside a 313px row".
3. **The thumbnail is never altered.** Whole, full opacity, no filter or blend. Pinned in T3: test case "the thumbnail is contained and unfiltered" and T0's guard "no rule of the wish block sets opacity, filter or mix-blend-mode".
4. **Existing guards keep counting.** The spec 019, 021, 023 and 087 guards read their numbers once in the file. Pinned in T0: test case "the block's comments cite none of those specs".
5. **The app is untouched.** Pinned in T9: test case "the diff over the app's code folders is empty".

## Wave 0: Contracts and Stubs

### Task T0: Failing guards and the browser spec's frame

**Implements:** FR-1, FR-3 | **Satisfies:** AC-5.2
**Files:** Modify `spec/design_system_files_spec.rb`; Create `spec/system/design_system_wish_list_spec.rb`
**Interfaces:**
- Consumes: nothing.
- Produces: in the guard spec, `describe "the wish list's blocks (spec 105)"`; in the system spec, `RSpec.describe "Design system: the wish list", type: :system` including `DesignSystemProbe`, with `before` signing in and visiting `locations_path`, and the helper calls `blank_host`, `wrap(width, html, container:)` that T1 moves into `DesignSystemProbe`.

**Test cases:**
- `finds each block once under its heading, in its place` — Given additions.css, when read, then `Wish row (spec 105)` and `Header room for six links (spec 105)` each match once by heading; the header block's index is greater than the five-link block's and both are less than the reduced-motion block's, which is last.
- `keeps tokens only in both blocks` — Given each block with comments stripped, then no `#hex`, `rgb(`, `hsl(`, quote, `font-family` or `!important`, and every font declaration is a `var(--font-` or `inherit`.
- `sets border-box on every sized rule` — Given the two blocks, then every rule with a width or height of a digit other than a bare 0 has `box-sizing: border-box` (the spec 080 guard's reading).
- `no rule of the wish block sets opacity, filter or mix-blend-mode` — Given the wish block with comments stripped, then none.
- `the block's comments cite none of the counted specs` — Given the two blocks, then none contains "spec 019", "spec 021", "spec 023" or "spec 087".

**Depends on:** nothing
**Wave:** 0

```ruby
# spec/design_system_files_spec.rb, a new describe beside the spec 087 one; the same additions/block helpers.
describe "the wish list's blocks (spec 105)" do
  let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
  def block(name) = additions[%r{/\* -+ #{Regexp.escape(name)} \(spec 105\).*?(?=\n\n/\* -|\z)}m]
  it "finds each block once under its heading, in its place" do
    expect(block("Wish row")).to be_present
    expect(block("Header room for six links")).to be_present
    # order: five-link block < six-link block < wish block < reduced motion (last)
  end
end
```

Run `bin/rspec spec/design_system_files_spec.rb` and confirm the new examples FAIL (no blocks yet) and the rest pass. Commit: `test(105): add the wish list's guards`.

## Wave 1: The probe and the header

### Task T1: Move the shared system-spec helpers into `DesignSystemProbe`

**Implements:** FR-3
**Files:** Modify `spec/support/design_system_probe.rb`, `spec/system/design_system_deck_rules_spec.rb`, `spec/system/design_system_deck_components_spec.rb` and every other spec that copies `blank_host` or `wrap` (find them with `grep -rn "def blank_host\|def wrap" spec`)
**Interfaces:**
- Consumes: `DesignSystemProbe#evaluate`.
- Produces, each with a YARD summary (`@param`, `@return`, what it adds to the page): `DesignSystemProbe#add_nav_links(*names)`, `#header_fit → Hash` (keys `"links"` and the others the deck rules spec reads), `#header_fits?(fit) → Boolean`, `#blank_host`, `#wrap(width, html, container: "page") → String`.

**Test cases:**
- `the deck specs still pass unchanged` — Given the helpers moved, when `bin/rspec spec/system/design_system_deck_rules_spec.rb spec/system/design_system_deck_components_spec.rb` runs, then every example passes as before.
- `reports a header with a seventh link as not fitting at 640px` — Given the live five-link header at 640px, when six links are added and then a seventh ("Wishlist" is the sixth, so one more name), then `header_fit["links"]` is 7 and `header_fits?` is false; the old "sixth link does not fit" example is replaced by this one (spec 062 AC-4.2's guard, superseded by spec 105 decision 10). It is written to pass only after T2, so it is committed in T2, not here.

**Implements:** FR-3 | **Satisfies:** AC-4.3
**Depends on:** T0
**Wave:** 1

Commit: `refactor(105): share the design system probe's header and host helpers`.

### Task T2: The six-link header

**Implements:** FR-1, FR-3 | **Satisfies:** AC-4.2, AC-4.3
**Files:** Modify `app/assets/stylesheets/wyrms_hoard/additions.css` (the block "Header room for six links (spec 105)", directly after the five-link block), `spec/system/design_system_wish_list_spec.rb`, `spec/system/design_system_deck_rules_spec.rb` (sixth-link example becomes seventh-link), `docs/design-system/components/AppHeader.md`, `docs/design-system/components/TextWordmark.md`
**Interfaces:**
- Consumes: `DesignSystemProbe#add_nav_links`, `#header_fit`, `#header_fits?`, `#open_in_narrow_frame`.
- Produces: the rule `.c-appbar:has(.c-appbar__nav > :nth-child(6))` (link padding `var(--space-2)`; mark stands in to *W*−1, text from *W*); the measured *F*, *W* and the spare at 640px, written in the block's comment and in `AppHeader.md`.

**Test cases:**
- `measures F` — Given a six-link header, when widths are stepped from 640px, then the first width at which six links fit beside the text wordmark (with the padding step) is recorded as *F*, and *W* = *F* + 25px. (A measurement; its output goes into the CSS comment. If six links do not fit at 640px even with the step, STOP and ask the coordinator.)
- `six links fit at 640, 700, W-1, W, W+1 and 1280` — Given the live header with a sixth link cloned in, when measured at each width, then the links and the account menu share one line, nothing overflows or overlaps, the mark shows up to *W*−1 and the text wordmark from *W*.
- `the five-link header measures as before` — Given the live five-link header, when measured at 640px and 1280px, then it fits as the existing deck rules examples expect (the new rule is inert).
- `a seventh link does not fit at 640px` — Given the six-link header with one more link, at 640px, then `header_fits?` is false (the measure can fail).
- `a visitor's one-link header keeps the text wordmark from 640px` — Given the visitor header partial's markup, when measured at 640px, then the wordmark shows (spec 092 AC-6.3 still holds).

**Depends on:** T1
**Wave:** 1 (after T1; same wave only because the plan runs sequentially)

Red first: the six-link example fails before the rule. Commit: `feat(105): room for six header links`.

## Wave 2: The wish row's CSS

### Task T3: The wish row, the card page's line and `c-wishes`

**Implements:** FR-1, FR-3 | **Satisfies:** AC-1.3, AC-2.2, AC-2.3, AC-2.4, AC-3.3 (the 313px part), AC-5.2
**Files:** Modify `app/assets/stylesheets/wyrms_hoard/additions.css` (the block "Wish row (spec 105)", before "Reduced motion"), `spec/system/design_system_wish_list_spec.rb`
**Interfaces:**
- Consumes: `DesignSystemProbe#blank_host`, `#wrap`, `#computed`, `#token`, `#open_in_narrow_frame`, `#within_narrow_frame`.
- Produces: the classes of the spec's FR-1 (`c-wishlist`, `c-wish`, `__image`, `__body`, `__name`, `__printing`, `__counts`, `__note`, `__prices`, `__market`, `__pay`, `__menu`, `__onlist`) and the page class `c-wishes` (title and confirm wrap, `p.c-field__label` and `.c-field__value` margin and wrap, the Printing radios' 44px floor on a coarse pointer, `.c-status__message` wrap). The row's markup (spec decisions 3 and 4) is the markup the previews copy.

**Test cases:**
- `a row from 640px is one line, below it the prices drop under the body` — Given a wrapper of 640px and of 639px, when a row is added, then at 640 the thumbnail, body, prices and menu share one line, and at 639 the prices block is below the body.
- `a long name and note stay inside a 313px row` — Given a 313px wrapper and a 141-character name and a 200-character note with no space, then the row's scroll width equals its client width.
- `the row at 313, 343, 639 and 640 shows name, counts and prices whole` — Given the sample row with the tag, then no text is clipped, and the tag is whole and on one line.
- `the thumbnail is contained and unfiltered` — Given an image of other proportions, then `object-fit` is `contain`, `opacity` 1, `filter` and `mix-blend-mode` none.
- `figures are mono outside a table` — Given the counts and prices, then their `font-family` is the first family of `--font-mono`.
- `text takes token colours and the focus ring shows` — Given the row and a link and the menu trigger focused, then name, muted lines and the tag compute to `--ink`, `--ink-muted` and `--success`, and the focus outline is 2px of `--focus`, in light and dark.
- `a 60-character location in the result line stays inside at 313px` — Given a `c-status__message` in a `c-wishes` wrapper, then it does not scroll sideways.
- `the row without the block overflows (the measure can fail)` — Given the same markup with the `c-wishes` and block classes removed, then the 313px long-name row overflows.

**Implements:** FR-1, FR-3 | **Satisfies:** as above
**Depends on:** T2
**Wave:** 2

Red first (the T0 guards and these fail), then green. Commit: `feat(105): the wish row's CSS`.

## Wave 3: The documents and previews

Each task below writes documents and previews from the spec's decisions, with no test of prose. After each, the implementer opens the previews in headless Firefox (1280px, and a 390px same-origin frame, light and dark) and fixes overflow and contrast before the commit. The row markup is T3's.

### Task T4: `WishRow` and `WishlistPage`

**Implements:** FR-2 | **Satisfies:** AC-1.1, AC-2.1, AC-3.1
**Files:** Create `docs/design-system/components/WishRow.md`, `docs/design-system/components/WishlistPage.md`, `docs/design-system/previews/WishRow.html`, `previews/WishlistPage.html`, `previews/WishlistPagePhone.html`
**Interfaces:**
- Consumes: T3's classes; `AppHeader`, `FilterBar`, `FilterSelect`, `Pager`, `EmptyState`, `StatusMessage`, `TableActions`, `Badge` markup.
- Produces: the eight sample rows of spec decision 4 (exact words), the menu ("Actions for …" names), the page head ("Wishlist", "128 cards"), filter and visible "Sort", the `Pager` part, the empty part (no bar), the no-match part, the interim forms (documents only).

**Test cases:** (read against the text and recorded in `verification.md`; no RSpec over prose)
- `each sample row reads as the table says` — Given the preview, when read, then every row's printing line, counts, market, you'd pay, tag and note match decision 4 and no empty line sits where one is absent.
- `the page's parts exist` — Given WishlistPage.html, then the head, the bar, eight rows, the Pager part, the empty part and the no-match part are present; WishlistPagePhone.html is identical markup.
- `the tag is a success badge with the words` — Given the rows, then the tag is `c-badge c-badge--success` with the check icon and "At or under your price" and no new class.

**Depends on:** T3
**Wave:** 3

Commit: `docs(105): the wish row and the Wishlist page`.

### Task T5: `AddToWishlist` and `GotIt`

**Implements:** FR-2 | **Satisfies:** AC-3.2, AC-3.3
**Files:** Create `docs/design-system/components/AddToWishlist.md`, `GotIt.md`, `previews/AddToWishlist.html`, `AddToWishlistPhone.html`, `GotIt.html`, `GotItPhone.html`
**Interfaces:**
- Consumes: `Form`, `ChoicePage`, `AddToDeck`, `AddProxy`, `ConfirmPage`, `StatusMessage`, `StatusAction` markup; the `c-wishes` page class.
- Produces: the add form (decision 8), its four refusals, the Edit form and the Remove confirmation (decision 16), the Got it chooser, form and refusal, and the result line with Undo in its two wordings (decision 15).

**Test cases:** (read against the text and recorded in `verification.md`; no RSpec over prose)
- `the five fields are in spec 094's order with their hints` — Given AddToWishlist.html, then Printing (two radios, "Any printing" chosen), Finish ("Any finish" chosen), Quantity 1, Price you'd pay, Note appear in that order, with the hints of decision 8.
- `the refusals read as the spec words them` — Given the refusal part, then the four sentences match decision 8 and each sits under its field with `aria-describedby`.
- `Got it covers the wish shapes` — Given GotIt.html, then it shows the chooser, a form with read-only printing and finish, a form with a Finish select, "Enter a number from 1 to N." and both one-sentence result lines with Undo.

**Depends on:** T3
**Wave:** 3

Commit: `docs(105): the add form, Edit, Remove and Got it`.

### Task T6: Navigation and the card page

**Implements:** FR-2 | **Satisfies:** AC-3.4, AC-4.1, AC-4.4, AC-4.5
**Files:** Create `previews/MorePage.html`; Modify `previews/AppHeader.html`, `previews/ItemPage.html`, `previews/ItemPagePhone.html`, `docs/design-system/components/AppHeader.md`, `MorePage.md`, `TabBar.md`, `ItemPage.md`, `ItemPagePhone.md`
**Interfaces:**
- Consumes: T2's measured *F*, *W* and the `c-wish__onlist` class of T3.
- Produces: the six-link header with Wishlist after Locations and a second header with Wishlist current; the More list (Locations, Wishlist, Currency, …) at phone width; the line "On your wishlist: want 2" between the card head and the stats in both `ItemPage` files, which stay byte-identical.

**Test cases:** (read against the text and recorded in `verification.md`; no RSpec over prose)
- `the header reads in order` — Given AppHeader.html at 1280px, then Collection, Decks, Search, Scan, Locations, Wishlist, and a second header marks Wishlist current.
- `the two ItemPage previews are identical` — `cmp previews/ItemPage.html previews/ItemPagePhone.html` reports no difference (spec 060 AC-7.4).
- `TabBar keeps five tabs` — Given TabBar.html and TabBar.md, then five tabs, and the text says Wishlist starts in More.

**Depends on:** T3
**Wave:** 3

Commit: `docs(105): Wishlist in the navigation and on the card page`.

### Task T7: The other documents and the README

**Implements:** FR-2 | **Satisfies:** AC-1.2
**Files:** Modify `docs/design-system/components/Badge.md`, `UnownedTile.md`, `ImageFit.md`, `TableActions.md`, `FilterSelect.md`, `StatusAction.md`, `Pager.md`, `EmptyState.md`, `docs/design-system/README.md`
**Interfaces:**
- Consumes: T4 to T6's documents.
- Produces: the README's Navigation text (order with Wishlist; the band sentence for six links; "Wishlist is planned" replaced), Components (the four new), "App additions (spec 105, in `wyrms_hoard/additions.css`)" naming the classes and the page class, Iconography (the bookmark); `Badge.md`'s longer-label exception; `UnownedTile.md`'s closing line rewritten (decision 2).

**Test cases:** (read against the text and recorded in `verification.md`; no RSpec over prose)
- `no stale line remains` — Given the design-system documents, when grepped for "Wishlist is planned" and "A wishlist or set checklist built later uses this pattern", then neither is found.
- `each document the spec lists has its line` — Given the Files table's document rows, then each changed document has the line decisions 1, 2, 5, 6, 7, 9, 10, 12 and 15 name.

**Depends on:** T4, T5, T6
**Wave:** 4

Commit: `docs(105): README, Badge, UnownedTile and the other design-system lines`.

## Wave 5: Evidence

### Task T8: Screenshots and the verification document

**Implements:** FR-2, FR-3 | **Satisfies:** AC-5.1, AC-1.3
**Files:** Create `docs/specs/105-wish-list-design-system/verification.md` and `screenshots/*.png`
**Interfaces:**
- Consumes: every preview.
- Produces: the screenshots of AC-5.1 by file, width and theme (headless Firefox; 390px through a same-origin frame; a 0.6s pause after a theme switch; `data-theme` set for light too), the document verdicts for every reading criterion, the measurements (*F*, *W*, spare at 640px, a row at 313px), and, after T9, an `## Implementation review` heading.

**Test cases:** (read against the text and recorded in `verification.md`; no RSpec over prose)
- `a screenshot exists for every file, width and theme AC-5.1 lists` — Given the screenshots folder, then each is present and named `<Preview>-<width>-<theme>.png`.
- `each reading criterion has a verdict` — Given the document, then AC-1.1, 1.2, 1.3, 2.1, 2.5, 3.1 to 3.4, 4.1, 4.4 to 4.6 and 5.1 each have a verdict with its evidence.

**Depends on:** T7
**Wave:** 5

Commit: `docs(105): verification and screenshots`.

## Wave 6: Integration Verification

### Task T9: The whole, and the app's diff

**Implements:** All FRs | **Satisfies:** All ACs
**Files:** Modify `docs/specs/105-wish-list-design-system/verification.md` (the implementation review); no other file
**Interfaces:**
- Consumes: every earlier task's commit.
- Produces: the `## Implementation review` section, the merged `origin/main`, the session-wrap and distillation commits.
**Depends on:** All earlier waves
**Wave:** 6

**Test cases:**
- `the diff over the app's code folders is empty` — Given `git diff $(git merge-base HEAD origin/main) -- app/views app/helpers app/controllers app/models app/javascript config db lib` (from `app/`, paths as the repository lays them out), then it is empty.
- `the targeted suite is green` — `bin/rspec` on the five files of Global Constraints passes; `bin/ci checks` passes but for the rubyzip advisory; `bin/ci fast` needs a slot only if the coordinator asks for more than the targeted files.

- Run the targeted suite and `bin/ci checks`, check every acceptance criterion against evidence, then dispatch the read-only Opus implementation review (recorded in `verification.md`), merge `origin/main`, run session-wrap and distill-feature, and ask for a slot before the first push.
- Commit: `feat(105): complete the wish list design system`.
