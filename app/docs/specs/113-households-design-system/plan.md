# Implementation Plan: Design System: Households

**Goal:** The rules, markup, CSS, previews and browser proof the households pages (#381 to #389) are built from, with no household behaviour.
**Spec:** docs/specs/113-households-design-system/spec.md
**Decisions:** docs/adr/0030-a-household-is-a-group-of-accounts.md (read only; no new ADR)
**Created:** 2026-12-24

## Global Constraints

- All UI follows `docs/design-system/`: token variables and `c-*` classes only; no hex, no new font, no token change, no new icon file.
- No view, helper, controller, model, JavaScript, config, db or lib change: the diff against the merge base under `app/app/{views,helpers,controllers,models,javascript}`, `app/config`, `app/db`, `app/lib` stays empty (AC-5.3).
- Don't edit a shipped spec. Sample names only (Ada, Sam, Noor; Sol Ring C21 · 263; Goblins; 31 December 2026), and say so in each document.
- Words come from spec decisions 8 and 9, copied exactly: curly double quotes and straight apostrophes, as the app writes them (“Goblins”, Ada's).
- No RSpec over prose (`.claude/rules/testing.md`).
- Text for the pending questions (decisions 3, 5, 9, 10) is written as the spec recommends and marked "(pending Qn)" in the documents, one mark per point, so a ruling is one search.
- Suite: targeted `bin/rspec <files>` and `bin/ci checks` run at any time; a full `bin/ci` needs a slot from the coordinator. Never two test runs at once in this worktree. No push before Q1 to Q4 are ruled.
- One commit per task, `docs/git-convention.md`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`. One git operation per shell call.

## Review Focus

1. **A long unbroken name in the bar, a heading, a member row or the status line.** At a real page's 297px these push the page sideways. Pinned in T0: "keeps a 100-character household name…", "keeps the heading, a member row and a code…", "keeps a result line…".
2. **The new global status-line wrap breaks spec 105's control.** Pinned in T1: "scrolls the same status line sideways when main has no c-wishes" still passes with `overflow-wrap:normal` injected.
3. **A measure that cannot fail.** Every long-word example has a twin without the rule. Pinned in T0: the three "(the measure can fail)" examples.
4. **The documents saying different words from the spec's tables.** A households issue copies them. Pinned in T5: the word-by-word reading recorded in `verification.md`.

## Wave 0: Contracts and Stubs

### Task T0: The failing proof and guard

**Implements:** FR-2, FR-3
**Files:**
- Create: `app/spec/system/design_system_households_spec.rb`
- Modify: `app/spec/design_system_files_spec.rb` (a new `describe` after the wish list's), `app/spec/support/design_system_probe.rb` (four helpers)

**Interfaces:**
- Consumes: `DesignSystemProbe`, `NarrowFrame#open_in_viewport_frame(path, viewport:, ready:)`, `#within_narrow_frame`, `#page_fits_sideways?`.
- Produces: `DesignSystemProbe#insert_before_status(html) → void`, `#fill_status(html) → void`, `#add_style(css) → void`, `#content_right(selector = "main") → Float`; the markup contract below (classes `c-scope`, `c-scope--household`, `c-scope__form`, `c-scope__note`, `c-household`, `c-members`, `c-members__who`, `c-members__name`, `c-members__meta`, `c-code`), which T2 to T4 copy.

**Test cases:** the examples in the code.

**Depends on:** nothing
**Wave:** 0

Probe helpers, added to `spec/support/design_system_probe.rb`:

```ruby
  # Inserts markup where the collection switch goes: before the layout's `div#status`, a sibling before `main`.
  #
  # @param html [String] the markup
  # @return [void]
  def insert_before_status(html) = page.execute_script("document.getElementById('status').insertAdjacentHTML('beforebegin', arguments[0])", html)

  # Replaces what the layout's `div#status` holds, as a flash does.
  #
  # @param html [String] the status message's markup
  # @return [void]
  def fill_status(html) = page.execute_script("document.getElementById('status').innerHTML = arguments[0]", html)

  # Adds a style rule after the page's stylesheets: how an example takes a rule away to show its measure can fail.
  #
  # @param css [String] the rule
  # @return [void]
  def add_style(css) = page.execute_script("const s = document.createElement('style'); s.textContent = arguments[0]; document.head.append(s)", css)

  # Where an element's content ends: its right edge less its right padding, which is what a long word must stay inside.
  #
  # @param selector [String] a CSS selector; the first match is read
  # @return [Float] viewport pixels
  def content_right(selector = "main") = box(selector)["right"] - computed(selector, "padding-right").first.to_f
```

`spec/system/design_system_households_spec.rb`:

```ruby
require "rails_helper"

# Spec 113: the households design, proved in headless Firefox on the app's own pages with the markup injected, since no
# household view exists. Widths are viewports: the body keeps its 8px margins, so 345px leaves 297px of content (the 360px
# phone less a classic scrollbar) and 361px leaves 313px. The stylesheets' `max-width:639px` answers the window with its
# scrollbar, so a viewport from 625px to 639px is "wide" to them: no example uses one.
RSpec.describe "Design system: households", type: :system do
  include DesignSystemProbe
  include CoarsePointer

  let(:user) { create(:user) }

  before { system_sign_in_as(user) }

  def house_svg = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/></svg>)

  # The bar as CollectionSwitch.md gives it, in the own or the household collection.
  def switch_html(household: false, name: "Ada’s household", label: "Household collection")
    note = household ? %(<p class="c-scope__note">#{name}. Changes here are seen by everyone in it.</p>) : ""
    %(<div class="c-scope#{' c-scope--household' if household}"><form class="c-scope__form" action="#" method="post">) +
      %(<div class="c-seg" role="group" aria-label="Collection"><button type="submit" name="kind" value="personal" aria-pressed="#{!household}">My collection</button>) +
      %(<button type="submit" name="kind" value="shared" aria-pressed="#{household}">#{house_svg}#{label}</button></div></form>#{note}</div>)
  end

  # Opens the Locations page, blank, in a frame whose viewport is `viewport` px wide, and yields inside it.
  def in_frame(viewport, classes: "c-main c-page")
    expect(open_in_viewport_frame(locations_path, viewport:, ready: "main")).to eq(viewport)
    within_narrow_frame do
      blank_host(classes:)
      yield
    end
  end

  # The buttons that are not read whole on one line: their own content is wider or taller than they are, or they end outside
  # the control or the bar's content.
  def cut_buttons
    limit = content_right(".c-scope")
    evaluate(<<~JS)
      const seg = document.querySelector(".c-scope .c-seg").getBoundingClientRect()
      return [ ...document.querySelectorAll(".c-scope .c-seg button") ].filter((button) => {
        const rect = button.getBoundingClientRect()
        return button.scrollWidth > button.clientWidth || button.scrollHeight > button.clientHeight ||
          rect.right > seg.right + 0.5 || rect.right > #{limit} + 0.5 || rect.left < seg.left - 0.5
      }).map((button) => button.textContent.trim())
    JS
  end

  describe "the collection switch (AC-1.2)" do
    [ 345, 361, 390, 640, 1280 ].each do |viewport|
      it "reads both buttons whole at a #{viewport}px viewport, with no sideways scroll", :aggregate_failures do
        in_frame(viewport) do
          insert_before_status(switch_html(household: true))
          expect(cut_buttons).to be_empty
          expect(page_fits_sideways?).to be(true)
          full = content_right(".c-scope") - box(".c-scope")["left"] - computed(".c-scope", "padding-left").first.to_f
          expect(box(".c-scope .c-seg")["width"]).to(viewport < 640 ? be_within(1).of(full) : be < full)
          expect(box(".c-scope .c-seg")["left"]).to be_within(0.5).of(box(".c-appbar__brand")["left"])
          expect(computed(".c-scope__note", "display")).to eq([ viewport < 640 ? "none" : "block" ])
          expect(box(".c-scope__note")["top"]).to be < box(".c-scope .c-seg")["bottom"] if viewport >= 640
        end
      end
    end

    it "keeps both buttons whole and 44px high under the coarse-pointer rules at 345px (the accessibility NFR)", :aggregate_failures do
      in_frame(345) do
        insert_before_status(switch_html(household: true))
        apply_coarse_rules(needs: [ { sheet: "additions", selector: ".c-btn--sm, .c-filter, .c-seg button" } ])
        expect(evaluate('return [ ...document.querySelectorAll(".c-scope button") ].map((b) => b.getBoundingClientRect().height)')).to all(be >= 44)
        expect(cut_buttons).to be_empty
        expect(page_fits_sideways?).to be(true)
      end
    end

    it "cuts a button whose label is far longer (the measure can fail)" do
      in_frame(345) do
        insert_before_status(switch_html(label: "Household collection of the whole family"))
        expect(cut_buttons).not_to be_empty
      end
    end

    [ 640, 1280 ].each do |viewport|
      it "keeps a 100-character household name with no space inside the bar at #{viewport}px", :aggregate_failures do
        in_frame(viewport) do
          insert_before_status(switch_html(household: true, name: "H" * 100))
          expect(page_fits_sideways?).to be(true)
          expect(box(".c-scope__note")["right"]).to be <= content_right(".c-scope") + 0.5
        end
      end
    end

    it "scrolls sideways with the same name when the note may not break (the measure can fail)" do
      in_frame(640) do
        add_style(".c-scope__note { overflow-wrap:normal !important }")
        insert_before_status(switch_html(household: true, name: "H" * 100))
        expect(page_fits_sideways?).to be(false)
      end
    end

    it "gives the same markup no ground without the block's class (the colour measure can fail)" do
      visit locations_path
      insert_before_status(switch_html.gsub("c-scope", "x-scope"))
      expect(computed(".x-scope", "background-color")).to eq([ "rgba(0, 0, 0, 0)" ])
    end

    %w[light dark].each do |name|
      it "takes token colours in both states in the #{name} theme (AC-1.3)", :aggregate_failures do
        visit locations_path
        theme(name)
        insert_before_status(switch_html)
        expect(computed(".c-scope", "background-color")).to eq([ token("--surface-raised") ])
        expect(computed(".c-scope [aria-pressed='true']", "background-color", "color")).to eq([ token("--brand"), token("--on-brand") ])
        page.execute_script("document.querySelector('.c-scope').remove()")
        insert_before_status(switch_html(household: true))
        expect(computed(".c-scope", "background-color")).to eq([ token("--brand-tint") ])
        expect(computed(".c-scope__note", "color")).to eq([ token("--ink") ])
        expect(computed(".c-scope [aria-pressed='true']", "background-color", "color")).to eq([ token("--brand"), token("--on-brand") ])
      end

      # No new rule: the ring is `components.css`'s own `.c-seg button:focus-visible`, so this passes before the block exists.
      it "rings each button from the keyboard in the #{name} theme (AC-1.3)", :aggregate_failures do
        visit locations_path
        theme(name)
        insert_before_status(%(<a id="before" href="#">Before</a>) + switch_html)
        find("#before").send_keys(:tab)
        ring = -> { evaluate("const style = getComputedStyle(document.activeElement); return [ document.activeElement.value, style.outlineStyle, style.outlineColor ]") }
        expect(ring.call).to eq([ "personal", "solid", token("--focus") ])
        find(".c-scope [value='personal']").send_keys(:tab)
        expect(ring.call).to eq([ "shared", "solid", token("--focus") ])
      end
    end
  end

  describe "a household page (AC-2.3)" do
    def page_html
      %(<div class="c-pagehead"><div><h1 class="c-pagehead__title">#{'H' * 100}</h1></div></div>) +
        %(<ul class="c-list c-members"><li><div class="c-members__who"><span class="c-members__name">#{'M' * 100} <span class="c-list__meta">(you)</span></span>) +
        %(<span class="c-members__meta"><span class="c-tag">Manager</span> <span class="c-list__meta">joined 12 December 2026</span></span></div>) +
        %(<details class="c-menu"><summary class="c-btn c-btn--ghost c-btn--sm c-btn--icon" aria-label="Actions">…</summary></details></li></ul>) +
        %(<p class="c-code">#{'K' * 32}</p>) +
        %(<section class="c-confirm"><h1 class="c-pagehead__title">Remove #{'M' * 100} from #{'H' * 100}?</h1><p>#{'M' * 100} keeps their own collection.</p>) +
        %(<div class="c-form__actions"><form class="button_to" method="post" action="#"><button class="c-btn c-btn--danger" type="submit">Remove #{'M' * 100}</button></form>) +
        %(<a class="c-btn c-btn--secondary" href="#">Make #{'M' * 100} a manager</a></div></section>)
    end

    [ 345, 361 ].each do |viewport|
      it "keeps the heading, a member row and a code inside a #{viewport}px page", :aggregate_failures do
        in_frame(viewport, classes: "c-main c-page c-household") do
          add_to_main(page_html)
          expect(page_fits_sideways?).to be(true)
          [ ".c-pagehead__title", ".c-members__name", ".c-members .c-menu", ".c-code", ".c-confirm h1", ".c-confirm p",
            ".c-confirm button", ".c-confirm a" ].each do |part|
            expect(box(part)["right"]).to be <= content_right + 0.5
          end
        end
      end
    end

    it "scrolls the same page sideways without the block's class on main (the measure can fail)" do
      in_frame(345) do
        add_to_main(page_html)
        expect(page_fits_sideways?).to be(false)
      end
    end

    { "a member row" => /c-(members__\w+|members)\b/, "a code" => /c-(code)\b/ }.each do |part, classes|
      it "scrolls sideways when #{part} loses its class (the measure can fail)" do
        in_frame(345, classes: "c-main c-page c-household") do
          add_to_main(page_html.gsub(classes, 'x-\1'))
          expect(page_fits_sideways?).to be(false)
        end
      end
    end
  end

  describe "a result line (AC-3.3)" do
    def sentence
      "Moved 2 × #{'N' * 141} (C21 · 263) to the household collection, #{'D' * 60} › #{'Z' * 60}, and 1 is still in your collection."
    end

    # The two shapes `shared/status_message` renders: a plain line, and a line with its Undo.
    def message_html = %(<p class="c-status__message">#{sentence}</p>)

    def action_html
      %(<div class="c-status__message c-status__message--action"><span>#{sentence}</span>) +
        %(<form class="c-status__action" method="post" action="#"><button class="c-btn c-btn--secondary c-btn--sm" type="submit">Undo</button></form></div>)
    end

    [ 345, 361 ].each do |viewport|
      it "keeps a result line naming a long card and zone inside the status message at #{viewport}px", :aggregate_failures do
        in_frame(viewport) do
          fill_status(message_html)
          expect(page_fits_sideways?).to be(true)
          expect(box("#status .c-status__message")["right"]).to be <= viewport
          fill_status(action_html)
          expect(page_fits_sideways?).to be(true)
          expect(box("#status .c-status__message span")["right"]).to be <= box("#status .c-status__message")["right"]
          expect(box("#status .c-status__action .c-btn")["right"]).to be <= box("#status .c-status__message")["right"]
        end
      end
    end

    it "scrolls the same line sideways when the message may not break (the measure can fail)" do
      in_frame(345) do
        add_style(".c-status__message { overflow-wrap:normal !important }")
        fill_status(message_html)
        expect(page_fits_sideways?).to be(false)
      end
    end
  end
end
```

`spec/design_system_files_spec.rb`, a new `describe` inside the outer one, after the wish list's:

```ruby
  # Spec 113 (the households design): one block of additions.css under a heading of its own, before the reduced-motion block.
  describe "the households block (spec 113)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }

    def households_block
      expect(additions.scan("/* ---------- Households (spec 113)").size).to eq(1)
      additions[%r{/\* -+ Households \(spec 113\).*?(?=\n\n/\* -|\z)}m]
    end

    def rules = households_block.gsub(%r{/\*.*?\*/}m, "")

    it "keeps tokens only, with no colour literal, quote or !important (AC-5.2)", :aggregate_failures do
      expect(rules).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|["']|!important/i)
      expect(rules.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
    end

    it "sets box-sizing:border-box on each rule that sets a size" do
      sizing = rules.scan(/([^{}]+)\{([^{}]*)\}/).select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
      offenders = sizing.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map { it.first.strip }
      expect(offenders).to be_empty, "Sized with no box-sizing:border-box: #{offenders.join(' | ')}"
    end

    it "cites none of the specs whose guards count their number in the file, and comes before the reduced-motion block", :aggregate_failures do
      expect(households_block).not_to match(/spec (?:019|021|023|087|101)\b/)
      expect(additions.index("Households (spec 113)")).to be < additions.index("Reduced motion, app-wide (spec 080")
    end
  end
```

Run `bin/rspec spec/system/design_system_households_spec.rb spec/design_system_files_spec.rb`. Expected red: the three guard examples and every system example that asserts the block (the switch's widths, the coarse floor, the household name in the bar, the colours, the page and status-line wraps). Expected green before the CSS: the "(the measure can fail)" examples and the two ring examples. Commit with T1 (a red commit would fail `bin/ci` at its own SHA only; keep the pair as two commits, `test(113): …` then `feat(113): …`).

## Wave 1: CSS

### Task T1: The households block

**Files:**
- Modify: `app/app/assets/stylesheets/wyrms_hoard/additions.css` (new block directly above the "Reduced motion, app-wide" heading)
- Modify: `app/spec/system/design_system_wish_list_spec.rb` (the control "scrolls the same status line sideways when main has no c-wishes" calls `add_style(".c-status__message { overflow-wrap:normal !important }")` inside its `in_wishes_frame` block, before `fill_status`; the file's private `fill_status` and `content_right` go, the probe's replace them)

**Interfaces:**
- Consumes: T0's markup contract and probe helpers.
- Produces: the block "Households (spec 113)".

**Rules the block holds** (spec decision 12; comment each non-obvious one with its reason):
- `.c-scope`: flex, wrapping, centred, gap `space-2`/`space-4`, padding `space-2`/`space-8`, bottom border `line`, ground `surface-raised`; `.c-scope--household` ground `brand-tint`; `.c-scope__form`: flex, no margin.
- `.c-scope .c-seg button`: content centred, one line (`white-space:nowrap`).
- `.c-scope__note`: `flex:1 1 0` (it sits beside the control from 640px and wraps there), no margin, `min-width:0`, `overflow-wrap:anywhere`, 13px/18px sans, `ink`.
- Below 640px of the viewport: padding `space-2`/`space-4`; form and seg `width:100%` with `box-sizing:border-box`; buttons `flex:1 1 auto` with padding `0 space-2`; the note `display:none`.
- `.c-household`: `.c-pagehead > div` shrinks; `.c-pagehead__title`, `.c-confirm :is(h1, p)` and `p` break inside a word.
- `.c-members`: `.c-members__who` a column that grows and shrinks (`flex:1 1 auto; min-width:0`), gap `space-1`; `.c-members__name` breaks inside a word; `.c-members__meta` a wrapping row, centred, gap `space-2`.
- Confirmation buttons that hold a name: `.c-household .c-confirm .c-form__actions > *` shrinks (`min-width:0; max-width:100%`), and `.c-household .c-confirm .c-btn` wraps (`height:auto; min-height:36px; max-width:100%; white-space:normal; overflow-wrap:anywhere`), both with `box-sizing:border-box`; under `(pointer: coarse)` that button's `min-height` is `var(--touch-floor)`, since the 36px would otherwise beat the export's floor.
- `.c-code`: no margin, 600 30px/36px mono, `letter-spacing:.08em`, `ink`, breaks inside a word.
- `.c-status__message { overflow-wrap:anywhere; }`, unscoped, with the comment that spec 105's scoped rule is now redundant and stays.

**Test cases:** T0's examples all pass; `spec/system/design_system_wish_list_spec.rb` and `spec/system/small_controls_touch_floor_spec.rb` pass unchanged otherwise.

**Implements:** FR-2, FR-3 | **Satisfies:** AC-1.2, AC-1.3, AC-2.3, AC-3.3, AC-5.2
**Depends on:** T0
**Wave:** 1

## Wave 2: The component documents and previews

Each task writes a document in the shape of `components/WishRow.md` or `ConfirmPage.md` (what it is, markup, rules, preview link, which issue builds it) and previews in the shape of `previews/WishlistPage.html` (the same stylesheet links, `data-theme` on `html`, the live head, the six-link header of spec 105 with "Household" first in the account menu) and, for a phone preview, `WishlistPagePhone.html`. The markup is T0's contract.

### Task T2: CollectionSwitch

**Files:**
- Create: `app/docs/design-system/components/CollectionSwitch.md`, `app/docs/design-system/previews/CollectionSwitch.html`

**Interfaces:** Consumes: T0's markup. Produces: the document T5 links.

**Test cases:**
- `the document` — Given spec decisions 1 to 5 and 2's Export link (it carries the kind; a mismatch gives the alert and no file), when read, then both states' markup, that sample URLs are not contracts, pages that carry the bar (with the scanner's "Adding to" forms), when households show, the landing table row for row, the drawn-for rule and its alert both ways, `return_to`, the 404 for a record of the other collection, and the "Working in:" menu line are there.
- `the preview` — Given 1280px and a 390px frame, both themes, when opened, then both states, a household of one's page with no bar and a result line under the bar show, with no sideways scroll.

**Implements:** FR-1 | **Satisfies:** AC-1.1, AC-1.4, AC-4.2
**Depends on:** T1
**Wave:** 2

### Task T3: HouseholdPage

**Files:**
- Create: `app/docs/design-system/components/HouseholdPage.md`, `app/docs/design-system/previews/HouseholdPage.html`, `HouseholdPagePhone.html`
- Modify: `app/docs/design-system/components/ConfirmPage.md` (a change that needs confirming but destroys nothing takes the primary button)

**Interfaces:** Consumes: T0's markup. Produces: the document T5 links.

**Test cases:**
- `the document` — Given decisions 6 to 8, when read, then the four states' markup, Rename, the five household confirmations, the first two refusals, both code errors and the household result lines are word for word the spec's, each part naming its issue (#381, #382, #383; Rename: no issue yet). It also says a household action names a member by a user id looked up in the signed-in user's household (another household's is a 404; #382 amends `multi-tenancy.md`) and that sample URLs are not contracts.
- `the previews` — Given 1280px and 390px, both themes, when opened, then every part of AC-2.2 is drawn as a captioned part, with no sideways scroll.

**Implements:** FR-1 | **Satisfies:** AC-2.1, AC-2.2, AC-2.4, AC-4.2
**Depends on:** T1
**Wave:** 2

### Task T4: MoveBetweenCollections

**Files:**
- Create: `app/docs/design-system/components/MoveBetweenCollections.md`, `app/docs/design-system/previews/MoveBetweenCollections.html`, `MoveBetweenCollectionsPhone.html`

**Interfaces:** Consumes: T0's markup; `lots/moves/new.html.erb` and `collections/moves/new.html.erb` (the form shapes to follow). Produces: the document T5 links.

**Test cases:**
- `the document` — Given decisions 8, 10 and 11, when read, then the row menu item, the move page both ways, the bulk button and page, the deck menu item, confirmation (under `c-decks`, plus `c-household` for its buttons) and two refusals, the field errors and result lines are word for word, and it says a move names its destination by direction and its place by an id looked up in the destination account.
- `the previews` — Given 1280px and 390px, both themes, when opened, then every part of AC-3.2 is drawn, the deck refusals too, with no sideways scroll.

**Implements:** FR-1 | **Satisfies:** AC-3.1, AC-3.2, AC-4.2
**Depends on:** T1
**Wave:** 2

## Wave 3: The rules and the neighbouring documents

### Task T5: README and the other documents

**Files:**
- Modify: `app/docs/design-system/README.md` (Who it's for, Color, Mobile and Hotwire, Navigation, a new "Households (spec 113)" section after Decks, Components, "App additions (spec 113)", Iconography)
- Modify: `app/docs/design-system/components/AppHeader.md`, `MorePage.md`, `AdminUsers.md`, `CollectionPage.md`, `CollectionPagePhone.md`, `Scanner.md`, `BulkForm.md`, `DeckPage.md`, `ItemPage.md`, `StatusAction.md`, `Menu.md`, `StatusMessage.md` (the wrap is now every page's), `WishlistPage.md` and `GotIt.md` (their wrap note says it is global since spec 113)
- Modify: `app/docs/design-system/previews/MorePage.html` (a Household row after Wishlist, before Currency; "Household" first in its account menu)

**Interfaces:** Consumes: the three documents' names (T2 to T4).

**Test cases:**
- `the README` — Given AC-4.1, when read, then each of its clauses is there, "App additions (spec 113)" names the global status-line wrap, with "Who it's for" reading exactly the spec's sentences.
- `each neighbouring document` — Given AC-4.3, when read, then it says in a line or two what households add and which issue builds it.
- `the words` — Given decision 9's table, when the three documents and previews are searched for family, group, team, admin, owner, personal collection, private collection, shared collection, user, transfer, share, give, invite link, kick and hand over, then none names its thing with one (a word meaning something else is listed in `verification.md`).

**Implements:** FR-1 | **Satisfies:** AC-4.1, AC-4.2, AC-4.3
**Depends on:** T2, T3, T4
**Wave:** 3

## Wave 4: Integration Verification

### Task T6: Screenshots and verification

**Files:**
- Create: `app/docs/specs/113-households-design-system/verification.md`, `screenshots/*.png`

**Interfaces:** Consumes: every earlier task.

**Test cases:**
- `the screenshots` — Given each file and width below, in both themes, when looked at, then no part is clipped or scrolls sideways and it matches the document.
- `the branch` — Given the finished branch, when the four spec files and `bin/ci checks` run, then all pass, and the AC-5.3 diff names only `additions.css`.

**Implements:** All FRs | **Satisfies:** All ACs, AC-5.1, AC-5.3
**Depends on:** All earlier waves
**Wave:** 4

- Shoot, light and dark, with a script in the scratchpad (headless Firefox; 390px in an iframe): `CollectionSwitch.html`, `HouseholdPage.html`, `MoveBetweenCollections.html` at 1280px; `CollectionSwitch.html`, `HouseholdPagePhone.html`, `MoveBetweenCollectionsPhone.html` at 390px; `MorePage.html` at both. Look at every image before recording a verdict.
- Run `bin/rspec spec/system/design_system_households_spec.rb spec/system/design_system_wish_list_spec.rb spec/design_system_files_spec.rb spec/system/small_controls_touch_floor_spec.rb` and `bin/ci checks`; quote the counts.
- AC-5.3: `git diff --stat $(git merge-base HEAD origin/main) -- app config db lib` from `app/` lists only `app/assets/stylesheets/wyrms_hoard/additions.css`.
- A verdict per acceptance criterion with its evidence.
- Commit: `docs(113): verification and screenshots`.

The full `bin/ci` runs at the push, with a slot, after Q1 to Q4 are ruled.
