# Implementation Plan: Design System: the Deck Builder

**Goal:** The deck builder's rules, words, component documents, CSS and previews, proved in a browser, with no existing page changed.
**Spec:** docs/specs/164-deck-builder-design-system/spec.md
**Created:** 2026-12-26

All paths are relative to `app/`. Read the spec's Decisions before any task: they hold the layout rules this plan only names.

## Global Constraints

- No route, controller, model, view, helper or script of the app changes.
- CSS goes only in `app/assets/stylesheets/wyrms_hoard/additions.css`, in blocks headed `/* ---------- <Name> (spec 164): … ---------- */`, placed immediately before the block headed `/* ---------- Reduced motion, app-wide (spec 080 decision 14) ---------- */`, which stays last. Existing rules are not edited.
- Every selector in those blocks names at least one class listed in `DeckBuilderMarkup::CLASSES`. A task appends its new classes to that list in the commit that adds their rules.
- Existing tokens only; no colour literal, no quoted string, no `!important`; `font` only through `var(--font-…)`; every rule that sets a width or height has `box-sizing:border-box`. A comment in the blocks cites no `spec 019`, `021`, `023`, `087` or `101`, and no heading contains `(spec 080`.
- "Under 640px" is `@media (max-width: 639px)`; "from 992px" is `@container page (min-width: 992px)` (and `max-width: 991px` for under it).
- **Box facts of the real app page:** the body keeps the browser's 8px margins, so the `page` container is the viewport − 16 − 64 (from 640px) or − 16 − 32 (under it): it is 992px at a **1072px** viewport. The app bar is **57px** tall with its border and the phone tab bar **67px**. The previews set `body {margin:0}`, so their threshold is 1056px.
- There is no CSS reset: give every new `p`, `h1`, `h2`, `h3`, `ul` `margin:0`.
- Every text or search field is the design system's `label.c-input > input`, the input named by `aria-label`; width rules go on the label.
- RuboCop: `RSpec/ExampleLength` (15 lines; move measures into helpers) and `:aggregate_failures` on multi-expectation examples.
- Copy: sentence case, straight apostrophes, no emoji; exact words as the spec writes them.
- Previews live in `docs/design-system/previews/`, link `preview-fonts.css`, `tokens.css`, `components.css`, `additions.css` (as `DeckPagePhone.html` does), set `?theme=dark` with its closing script, link nothing outside the repository, and carry sample data only, with placeholder card images (`c-tile__media` holding `span.c-tile__missing` with the card's name).
- No RSpec example reads a document or a preview.
- One test run at a time in the worktree. Suite for a task: `bin/rspec spec/design_system_files_spec.rb spec/system/design_system_deck_builder_spec.rb` → 0 failures; `bin/rubocop` on the Ruby files → no offenses. A full `bin/rspec` or `bin/ci` needs the coordinator's slot: implementers never run one.
- Never `git add -f`, never `--no-verify`, never read `.env*`, `config/master.key`, `storage/`, `.kamal/secrets`, `deploy/`. Commit trailer: `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.

## Review Focus

1. **The foot bar covering content, the footer or the tab bar.** It is sticky between `main` and the footer. Pinned in T2: "at the page's end the foot bar covers neither the last row nor the footer".
2. **A focused control hidden under the summary or the foot bar.** Pinned in T8: "no focused control is under a stuck part".
3. **Overflow at 360px with worst-case strings** (60-character names, 9,999, 1,234). Pinned in T3: "the worst-case row overflows nowhere".
4. **A new rule changing an existing page.** Pinned in T0: "every selector names a deck builder class".
5. **One card scrolling before script exists**, leaving the buttons on another card. Pinned in T5: "the card row does not scroll as served".

## Shared markup contract

`spec/support/deck_builder_markup.rb` is the one source of the markup (spec, Verification). Component documents and previews copy it. Indentation below is nesting; `tag.class[attr]` is an element. `…name` in an accessible name means `: <card>, <SET · number>` in a `span.c-sr` after the visible words.

## Wave 0: Contracts and Stubs

### Task T0: Guard and host

**Implements:** FR-8, FR-2 | **Satisfies:** AC-8.3
**Files:** Create `spec/support/deck_builder_markup.rb`, `spec/system/design_system_deck_builder_spec.rb`; modify `spec/design_system_files_spec.rb`.
**Interfaces:**
- Consumes: `DesignSystemProbe`, `NarrowFrame`, `CoarsePointer` (`spec/support/`).
- Produces: `DeckBuilderMarkup::CLASSES` (Array of String, without the dot), `#build_host(main:, appbar: nil, bar: "")`, `#in_build(viewport, height = 844, **parts) { }`, `#contrast(first_rgb, second_rgb)` → Float.

**Test cases:**
- `"has its blocks before the reduced-motion block"` — Given `additions.css`, when the headings are read, then at least one holds `(spec 164` and all stand before the reduced-motion heading.
- `"every selector names a deck builder class"` — Given the spec 164 blocks without comments, when each selector (split on top-level commas) is read, then it contains `.<name>` for some name in `CLASSES`.
- `"keeps tokens only and sizes in border-box"` — as the households block's two examples.

**Depends on:** nothing
**Wave:** 0

```ruby
# spec/support/deck_builder_markup.rb
# Spec 164: the deck builder's component markup, the one source the documents and previews copy, and the way a browser
# example puts it into a real page. No view renders it yet.
module DeckBuilderMarkup
  # The classes spec 164 introduces. A task adds its own as it adds their rules; the guard scopes every selector to them.
  CLASSES = %w[c-topull c-toget].freeze

  # Puts a build screen into the page the driver is in, each part where the layout has it: the app bar replaced, `main`
  # refilled, the foot bar between `main` and the footer, `c-shell--build` on the body. Changes the page in place.
  #
  # @param main [String] the markup of `main`
  # @param appbar [String, nil] a whole `header.c-appbar`, or nil to keep the page's
  # @param bar [String] a whole `div.c-buildbar`, or ""
  # @return [void]
  def build_host(main:, appbar: nil, bar: "")
    page.execute_script(<<~JS, main, appbar, bar)
      const [main, appbar, bar] = arguments
      document.body.classList.add("c-shell--build")
      if (appbar) document.querySelector("header.c-appbar").outerHTML = appbar
      const el = document.querySelector("main")
      el.className = "c-main c-page"
      el.innerHTML = main
      document.querySelector(".c-buildbar")?.remove()
      el.insertAdjacentHTML("afterend", bar)
    JS
  end

  # Runs the block inside a frame whose viewport is exactly viewport × height, holding the parts {#build_host} takes. The
  # frame draws no scrollbar, so media queries (which count one) and the layout see the same width: 639 is a phone to both.
  #
  # @param viewport [Integer] the frame's width in px, media and layout alike
  # @param height [Integer] the frame's height in px
  # @return [Object] the block's value
  def in_build(viewport, height = 844, **parts)
    visit locations_path
    open_in_narrow_frame(locations_path, width: viewport, height:, ready: "main")
    within_narrow_frame do
      build_host(**parts)
      page.execute_script("document.documentElement.style.scrollbarWidth = 'none'")
      expect(evaluate("return [window.innerWidth, document.documentElement.clientWidth]")).to eq([ viewport, viewport ])
      yield
    end
  end

  # The WCAG contrast ratio of two computed colours.
  #
  # @param first [String] "rgb(r, g, b)"
  # @param second [String] "rgb(r, g, b)"
  # @return [Float] 1.0 to 21.0
  def contrast(first, second)
    light, dark = [ first, second ].map { luminance(it) }.sort.reverse
    (light + 0.05) / (dark + 0.05)
  end

  private

  def luminance(rgb)
    red, green, blue = rgb.scan(/[\d.]+/).first(3).map do |value|
      channel = value.to_f / 255
      channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
    end
    0.2126 * red + 0.7152 * green + 0.0722 * blue
  end
end
```

```ruby
# spec/design_system_files_spec.rb, a new describe block beside "the households block (spec 113)"
  # Spec 164 (the deck builder): its blocks of additions.css, each under a heading of its own, before the reduced-motion block.
  describe "the deck builder blocks (spec 164)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }

    def blocks = additions.scan(%r{/\* -+ [^\n]*\(spec 164[^\n]*.*?(?=\n\n/\* -|\z)}m)

    def rules = blocks.join("\n").gsub(%r{/\*.*?\*/}m, "")

    # Every style rule's selector list and body; at-rule preludes are not selectors.
    def style_rules = rules.scan(/([^{}]+)\{([^{}]*)\}/).map { |selector, body| [ selector.strip, body ] }

    def selectors = style_rules.flat_map { |selector, _| selector.split(/,(?![^()]*\))/) }.map(&:strip)

    it "has its blocks before the reduced-motion block", :aggregate_failures do
      expect(blocks).not_to be_empty
      expect(additions.rindex("(spec 164")).to be < additions.index("Reduced motion, app-wide (spec 080")
      expect(blocks.join).not_to match(/spec (?:019|021|023|087|101)\b/)
    end

    it "every selector names a deck builder class" do
      named = DeckBuilderMarkup::CLASSES.map { /\.#{it}(?![\w-])/ }
      expect(selectors.reject { |selector| named.any? { selector.match?(it) } }).to eq([])
    end

    it "keeps tokens only and sizes in border-box", :aggregate_failures do
      expect(rules).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|["']|!important/i)
      expect(rules.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
      sized = style_rules.select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
      expect(sized.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map(&:first)).to eq([])
    end
  end
```

```ruby
# spec/system/design_system_deck_builder_spec.rb
require "rails_helper"

# Spec 164: the deck builder's CSS, proved in headless Firefox before any view exists (#348 and #260 onward build the views).
RSpec.describe "Design system: the deck builder", type: :system do
  include DesignSystemProbe
  include DeckBuilderMarkup

  let(:user) { create(:user) }

  before do
    system_sign_in_as(user)
    visit locations_path
  end

  describe "the host" do
    it "puts a build screen into the page at exactly the viewport asked", :aggregate_failures do
      in_build(639, 360, main: "<p>zones</p>", bar: %(<div class="c-buildbar">bar</div>)) do
        expect(evaluate("return document.querySelector('main').nextElementSibling.className")).to eq("c-buildbar")
        expect(evaluate("return document.body.classList.contains('c-shell--build')")).to be(true)
      end
    end
  end
end
```

`rails_helper.rb` requires `spec/support` itself, so neither spec adds a `require`.

Run both files: the host example passes, the guard FAILS (no spec 164 block). That red guard is this commit's only allowed failure; T1 turns it green. Commit: `test(164): guard the deck builder blocks`.

### Markup: shell (T2)

```
header.c-appbar.c-appbar--detail.c-appbar--build
  a.c-btn.c-btn--ghost.c-btn--icon.c-appbar__back[aria-label="Back to <deck>"] svg
  a.c-appbar__brand (as the previews draw it)
  div.c-appbar__title[aria-hidden=true] > span.c-appbar__heading  span.c-appbar__sub
  nav.c-appbar__nav (six links)
  div.c-appbar__actions > a.c-btn.c-btn--primary.c-btn--sm.c-btn--icon.c-appbar__add, details.c-menu (avatar), a.c-btn.c-btn--ghost.c-appbar__done "Done"

main.c-main.c-page > div.c-build (+ c-build--one | c-build--adding | c-build--bare)
  div.c-build__head > h1.c-build__title, p.c-build__sub > "Building · Commander" span.c-cuts.c-build__headcuts(" · cuts go to " b " " button.c-btn.c-btn--ghost.c-btn--sm "Change")
  div.c-build__actions > a.c-btn.c-btn--secondary "Check deck", a.c-btn.c-btn--primary "Done"
  div.c-build__side
    div.c-buildsum (+ c-buildsum--compact)
      p.c-buildsum__count > b "Main" " 62 " b "of" " 99"
      div.c-buildsum__more
        div.c-buildsum__text > p.c-buildsum__split "51 owned · 4 proxy · 7 planned", p.c-buildsum__facts "avg 3.1 · 37 to go", p.c-buildsum__other "Commander 1 of 1"
        div.c-curve.c-curve--mini  (the existing curve markup: [role=img][aria-label] > __cols > __col(__count, __bar > __proxy, __owned), __labels; then p.c-curve__avg "solid owned, hatched not yet")
    aside.c-build__shape > section.c-shape.c-shape--bare (existing shape parts; legend "Not held N"; a last part "Still needed" with a.c-build__needed)
  nav.c-zonetabs[aria-label=Zones] > a[href="#"][aria-current=true on the current] > span name, " ", span.c-zonetabs__count
  div.c-build__tools
  (c-addcards goes here, T6)
  div.c-build__zones
    section.c-buildzone (+ is-current)[aria-labelledby]
      div.c-buildzone__head > h2.c-buildzone__title, span.c-buildzone__count "19 cards"
      (groups and rows, T3) | p.c-zone__empty "No cards in Considering yet."
      form.c-buildzone__add > label.c-input > input[type=search][aria-label][placeholder="Add a card to Considering"]; button.c-btn.c-btn--primary "Search"
  a.c-build__pull "Pull list: 3 to pull, 1 to get"

div.c-buildbar   (child of the shell, after main)
  div.c-lastaction[role=status] > p.c-lastaction__text, button.c-btn.c-btn--ghost.c-btn--sm "Undo"     (empty element when there is none)
  div.c-buildbar__card   (One card only, T5)
  div.c-buildbar__cuts > p.c-cuts "Cuts go to " b, button "Change", a.c-btn.c-btn--secondary "Add cards"
```

### Markup: rows (T3)

```
h3.c-buildgroup "Creatures " span count
ul.c-buildrows > li.c-buildrow
  div.c-buildrow__top
    div.c-buildrow__who
      a.c-buildrow__name[href="#"]
      p.c-buildrow__meta > span.c-buildrow__set "WAR · 159", tags, c-proxy/c-borrowed, legality (existing .c-legal or .c-badge as DeckPage draws it)
      p.c-buildrow__free "1 free in Binder 2"
    span.c-cost …
  div.c-buildrow__actions   (in this order)
    div.c-stepper[role=group][aria-label="Copies of <card>, <set>"] > button.c-btn.c-btn--secondary.c-btn--icon "−" span.c-sr "One fewer: …", span.c-stepper__count, button … "+" span.c-sr "One more: …" (disabled at an end)
    button.c-btn.c-btn--secondary "Cut" …name
    button.c-btn.c-btn--secondary.c-buildrow__move > span.c-buildrow__long "Move to" span.c-buildrow__short "To" " Main" …name
```

### Markup: tools and tiles (T4)

```
div.c-build__tools > div.c-buildfind
  form.c-buildfind__zone > label.c-input > input[type=search][aria-label="Find in Considering"][placeholder="Find in Considering"]
  form.c-buildfind__deck > the same with "Find in this deck"
  div.c-seg[role=group][aria-label=View] > button[aria-pressed] "List", "Cards", "One card"

ul.c-buildgrid > li.c-buildtile
  div.c-tile__media.c-buildtile__media > span.c-tile__missing
  a.c-buildtile__name
  p.c-buildtile__meta > set, tags
  (div.c-stepper)
  div.c-buildtile__actions > Cut, move ("To Main"), both secondary
```

### Markup: One card (T5)

```
div.c-onecard (+ c-onecard--swipe)
  ul.c-onecard__row[aria-label="Cards in Considering"]
    li.c-onecard__item[aria-hidden=true][inert] > div.c-tile__media.c-onecard__media > span.c-tile__missing
    li.c-onecard__item.is-current > …
    li.c-onecard__item[aria-hidden=true][inert] > …   (an empty li.c-onecard__item.c-onecard__item--none at an end)
  div.c-onecard__caption
    a.c-btn.c-btn--secondary.c-btn--icon.c-onecard__prev[href="#"][aria-label="Previous card"] svg
    div.c-onecard__text > h3.c-onecard__name, p.c-onecard__meta (set, tags), p.c-onecard__where "1 free in Binder 2 · card 12 of 48"
    a.…c-onecard__next[aria-label="Next card"]   (at an end: button[disabled] in place of the link)

div.c-buildbar__card > Cut, (stepper), button.c-btn.c-btn--primary "To Main" …name
```

### Markup: Add cards (T6)

The section stands before `div.c-build__zones`.

```
section.c-addcards[aria-labelledby]
  div.c-addcards__head > h2.c-addcards__title "Add cards", button.c-btn.c-btn--ghost.c-btn--sm.c-addcards__close "Close"
  p.c-addcards__dest "Adding to " b "Considering" button.c-btn.c-btn--ghost.c-btn--sm "Change"
  form.c-addcards__search > label.c-input > input[type=search][aria-label="Search cards"]
  div.c-seg[role=group][aria-label="Search in"] > "My free copies", "All cards"
  h3.c-addcards__group "Free in your collection " span "2"
  ul.c-addcards__results > li.c-result
    span.c-result__media[aria-hidden=true]
    div.c-result__body > a.c-result__name, p.c-result__set, p.c-result__has
    span.c-cost
    div.c-result__actions >
      details.c-menu[data-controller=menu] > summary.c-btn.c-btn--secondary[aria-label="More for <card>, <set>"] > span.c-result__dots[aria-hidden] "…", span.c-result__more[aria-hidden] "More"
                       div.c-menu__list > button.c-menu__item "Add a proxy", "Add a new copy"
      button.c-btn.c-btn--primary "Add my copy" | "Plan it" …name
  h3.c-addcards__group "Not free or not owned " span
  (no results: p.c-zone__empty "No cards match “…”.")
```

### Markup: pull list (T7)

```
div.c-pull
  h1.c-pull__title "Pull list", p.c-pull__deck, p.c-pull__counts "5 to pull · 2 to get", p.c-pull__note "Grouped by where your free copies are."
  h2.c-pull__place "Binder 2 " span "3"
  ul.c-pull__rows > li.c-pull__row > div.c-pull__what (span.c-pull__name, span.c-pull__meta "WAR · 159 · nonfoil · ×1"), button.c-btn.c-btn--secondary "In the deck" …name
  h2.c-pull__place "To get " span "2"
  ul.c-pull__rows > li.c-pull__row > div.c-pull__what (name, meta, p.c-pull__has "You own none." | "Your 1 copy is in Izzet Tempo › Considering.")
  (nothing planned: p.c-zone__empty "Nothing to pull or get.")
div.c-buildbar > div.c-pull__foot > p "Scanning a card into the deck clears its line too.", a.c-btn.c-btn--primary "Scan into deck"
```

## Wave 1: Components

Tasks run one after another: all append to `additions.css` and `deck_builder_markup.rb`. Each is test-first: add the examples, see them fail, write the CSS, see them pass, then the document and previews, then one commit `feat(164): …`.

### Task T1: Plan tags

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec, `docs/design-system/components/ProxyTag.md`; create `components/PlanTags.md`, `previews/PlanTags.html`.

**Interfaces:**
- Consumes: T0.
- Produces: `#topull_tag(count)`, `#toget_tag(count)`, `#plan_tags` (the three tags on the three surfaces).

Markup: `span.c-topull` = "To pull " + `b` count; `span.c-toget` = "To get " + `b` count. As `c-proxy`.
CSS: both `inline-flex; align-items:center; gap:space-1; box-sizing:border-box; height:22px; padding:0 6px; border:1px solid var(--ink-muted); radius-sm; font:600 12px/16px sans; color:ink; white-space:nowrap`; `b` mono 400 12px/16px. `.c-toget`: `border-width:2px; border-style:dotted; padding:0 5px`. 22px is what `.c-proxy` draws (content-box 20px plus borders).

**Test cases:**
- `"tells the three tags apart by their outline"` (both themes) — styles `dashed`, `solid`, `dotted`; widths 1, 1, 2px; the three boxes the same height; background `rgba(0, 0, 0, 0)`.
- `"keeps each outline at 3:1 and each word at 4.5:1 on every surface"` (both themes; surfaces `--surface`, `--surface-raised`, `--surface-sunken`) — `contrast(token("--ink-muted"), token(surface)) >= 3`, `contrast(token("--ink"), token(surface)) >= 4.5`, and each tag's computed border colour is `--ink-muted`.
- `"can fail the contrast measure"` — `contrast(token("--line"), token("--surface")) < 3`.
- `"carries its word and its count"` — text content "To pull 1", "To get 2".

`PlanTags.md`: what, markup, reads without colour, the solid outline shared with Borrowed (word tells apart), never shown at zero, never a fill, the dashed price tag unaffected. `ProxyTag.md` gains one line pointing to it.

**Implements:** FR-2 | **Satisfies:** AC-2.1, AC-2.2, AC-2.3
**Depends on:** T0
**Wave:** 1

### Task T2: The shell

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec.

**Interfaces:**
- Consumes: T0, T1.
- Produces (keyword defaults are sample values):
  - `#build_appbar(deck:, sub:, done: true)` → the whole `header.c-appbar`.
  - `#build_screen(deck:, place:, zones:, current:, mods: "", summary: build_summary, shape: build_shape, tools: "", add_cards: "", pull: true)` → all of `main`: the `div.c-build` wrapper, head with head cuts line naming `place`, actions, side (`shape: ""` draws no aside), zone tabs built from `zones`, `div.c-build__tools` around `tools` (no wrapper when `tools` is ""), `add_cards` before the zones, the pull link when `pull`.
  - `zones` is an Array of Hashes `{ key:, name:, count_text:, tab_count:, body: }`; `#zone(key, name, count_text, body, current: false)` → one `section.c-buildzone`, `is-current` when current.
  - `#build_summary(compact: false, count: "62", of: "99", togo: "37 to go")`, `#build_shape`, `#mini_curve`.
  - `#build_bar(action: "", place: "Bulk box 2", card: "", cuts: true)` → the whole `div.c-buildbar`; `c-lastaction` is always present and empty when `action` is "".

Markup: Wave 0, "Markup: shell".

CSS rules (each block headed; `CLASSES` gains every new class):
- App bar: `.c-appbar--build .c-appbar__title, .c-appbar--build .c-appbar__done {display:none}`. Under 640px: title `display:flex; flex-direction:column; flex:1 1 auto; min-width:0`; heading and sub one line with ellipsis (600 16px/20px; 400 12px/16px ink-muted); done shown; `.c-appbar--build .c-appbar__add, .c-appbar--build .c-menu {display:none}`.
- Under 640px: `.c-build__title` visually hidden (the `c-sr` declarations; box-sizing border-box, so the page keeps its heading), `.c-build__sub`, `.c-build__actions` not displayed. Title `font:600 28px/34px display; overflow-wrap:anywhere`; sub 400 14px/20px ink-muted; actions flex, gap space-2, wrap.
- From 640px: `.c-buildbar__cuts` not displayed.
- Under 992px (default): `.c-build` is a block with `min-width:0`; `.c-build > * + * {margin-top:var(--space-3)}`, reset to 0 in both from-992px layouts. `.c-buildzone__head` is visually hidden (the tabs name the zone). `.c-build__side` `position:sticky; top:57px; z-index:5; background:var(--surface); border-bottom:1px solid line; padding:space-2 0`; `.c-build__shape` not displayed; only `.c-buildzone.is-current` displayed (`.c-build .c-buildzone {display:none}` then `.c-build .c-buildzone.is-current {display:block}`); `.c-buildzone__add` not displayed; `.c-build__pull` is a block link.
- `@media (max-height: 559px) { .c-build__side { position:static } }` (after the container rules, so it wins at every width).
- `.c-buildsum__count` 400 20px/28px, `b` 600; one line. `.c-buildsum__more` `display:flex; flex-wrap:wrap; gap:space-3; align-items:flex-end`; text `flex:1 1 8rem; min-width:0`, split/facts/other mono 400 13px/18px ink-muted; `.c-curve--mini` `flex:0 0 152px`; `.c-curve--mini .c-curve__col {height:52px}`; `__owned/__proxy/__borrowed` heights `calc(32px * var(--x) / var(--max))`; `__cols`, `__labels` `grid-template-columns:repeat(7, minmax(0, 1fr)); gap:2px`. Under 992px: `.c-buildsum--compact` flex row (count and facts on one line) hiding split, curve, other. `.c-buildsum__other` not displayed under 992px.
- Zone tabs: `display:flex; flex-wrap:wrap; gap:space-2`; link `flex:1 1 auto; box-sizing:border-box; min-height:44px; display:flex; justify-content:center; align-items:center; gap:space-1; padding:0 space-2; white-space:nowrap; background:surface-raised; border:1px solid line-strong; radius-md; font:400 14px/20px sans; color:ink; text-decoration:none`; `[aria-current="true"]` — `background:brand-tint; border-color:brand; font-weight:600; box-shadow:inset 0 -3px 0 var(--brand)`; focus-visible 2px `--focus` outline. Count mono.
- From 992px: `.c-build` `display:grid; grid-template-columns:minmax(0,1fr) auto auto 320px; column-gap:space-4; row-gap:space-3; align-items:start`. Line placement, not named areas (the guard forbids quotes): head `grid-column:1; grid-row:1`; tools `2 / 1`; actions `3 / 5`, row 1, `justify-self:end`; zones `1 / 4`, row 2; side column 4, row 2. `.c-zonetabs` and `.c-build__pull` not displayed. `.c-build__zones` `display:grid; grid-template-columns:repeat(auto-fill, minmax(300px, 1fr)); gap:space-6; min-width:0`; every `.c-buildzone` displayed, a bordered `surface-raised` radius-md box; `.c-buildzone__add` shown (flex, gap space-2). `.c-build__side` `align-self:start; top:calc(57px + var(--space-4)); background:surface-raised; border:1px solid line; radius-md; padding:space-4`; shape shown; `.c-build__side .c-curve--mini` not displayed; `.c-build__side .c-shape` `padding:0; border:0`.
- `c-build--one` from 992px: tabs `grid-column:1 / 4; grid-row:2`, zones row 3, side `grid-row:2 / 4`, `grid-template-rows:auto auto 1fr` (the last row takes a tall panel's extra height); tabs shown; only the current zone displayed; `.c-build__zones` one column, `max-width:480px; justify-self:center; width:100%`.
- `c-build--bare` from 992px: `.c-build__pull` shown, `grid-column:1 / 4`, in the row below the zones.
- Foot bar: `.c-shell--build .c-buildbar` `position:sticky; bottom:0; z-index:15; background:var(--surface-raised)`; under 640px `bottom:calc(67px + env(safe-area-inset-bottom))`. Each child: `display:flex; align-items:center; gap:space-2; padding:space-1 space-4; border-top:1px solid line`; `.c-lastaction:empty {display:none}`; `__text` and `.c-buildbar__cuts .c-cuts`: `flex:1 1 auto; min-width:0; margin:0; white-space:nowrap; overflow:hidden; text-overflow:ellipsis`; buttons `flex:none`.
- Focus clearance, by `scroll-margin` on the targets (no root `scroll-padding`: it would add to a menu list's own margin): `.c-shell--build :is(.c-main, .c-footer) :is(a, button, input, summary) { scroll-margin-top:64px; scroll-margin-bottom:110px }`; then `@media (min-height: 560px) { … scroll-margin-top:224px }`; then `@media (max-width: 639px) { … scroll-margin-bottom:234px }`.

**Test cases:**

All with three zones "Considering 1,234", "Main 62", "Commander 1"; rows may be plain 80px placeholder blocks until T3.

- `"shows one zone and every tab at 360px, the current one marked"` (both themes) — `page_fits_sideways?`; one zone displayed; every tab's box inside the viewport; only the current tab has `aria-current`, font-weight 600 vs 400, a box-shadow.
- `"can fail: a tab row that cannot wrap overflows"` — with `.c-zonetabs{flex-wrap:nowrap}` added, the page or the tabs overflow.
- `"keeps the summary and the foot bar in view"` — 360×640, scrolled to the middle: summary top ≥ the app bar's bottom and bottom ≤ viewport; bar bottom ≤ tab bar top; `bar.top - summary.bottom >= 240` with a last action and 60-character names.
- `"at the page's end the foot bar covers neither the last row nor the footer"` — 360×640 scrolled to the end: last row bottom ≤ bar top; `.c-footer` top ≥ bar bottom; footer's last line bottom ≤ tab bar top.
- `"lays the zones in columns with the panel beside them from 992px"` — viewport 1072 and 1280: each zone displayed and ≥300px wide, tabs not displayed, shape displayed, side's left ≥ zones' right; at 1071: tabs displayed, shape not.
- `"keeps the count in view beside long columns"` — 1280×700, long zones: after scrolling to the middle, `.c-buildsum__count` is inside the viewport below the app bar; again with a 1500px-tall shape panel; again with `c-build--bare` and no aside.
- `"puts Done and the cuts line in the chrome by the viewport"` — 360: app bar Done displayed, head Done and head cuts not; bar cuts displayed. 640: the reverse, and with an empty `.c-lastaction` the bar has no height.
- `"lets the summary scroll away on a short screen"` — 639×360 scrolled: summary bottom < 57; bar still wholly in view.
- `"gives the small curve a count over each column and a text alternative"` — seven counts displayed, caption text, the `[role=img]` label names each mana value 0 to 6+ with its count and says what "hatched" means.
- `"says the last action in a status region with Undo"`.
- `"keeps a focused control clear of the summary and the foot bar"` — **write and run this one first in T2** (Gate B: T3 to T7 rest on it). 360×640, the placeholder rows holding a `button.c-btn` each: Tab forward through them, then Shift+Tab back; after each step the focused button is wholly between the summary's bottom and the foot bar's top. With the margins set to 0 it fails in both directions. If it cannot pass because Firefox does not honour `scroll-margin` on keyboard focus, stop T2 and report BLOCKED with what was measured; do not switch to root `scroll-padding`.

**Implements:** FR-3 | **Satisfies:** AC-3.1 to AC-3.7, AC-3.10 (summary part), AC-3.11
**Depends on:** T0
**Wave:** 1

### Task T3: The build row, stepper, and the BuildMode documents and previews

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec; create `components/BuildMode.md`, `components/BuildRow.md`, `previews/BuildMode.html`, `previews/BuildModePhone.html`.

**Interfaces:**
- Consumes: T1's tags, T2's shell helpers.
- Produces: `#build_row(name:, set:, move: "Main", stepper: nil, tags: "", free: nil, cost: "", legal: "")` (`stepper:` a count or nil), `#stepper(name, set, count, at_end: false)`, `#build_group(title, count, rows)` → heading and list, `#worst_case_row`.

Markup: Wave 0, "Markup: rows".

The `−`/`+` glyphs are `aria-hidden` spans so the name is the `c-sr` words.

CSS: rows `list-style:none; margin:0; padding:0`; row `padding:space-3; border-top:1px solid line; min-width:0`; `__top` flex, gap space-3; `__who` `flex:1; min-width:0`; name brand 600, `overflow-wrap:anywhere`, no underline until hover; meta flex-wrap gap space-2, set mono 12px ink-muted; free 12px ink-muted `overflow-wrap:anywhere`; `__actions` `display:flex; flex-wrap:wrap; align-items:center; gap:space-2; margin-top:space-2`; `.c-buildrow__move {margin-left:auto}`. `.c-buildrows {container:buildrows / inline-size}`; `.c-buildrow__actions .c-stepper {flex-basis:100%}`, and `@container buildrows (min-width: 360px)` sets it back to `auto` (the zone box has no side padding; its rows pad themselves): the stepper has its own line in a narrow list and sits beside the buttons in a wide column. Stepper `inline-flex; align-items:center; gap:space-1`; count `box-sizing:border-box; min-width:2.5rem; text-align:center; font mono 14px`. `.c-buildrow__short {display:none}` under 992px with `.c-build .c-buildrow__move` filled `brand`/`on-brand` (hover `brand-hover`); from 992px `__long` hidden, `__short` shown, the button keeps the secondary look. `.c-buildgroup` sunken band, 600 12px/16px, padding space-2 space-3, margin 0.

**Test cases:**
- `"draws Cut and the move button, and a stepper only where there are several copies"`.
- `"names the card and printing in every button"` — each button's accessible text ends `: <card>, <set>`; the stepper's "One fewer:", "One more:".
- `"shows one move label per layout"` — 360: textContent displayed "Move to Main"; 1280: "To Main".
- `"puts the stepper on its own line in a narrow list and beside the buttons in a wide one"` — 360: Cut and move share a top and the stepper's differs; 1280: all three share a centre line.
- `"the worst-case row overflows nowhere"` — 60-character unbroken name, count 9999, Proxy/To pull/To get/Borrowed tags with 1234, legality, a 60-character place: at 360, in a 300px `div` wrapper, and at viewport 1072 with three zones: `page_fits_sideways?` and every descendant's right ≤ the row's right + 0.5.
- `"keeps a 60-character deck and place name and 1,234 of 99 inside the page"` — 360, 640, 1072.
- `"can fail: a row that cannot wrap overflows"` — with `.c-buildrow__actions{flex-wrap:nowrap}` at 300px.

`BuildMode.md` and `BuildRow.md`: the sections the spec lists under Interface Contracts, collectible parts marked (curve, average, cost, groups, legality), the script owed (none for tabs and rows; how the summary stays current and the cuts picker are #260's), household words.
Previews: `BuildModePhone.html` = Commander sample (no steppers), app bar, List view, last action shown, tab bar; plus captioned parts: a stepper row, an empty zone, the unset cuts line "Cuts go to no location", the count over its target ("Main 103 of 99", "4 over") and with no target ("Main 62"). `BuildMode.html` = a Modern sample with steppers, two zones, shape panel, head cuts. Sample names from the mock-ups.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-3.8, AC-4.1, AC-4.2, AC-4.3
**Depends on:** T1, T2
**Wave:** 1

### Task T4: View switch, find box and the Cards view

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec, `components/ViewSwitch.md`; create `components/BuildTools.md`, `components/DeckCardTile.md`, `previews/BuildCards.html`, `previews/BuildCardsPhone.html`; add the tools to `BuildMode*.html`.

**Interfaces:**
- Consumes: T2, T3.
- Produces: `#build_tools(pressed: "List", zone: "Considering")`, `#card_tile(name:, set:, move:, stepper: nil, tags: "")`, `#card_grid(tiles)`.

Markup: Wave 0, "Markup: tools and tiles".

CSS: `.c-buildfind` flex-wrap gap space-2; forms `flex:1 1 9rem; min-width:0; margin:0`, their `label.c-input` `box-sizing:border-box; width:100%; max-width:none`; `.c-buildfind .c-seg button` `white-space:nowrap`; `__deck` not displayed under 992px, `__zone` not displayed from 992px. From 992px the tools sit in the head row (T2 places them), form `flex-basis:14rem`. Grid: `display:grid; grid-template-columns:repeat(auto-fill, minmax(136px, 1fr)); gap:space-3; list-style:none; margin:0; padding:space-3 0`; tile column flex, `min-width:0; gap:space-1`; name 600 14px `overflow-wrap:anywhere`; actions flex-wrap gap space-1, each `flex:1 1 auto`.

**Test cases:**
- `"offers List, Cards and One card with one pressed, and labels the find box by layout"` — 360: "Find in Considering" displayed, "Find in this deck" not; 1280: the reverse; no sideways scroll; exactly one `aria-pressed="true"`.
- `"stands two tiles across at 360px with nothing overflowing"` — the first two tiles share a top and differ in left, the third is lower; `page_fits_sideways?`; a 60-character name and all tags.
- `"can fail: tiles with a wide floor stand one across"` — `.c-buildgrid{grid-template-columns:repeat(auto-fill, minmax(300px,1fr))}`.

`BuildTools.md`, `DeckCardTile.md` (offer only built views; no switch with one; an empty zone shows its sentence in place of tiles, drawn as a captioned part in the phone preview). `ViewSwitch.md` gains a pointer. Previews: Cards view phone (compact summary) and wide.

**Implements:** FR-4, FR-5 | **Satisfies:** AC-5.1, AC-5.5
**Depends on:** T3
**Wave:** 1

### Task T5: One card

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec; create `components/OneCard.md`, `previews/OneCard.html`, `previews/OneCardPhone.html`.

**Interfaces:**
- Consumes: T2's `build_bar(card:)`, T3's `stepper`.
- Produces: `#one_card(name:, set:, tags:, where:, swipe: false)`, `#card_actions(name, set, stepper: nil)`.

Markup: Wave 0, "Markup: One card".

CSS: `.c-onecard {--onecard-card:clamp(140px, calc((100dvh - 560px) * 0.716), 220px)}`; row `display:flex; justify-content:center; gap:space-3; overflow:hidden; list-style:none; margin:0; padding:space-2 0`; item `flex:0 0 var(--onecard-card); box-sizing:border-box; opacity:.45`; `.is-current {opacity:1}`; current media `outline:3px solid var(--brand); outline-offset:3px`; `--none {visibility:hidden}`. Swipe: `.c-onecard--swipe .c-onecard__row {justify-content:flex-start; overflow-x:auto; scroll-snap-type:x mandatory; overscroll-behavior-x:contain; padding-inline:calc(50% - var(--onecard-card) / 2)}`, `.c-onecard--swipe .c-onecard__item {scroll-snap-align:center; scroll-snap-stop:always}`. No `scroll-behavior`. Caption flex, align center, gap space-2; text `flex:1; min-width:0; text-align:center`; name `overflow-wrap:anywhere`. `.c-buildbar__card` buttons `flex:1 1 auto`, stepper `flex:none`, `flex-wrap:nowrap`.

**Test cases:**
- `"shows the card, its neighbours, its buttons and position at once"` — 390×844, no last action, with head, compact summary, tabs and tools: card, prev, next, name, meta, position, `.c-buildbar__card` buttons all inside the viewport and above the bar/tab bar; neighbours partly visible.
- `"fits them together on a small screen or with a last action"` — 360×640, and 390×844 with a last action: after `window.scrollBy` to bring the card's top to the summary's bottom (or to the end), all of the same are in view; card width ≥ 140.
- `"the card row does not scroll as served"` — `overflow-x` hidden, `scroll-snap-type` none; the current card centred (±1px), also with a `--none` neighbour.
- `"snaps one card at a time once script turns scrolling on"` — with `c-onecard--swipe`: `scroll-snap-type` "x mandatory", `scroll-snap-stop` "always", `overscroll-behavior-x` "contain", `scroll-behavior` "auto".
- `"keeps the bar's buttons on one line with a stepper at 360px"`.

If a size criterion cannot be met with the values above, adjust the `clamp` offset, keep 140px and 220px, and say so in the report.
`OneCard.md` states the script #352 owes (turn scrolling on; keep caption and bar on the card in view), the ends, the empty zone (no card, no Previous or Next, no card buttons), drawn as a captioned part in the phone preview. In One card the zone's head is hidden as in the other views under 992px. Previews: phone and wide (wide: `c-build--one`, tabs shown, shape panel beside).

**Implements:** FR-4 | **Satisfies:** AC-5.2, AC-5.3, AC-5.4
**Depends on:** T4
**Wave:** 1

### Task T6: Add cards

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec; create `components/AddCards.md`, `previews/AddCards.html`, `previews/AddCardsPhone.html`.

**Interfaces:**
- Consumes: T2's `build_screen(mods: "c-build--adding")`.
- Produces: `#add_cards(free:, other:)`, `#result(name:, set:, has:, first:, cost: "")`.

Markup: Wave 0, "Markup: Add cards".

The last action is the foot bar's (`c-lastaction`), not the panel's (a departure from the wide mock-up).

CSS: `.c-result` flex-wrap, gap space-3, `padding:space-3; border-top:1px solid line`; media `box-sizing:border-box; width:44px; height:61px; background:surface-sunken; border:1px solid line; radius-sm; flex:none`; body `flex:1 1 9rem; min-width:0; overflow-wrap:anywhere`; actions `display:flex; gap:space-2; margin-left:auto; position:relative`; `.c-result .c-menu {position:static}`, so the list aligns to the row's right edge and stays on screen; `.c-result__more` hidden under 640px, `.c-result__dots` hidden from 640px. Groups as `.c-buildgroup`. In `.c-build--adding`: under 640px `.c-addcards__title` visually hidden and `.c-addcards__close` not displayed (never a focusable control nobody sees); `.c-build--adding .c-build__side, .c-zonetabs, .c-build__tools, .c-build__zones, .c-build__pull` not displayed under 992px (under 992px `.c-build__head` is visually hidden, so the page keeps its `h1`; `.c-build__sub`, with its "Change" button, and `.c-build__actions` are not displayed). From 992px: `.c-build--adding` is `display:flex; flex-wrap:wrap; align-items:flex-start; gap:space-4`; head `flex:1 1 auto; order:0`, tools `order:1`, actions `order:2`; side `order:3; flex:1 0 100%; top:57px; border:0; background:var(--surface); padding:space-2 0` (no `position` here: T2's rules keep it sticky and let a short screen unstick it) with the count, split, facts and other on one wrapping line and curve and shape not displayed; `.c-addcards` `order:4; box-sizing:border-box; flex:0 0 360px; border:1px solid var(--brand); radius-md; background:surface-raised`; zones `order:5; flex:1 1 0; min-width:0`.
Menu clearance, under 640px: `.c-shell--build:not(.c-shell--untabbed) .c-menu__list {scroll-margin-top:65px; scroll-margin-bottom:234px}` (`controllers/menu_controller.js` scrolls an opened list only when its bottom plus that margin passes the viewport, so the margin names the foot bar and the tab bar together) and `.c-shell--build:not(.c-shell--untabbed) .c-menu[open] > .c-menu__list::after {box-sizing:border-box; height:236px}`.

The app bar in the adding page: `build_appbar(deck: "Add cards", sub: "<deck> · Building", done: false)`.

**Test cases:**
- `"is a page of its own under 992px, with Close from 640px"` — 360: side, tabs, zones not displayed; Close not visible; 640: Close displayed and no focusable element in `.c-build__head` is displayed; 1071: still a page.
- `"is a panel left of the zones from 992px, the count in one line above"` — 1072 and 1280: panel right ≤ zones left; shape not displayed; side top < panel top and side height ≤ 60px; after scrolling to the middle the count stays in view; nothing overflows.
- `"names where cards go, the field, the two scopes and each group's count"` — the destination line with "Change", a search field, the switch, both headings with counts.
- `"says where each card is and gives one first action"`.
- `"clears the foot bar with an opened menu"` — 360×640, the last result's trigger scrolled to just above the foot bar; open it by a click once the `menu` controller has connected (the `open_menu` and `settle` helpers of `spec/system/menu_tab_bar_clearance_spec.rb` show how; never `scrollIntoView` from the test), wait for the scroll to settle: list bottom ≤ bar top, list left ≥ 0 and right ≤ 360.
- `"overflows nowhere at 360px with 60-character names"`.

`AddCards.md` (household words; the household-copy offer is #353's). Previews: phone page and wide panel.

**Implements:** FR-6 | **Satisfies:** AC-6.1 to AC-6.5
**Depends on:** T2, T3
**Wave:** 1

### Task T7: Pull list

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec; create `components/PullList.md`, `previews/PullList.html`, `previews/PullListPhone.html`.

**Interfaces:**
- Consumes: T2's `build_appbar`, `build_host`.
- Produces: `#pull_list(places:, to_get:)`, `#pull_bar`.

Markup: Wave 0, "Markup: pull list".

The app bar is `build_appbar(deck: "Pull list", sub: deck name, done: false)`; under 640px the title and deck line are visually hidden.
CSS: `.c-pull {max-width:720px; box-sizing:border-box}`; counts 400 20px/28px with `b` 600; places as `.c-buildgroup`; rows flex, gap space-3, `min-height:44px; padding:space-2 space-3; border-top`; `__what` `flex:1; min-width:0; overflow-wrap:anywhere`; name 600; meta mono 12px ink-muted; `__foot` as a foot bar child, its sentence allowed to wrap (13px/18px).

**Test cases:**
- `"groups what to pull by place, then what to get, with no action there"`.
- `"overflows nowhere at 360px and at 1280px with 60-character names"` — and the list ≤720px wide at 1280.
- `"keeps its foot line above the tab bar"`.

`PullList.md`: the words for several holders (spec AC-7.2), household forms, "Scan into deck"'s target is #354's.

**Implements:** FR-7 | **Satisfies:** AC-7.1, AC-7.2, AC-7.3 (44px with T8)
**Depends on:** T2
**Wave:** 1

### Task T8: 44px and focus

**Files:** Modify `additions.css`, `deck_builder_markup.rb`, the system spec; `components/BuildMode.md`, `components/DeckShape.md`.

**Interfaces:**
- Consumes: every builder above.
- Produces: `#every_screen` → Hash of name to `build_host` parts, one per component screen.

CSS:
- `@media (max-width: 639px), (pointer: coarse) { .c-shell--build :is(.c-btn, .c-input, .c-seg button, .c-menu__item, .c-appbar__back) { box-sizing:border-box; min-width:44px; min-height:44px } }`, and `.c-shell--build .c-appbar__back` centred (`align-items:center; justify-content:center`).
(The scroll margins are T2's; if a focus case fails on a value, fix it there. If Firefox does not honour `scroll-margin` on keyboard focus at all, stop and report: do not add root `scroll-padding` on your own, which would add to the menu's margin.)

**Test cases:**
- `"gives every control 44px on a phone and on a coarse pointer"` — for each of `every_screen`: at 360 (fine pointer) and at 1280 after `apply_coarse_rules(needs: [ <the new selectorText> ])`, every displayed `.c-shell--build` `.c-btn, .c-input, .c-seg button, .c-menu__item, .c-zonetabs a, .c-appbar__back` (menus opened) is ≥44px high, and every button ≥44px wide. The header's nav links and avatar are not build controls.
- `"can fail at 1280px with a fine pointer"` — the Cut button is under 44px without the coarse rules.
- `"no focused control is under a stuck part"` — 360×640: press Tab through every row control; after each, `activeElement` not inside the bar or app bar has top ≥ the summary's bottom and bottom ≤ the bar's top.
- `"keeps a focused control wholly between the app bar and the foot bar on a short screen"` — 640×360 and 639×360, List view with a last action, and One card with all three lines: same check against the app bar's bottom and the bar's top.
- The two focus cases above also walk back with Shift+Tab from the last row, which is what brings a control in from under the summary.
- `"can fail: without scroll margins a row control hides under the bar, and walking back under the summary"` — with each margin set to 0 in turn.

`DeckShape.md` gains: in build mode the hatched part is proxies and planned cards, legend "Not held N", `c-curve--mini`.

**Implements:** FR-3, FR-4 | **Satisfies:** AC-3.9, AC-3.10, AC-4.4, AC-7.3
**Depends on:** T5, T6, T7
**Wave:** 1

### Task T9: The design system's rules

**Files:** Modify `docs/design-system/README.md`, `docs/specs/README.md` (only the 164 row's Plan cell, to `present`).

**Interfaces:**
- Consumes: the class names and documents above.
- Produces: nothing later tasks use.

Changes, small and local:
- Decks section: a "Build mode" part with the rules (mode of the deck page, "Build"/"Done", reading page unchanged, buttons take every action, swipe only browses with Previous and Next, 44px), and vocabulary: build mode, cut, cuts place ("Cuts go to …"), planned (never counted as owned), "To pull", "To get", pull list. Say what is drawn and not yet built.
- Charts rule: add "In a deck's curve the hatched part is every slot not held, proxies and planned cards together; the split is given in text."
- Households section: the household forms of spec decision 25.
- Components: add the new documents to the current set, and an "App additions (spec 164, in `wyrms_hoard/additions.css`)" paragraph listing classes per document.

**Test cases:**
- `reading check` — Given the README, when AC-1.1 to AC-1.4 are read against it, then each statement is found; the lines are quoted in `verification.md` by T10.

**Implements:** FR-1 | **Satisfies:** AC-1.1 to AC-1.4
**Depends on:** T8
**Wave:** 1

## Wave 2: Integration Verification

### Task T10: Screenshots and verification (the controller, not an implementer)

**Implements:** FR-8 and all | **Satisfies:** AC-8.1, AC-8.2, AC-8.4, all
**Depends on:** all earlier tasks
**Wave:** 2
**Files:** Create `docs/specs/164-deck-builder-design-system/verification.md`, `…/screenshots/`. A throwaway spec under `spec/system/zz_164_screenshots_spec.rb`, deleted before committing.

**Interfaces:**
- Consumes: the previews.
- Produces: screenshots and figures.

**Test cases:**
- Every preview at viewports 360, 390 and 1280, light and dark: `scrollWidth <= clientWidth`; at 360 the smallest button height; screenshots of 390 and 1280 in both themes; one crop with the Proxy, To pull, To get and Borrowed tags side by side in both themes.
- Look at every screenshot against its mock-up; fix what is wrong.
- Search `app/views app/helpers app/javascript` for each class of `CLASSES` → no match (AC-8.4).
- With the coordinator's slot: the full `bin/ci` → 0 failures.
