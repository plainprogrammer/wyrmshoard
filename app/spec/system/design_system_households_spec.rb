require "rails_helper"

# Spec 113: the households design, proved in headless Firefox on the app's own pages with the markup injected, apart from
# the household views that specs 120 and later build. Widths are viewports: the body keeps its 8px margins, so 345px leaves 297px of content (the 360px
# phone less a classic scrollbar) and 361px leaves 313px. The stylesheets' `max-width:639px` answers the window with its
# scrollbar, so a viewport from 625px to 639px is "wide" to them: no example uses one.
RSpec.describe "Design system: households", type: :system do
  include DesignSystemProbe
  include CoarsePointer

  let(:user) { create(:user) }

  before { system_sign_in_as(user) }

  def house_svg = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"/><path d="M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/></svg>)

  # The bar as CollectionSwitch.md gives it, in the own or the household collection.
  def switch_html(household: false, name: "Ada's household", label: "Household collection")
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

  # Whether an element's content is wider than the element itself. A block's box never passes its container, so its box
  # alone cannot show text that sticks out of it.
  def overflowing?(selector) = evaluate("const el = document.querySelector(#{selector.to_json}); return el.scrollWidth > el.clientWidth")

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
            expect(overflowing?(part)).to be(false), "#{part} holds more than its own width"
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

    it "scrolls sideways when a member row loses its class (the measure can fail)" do
      in_frame(345, classes: "c-main c-page c-household") do
        add_to_main(page_html.gsub(/c-(members__\w+|members)\b/, 'x-\1'))
        expect(page_fits_sideways?).to be(false)
      end
    end

    # On a household page `.c-household p` wraps the code too, so `c-code`'s own wrap is measured without the block's class.
    it "keeps a code inside the page by its own rule, and not without that rule (the measure can fail)", :aggregate_failures do
      in_frame(345) do
        add_to_main(%(<p class="c-code">#{'K' * 32}</p>))
        expect(page_fits_sideways?).to be(true)
        add_style(".c-code { overflow-wrap:normal !important }")
        expect(page_fits_sideways?).to be(false)
      end
    end
  end

  # A member row is in a `c-list`, whose link rule would otherwise recolour the menu's links; and `c-section` sets no space
  # of its own, so the household page gives its sections the README's `space-6`.
  describe "a household page's menu and sections" do
    def menu_html
      %(<ul class="c-list c-members"><li><div class="c-members__who"><span class="c-members__name">Sam</span></div>) +
        %(<details class="c-menu" open><summary class="c-btn c-btn--ghost c-btn--sm c-btn--icon" aria-label="Actions for Sam">…</summary>) +
        %(<div class="c-menu__list"><a class="c-menu__item" id="make" href="#">Make manager</a><div class="c-menu__sep"></div>) +
        %(<a class="c-menu__item c-menu__item--danger" id="remove" href="#">Remove from household</a></div></details></li></ul>)
    end

    %w[light dark].each do |name|
      it "draws a member's menu in the menu's own colours, not the list's link colour, in the #{name} theme", :aggregate_failures do
        visit locations_path
        blank_host(classes: "c-main c-page c-household")
        theme(name)
        add_to_main(menu_html)
        expect(computed("#make", "color", "font-weight")).to eq([ token("--ink"), "400" ])
        expect(computed("#remove", "color", "font-weight")).to eq([ token("--danger"), "400" ])
      end
    end

    it "draws the account menu's collection line as muted text, with no pointer and no hover ground", :aggregate_failures do
      visit locations_path
      add_to_main(%(<details class="c-menu" open><summary aria-label="Account">A</summary><div class="c-menu__list"><span class="c-menu__note" id="where">Working in: My collection</span></div></details>))
      expect(computed("#where", "color", "display")).to eq([ token("--ink-muted"), "block" ])
      find("#where").hover
      expect(computed("#where", "background-color", "cursor")).to eq([ "rgba(0, 0, 0, 0)", "auto" ])
    end

    it "underlines no menu item under the pointer, though the list's links underline", :aggregate_failures do
      visit locations_path
      blank_host(classes: "c-main c-page c-household")
      add_to_main(menu_html)
      find("#make").hover
      expect(computed("#make", "text-decoration-line")).to eq([ "none" ])
      find("#remove").hover
      expect(computed("#remove", "text-decoration-line")).to eq([ "none" ])
    end

    def confirm_html
      %(<section class="c-confirm"><h1 class="c-pagehead__title">Move Goblins?</h1><div class="c-form__actions">) +
        %(<form class="button_to" method="post" action="#"><button class="c-btn c-btn--primary" type="submit">Move deck</button></form></div></section>)
    end

    { "c-main c-page c-household" => 36, "c-main c-page c-decks c-household" => 44 }.each do |classes, height|
      it "keeps a one-line confirmation button #{height}px high on a page with #{classes.split.last(classes.split.size - 2).join(' and ')}" do
        visit locations_path
        blank_host(classes:)
        add_to_main(confirm_html)
        expect(box(".c-confirm button")["height"]).to be_within(0.5).of(height)
      end
    end

    it "sets a household page's plain paragraphs in the body style, space-2 under a section's title and above what follows", :aggregate_failures do
      visit locations_path
      blank_host(classes: "c-main c-page c-household")
      add_to_main(%(<section class="c-section"><h2 class="c-section__title">Leave</h2><p id="words">You keep your own collection.</p><p id="action">Leave</p></section>))
      expect(computed("#words", "font-size", "line-height")).to eq(%w[15px 22px])
      expect(box("#words")["top"] - box(".c-section__title")["bottom"]).to be_within(0.5).of(8)
      expect(box("#action")["top"] - box("#words")["bottom"]).to be_within(0.5).of(8)
    end

    it "keeps a paragraph under the page head space-2 from it, so a button in it does not touch the stats line" do
      visit locations_path
      blank_host(classes: "c-main c-page c-household")
      add_to_main(%(<div class="c-pagehead"><div><h1 class="c-pagehead__title">Ada's household</h1></div></div><p id="rename">Rename</p>))
      expect(box("#rename")["top"] - box(".c-pagehead")["bottom"]).to be_within(0.5).of(8)
    end

    def sections_html
      %(<div class="c-pagehead"><div><h1 class="c-pagehead__title">Ada's household</h1></div></div>) +
        %(<section class="c-section" id="members"><h2 class="c-section__title">Members</h2><ul class="c-list"><li>Ada</li></ul></section>) +
        %(<section class="c-section" id="leave"><h2 class="c-section__title">Leave</h2></section>)
    end

    it "separates the head and the sections by space-6, and a section's title from its content by space-2", :aggregate_failures do
      visit locations_path
      blank_host(classes: "c-main c-page c-household")
      add_to_main(sections_html)
      expect(box("#members")["top"] - box(".c-pagehead")["bottom"]).to be_within(0.5).of(24)
      expect(box("#leave")["top"] - box("#members")["bottom"]).to be_within(0.5).of(24)
      expect(box("#members .c-list")["top"] - box("#members .c-section__title")["bottom"]).to be_within(0.5).of(8)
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
          expect(overflowing?("#status .c-status__message")).to be(false)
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
