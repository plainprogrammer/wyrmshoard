require "rails_helper"

# Spec 105: the wish list's design, proved in headless Firefox on the app's own pages. The six-link header is the live
# header (spec 110 added Wishlist), measured in a narrow frame at the widths of AC-4.2.
RSpec.describe "Design system: the wish list", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }

  before { system_sign_in_as(user) }

  # Spec 105 decision 10: six links first fit beside the text wordmark at F = 770px (the frame's width, scrollbar included,
  # which is what the header's media queries answer); the text returns from W = F + 25px.
  describe "a header with six links (AC-4.2, AC-4.3)" do
    # Opens the live header in a frame `width` px wide with any extra links cloned in, and yields its fit and its logo.
    def six_link_header(width, extra: [])
      open_in_narrow_frame(collection_path, width:, ready: ".c-appbar__nav", height: 1200)
      within_narrow_frame do
        add_nav_links(*extra)
        found = header_fit
        yield found, logo
      end
    end

    [ 640, 700, 794, 795, 796, 1280 ].each do |width|
      it "six links fit at #{width}px, with the #{width < 795 ? 'mark' : 'text wordmark'}", :aggregate_failures do
        six_link_header(width) do |found, shown|
          expect(found["links"]).to eq(6)
          expect(found["lines"]).to eq(1)
          expect(header_fits?(found)).to be(true)
          expect(shown).to eq(width < 795 ? { "wordmark" => false, "mark" => true } : { "wordmark" => true, "mark" => false })
        end
      end
    end

    [ 640, 1280 ].each do |width|
      it "five links keep their padding and fit as before at #{width}px", :aggregate_failures do
        open_in_narrow_frame(collection_path, width:, ready: ".c-appbar__nav", height: 1200)
        within_narrow_frame do
          page.execute_script("document.querySelector('.c-appbar__nav a[href=\"#{wishes_path}\"]').remove()") # five links, as before spec 110
          expect(header_fit["links"]).to eq(5)
          expect(header_fits?(header_fit)).to be(true)
          expect(computed(".c-appbar__nav a", "padding-left", "padding-right")).to eq(%w[12px 12px])
        end
      end
    end

    it "six links take the tighter padding", :aggregate_failures do
      six_link_header(1280) do |found, _shown|
        expect(found["links"]).to eq(6)
        expect(computed(".c-appbar__nav a", "padding-left", "padding-right")).to eq(%w[8px 8px])
      end
    end

    it "a seventh link does not fit at 640px (the measure can fail)", :aggregate_failures do
      six_link_header(640, extra: [ "Trade binder" ]) do |found, _shown|
        expect(found["links"]).to eq(7)
        expect(header_fits?(found)).to be(false)
      end
    end
  end

  # The wish row's CSS (spec 105 FR-1): the row's markup is added to the Locations page's blank `main`, inside a `.c-collection`
  # wrapper of a set width, as `design_system_deck_components_spec.rb` does for the deck components. Every control is the same
  # markup with `c-wish` renamed, so no rule of the block can answer it.
  describe "the wish row" do
    before do
      visit locations_path
      blank_host(classes: "c-main c-page c-wishes")
    end

    def icon_svg(path) = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">#{path}</svg>)

    def dots_svg = %(<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="5" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="19" cy="12" r="1.8"/></svg>)

    def row_image(image) = image ? %(<a class="c-wish__image" href="#" tabindex="-1" aria-hidden="true"><img src="#{card_picture(56, 78)}" alt="" width="56" height="78"></a>) : %(<span class="c-wish__image" aria-hidden="true"></span>)

    # The prices block: `market` and `pay` are the figures (nil leaves the line out), `tag` the success badge.
    def row_prices(market, pay, tag)
      lines = []
      lines << %(<span class="c-wish__market">Market <span class="is-data">#{market}</span></span>) if market
      lines << %(<span class="c-wish__pay">You'd pay <span class="is-data">#{pay}</span></span>) if pay
      lines << %(<span class="c-badge c-badge--success">#{icon_svg('<path d="m5 12 5 5 9-10"/>')}At or under your price</span>) if tag
      %(<div class="c-wish__prices">#{lines.join(' ')}</div>)
    end

    def row_menu(label)
      items = %(<a class="c-menu__item" href="#">Got it</a><a class="c-menu__item" href="#">Edit</a><div class="c-menu__sep"></div><a class="c-menu__item c-menu__item--danger" href="#">Remove</a>)
      %(<details class="c-menu c-wish__menu" data-controller="menu"><summary class="c-btn c-btn--ghost c-btn--sm c-btn--icon" aria-label="Actions for #{label}">#{dots_svg}</summary><div class="c-menu__list">#{items}</div></details>)
    end

    # One wish row in a `ul.c-wishlist`, the markup WishRow.md gives: the Sol Ring of spec 105 decision 4 unless told otherwise.
    def wish_row(name: "Sol Ring", printing: "C21 · 263 · Foil", retired: false, want: "1", own: "0", note: "Note: for the cube",
                 market: "$3.10", pay: "$4.00", tag: true, image: true)
      shown = retired ? printing.sub(/ · (Non)?[Ff]oil\z/) { %( · <span class="c-tag">Retired</span>#{Regexp.last_match(0)}) } : printing
      printing_line = %(<span class="c-wish__printing">#{shown}</span>)
      counts = %(<span class="c-wish__counts">Want <span class="is-data">#{want}</span> · You own <span class="is-data">#{own}</span></span>)
      body = %(<div class="c-wish__body"><a class="c-wish__name" href="#">#{name}</a> #{printing_line} #{counts}#{%( <span class="c-wish__note">#{note}</span>) if note}</div>)
      %(<ul class="c-wishlist"><li class="c-wish">#{row_image(image)}#{body}#{row_prices(market, pay, tag)}#{row_menu("#{name}, #{printing}")}</li></ul>)
    end

    def place(width, html = wish_row) = add_to_main(wrap(width, html, container: "collection"))

    def laid_out = %w[image body prices menu].to_h { [ it, box(".c-wish__#{it}") ] }

    def part_selectors
      %w[.c-wish__image .c-wish__body .c-wish__name .c-wish__printing .c-wish__counts .c-wish__note .c-wish__prices
         .c-wish__market .c-wish__pay .c-badge .c-tag .c-wish__menu]
    end

    # The parts of the row that are cut or stick out of it: each part's own content wider than its box, or its box past the
    # row's edges. An inline part has no scroll width, so its box is what shows it (the control's unstyled name).
    def sticking_out(selectors = part_selectors, row: "li.c-wish")
      evaluate(<<~JS)
        const row = document.querySelector(#{row.to_json}).getBoundingClientRect()
        return #{selectors.to_json}.flatMap((selector) => [ ...document.querySelectorAll(selector) ].filter((el) => {
          const rect = el.getBoundingClientRect()
          return el.scrollWidth > el.clientWidth || rect.right > row.right + 0.5 || rect.left < row.left - 0.5
        }).map(() => selector))
      JS
    end

    def renamed(html) = html.gsub("c-wish", "c-plain")

    def renamed_parts = part_selectors.map { it.gsub("c-wish", "c-plain") }

    def one_line?(found)
      found.values.each_cons(2).all? { |left, right| left["right"] <= right["left"] + 0.5 } &&
        found.values.map { it["top"] }.max < found.values.map { it["bottom"] }.min
    end

    it "is one line from 640px of its container: thumbnail, body, prices and menu, left to right", :aggregate_failures do
      place(640)
      expect(one_line?(laid_out)).to be(true)
    end

    it "drops the prices under the body below 640px, the menu at the top end of the first line", :aggregate_failures do
      place(639)
      found = laid_out
      expect(one_line?(found)).to be(false)
      expect(found["image"]["top"]).to be_within(1).of(found["body"]["top"])
      expect(found["prices"]["top"]).to be >= found["body"]["bottom"] - 0.5
      expect(found["prices"]["left"]).to be_within(0.5).of(found["body"]["left"])
      expect(found["menu"]["top"]).to be_within(1).of(found["body"]["top"])
      expect(found["menu"]["right"]).to be_within(1).of(box("li.c-wish")["right"])
    end

    it "answers its container, not the window: the same row at 639px has the prices below in a window wider than 640px", :aggregate_failures do
      expect(page.evaluate_script("window.innerWidth")).to be >= 640
      place(639)
      expect(laid_out["prices"]["top"]).to be >= box(".c-wish__body")["bottom"] - 0.5
    end

    it "draws a name with no card page as text, not in a link's colour (spec 110 decision 5)", :aggregate_failures do
      place(640, wish_row(name: "Linked") + wish_row.sub(%(<a class="c-wish__name" href="#">Sol Ring</a>), %(<span class="c-wish__name">Sol Ring</span>)))
      ink = computed("li.c-wish", "color")
      expect(computed("span.c-wish__name", "color")).to eq(ink)
      expect(computed("a.c-wish__name", "color")).not_to eq(ink)
    end

    it "keeps a 141-character name and a 200-character note with no space inside a 313px row", :aggregate_failures do
      place(313, wish_row(name: "N" * 141, note: "w" * 200))
      expect(box("li.c-wish")["width"]).to be_within(0.5).of(313)
      expect(sticking_out).to be_empty
    end

    it "lets the same long row stick out of a row without the block's rules (the measure can fail)" do
      place(313, renamed(wish_row(name: "N" * 141, note: "w" * 200)))
      expect(sticking_out(renamed_parts, row: "li.c-plain")).to include(".c-plain__name", ".c-plain__note")
    end

    it "holds the widest figures, 9,999 wanted and a market price of $62,000.00, at 313px", :aggregate_failures do
      place(313, wish_row(name: "Force of Will", printing: "ALL · 28 · Nonfoil", want: "9,999", own: "1,204", note: nil,
                          market: "$62,000.00", pay: "$55,000.00", tag: false))
      expect(sticking_out).to be_empty
    end

    [ 313, 343, 639, 640 ].each do |width|
      it "reads the Sol Ring row whole in a #{width}px container, its tag and badge one line high and inside the row", :aggregate_failures do
        place(width, wish_row(retired: true))
        expect(sticking_out).to be_empty
        row = box("li.c-wish")
        { ".c-badge" => 22, ".c-tag" => 20 }.each do |selector, height|
          found = box(selector)
          expect(found["height"]).to be_within(0.5).of(height)
          expect(found["left"]).to be >= row["left"]
          expect(found["right"]).to be <= row["right"]
        end
      end
    end

    it "shows a thumbnail of other proportions whole, at full opacity, with no filter or blend", :aggregate_failures do
      place(640)
      give_card_pictures(".c-wish__image img", [ card_picture(40, 20) ])
      expect(computed(".c-wish__image img", "object-fit", "opacity", "filter", "mix-blend-mode")).to eq(%w[contain 1 none normal])
      slot = box(".c-wish__image")
      image = box(".c-wish__image img")
      expect(image["left"]).to be >= slot["left"]
      expect(image["top"]).to be >= slot["top"]
      expect(image["right"]).to be <= slot["right"]
      expect(image["bottom"]).to be <= slot["bottom"]
      expect(image["width"] / image["height"]).to be_within(0.02).of(2.0)
    end

    it "stretches the same thumbnail in a row without the rules (the measure can fail)" do
      place(640, renamed(wish_row))
      expect(computed(".c-plain__image img", "object-fit")).to eq([ "fill" ])
    end

    %w[light dark].each do |name|
      it "draws a missing image as a sunken 56px slot at the card's 63:88 ratio in the #{name} theme", :aggregate_failures do
        theme(name)
        place(640, wish_row(image: false))
        slot = box(".c-wish__image")
        expect(slot["width"]).to be_within(0.5).of(56)
        expect(slot["height"]).to be_within(1).of(56 * 88 / 63.0)
        expect(computed(".c-wish__image", "background-color", "border-top-width", "border-top-style", "border-top-color"))
          .to eq([ token("--surface-sunken"), "1px", "solid", token("--line") ])
      end
    end

    it "sets the figures in the mono family outside a table, which a row without the rules does not", :aggregate_failures do
      place(640)
      %w[.c-wish__counts .c-wish__market .c-wish__pay].each do |part|
        expect(computed("#{part} .is-data", "font-family").first).to include(mono_family)
      end
      place(640, renamed(wish_row))
      expect(computed(".c-plain__counts .is-data", "font-family").first).not_to include(mono_family)
    end

    # The keyboard's focus ring on what a row holds: tab from a link before it to the name, then to the menu's trigger.
    def ring = evaluate("const style = getComputedStyle(document.activeElement); return [ style.outlineStyle, style.outlineWidth, style.outlineColor ]")

    def active = evaluate("return document.activeElement.className")

    %w[light dark].each do |name|
      it "takes token colours and rings a link and the menu's trigger in the #{name} theme", :aggregate_failures do
        theme(name)
        add_to_main(%(<a id="before" href="#">Before</a>))
        place(640, wish_row(retired: true))
        expect(computed(".c-wish__name", "color")).to eq([ token("--brand") ])
        %w[printing counts note].each { |part| expect(computed(".c-wish__#{part}", "color")).to eq([ token("--ink-muted") ]) }
        %w[market pay].each { |part| expect(computed(".c-wish__#{part}", "color")).to eq([ token("--ink") ]) }
        expect(computed(".c-badge", "color")).to eq([ token("--success") ])

        find("#before").send_keys(:tab)
        expect(active).to eq("c-wish__name")
        expect(ring).to eq([ "solid", "2px", token("--focus") ])
        find(".c-wish__name").send_keys(:tab)
        expect(active).to include("c-btn")
        expect(ring).to eq([ "solid", "2px", token("--focus") ])
      end
    end

    it "mutes the words 'No market price' inside a row, which the export mutes only in a table", :aggregate_failures do
      place(640, %(<ul class="c-wishlist"><li class="c-wish"><div class="c-wish__prices"><span class="c-wish__market is-muted" id="none">No market price</span> <span class="c-wish__market" id="some">Market $3.10</span></div></li></ul>))
      expect(computed("#none", "color")).to eq([ token("--ink-muted") ])
      expect(computed("#some", "color")).to eq([ token("--ink") ])
    end

    it "mutes the card page's line, spaces it, sets its link in the link colour and rings the link", :aggregate_failures do
      add_to_main(%(<a id="before" href="#">Before</a><p class="c-wish__onlist" id="onlist">On <a href="#">your wishlist</a>: want 2</p><p id="plain">On <a href="#">your wishlist</a>: want 2</p>))
      expect(computed("#onlist", "color")).to eq([ token("--ink-muted") ])
      expect(computed("#onlist", "margin-top", "margin-bottom")).to eq(%w[-16px 0px])
      expect(computed("#onlist a", "color")).to eq([ token("--brand") ])
      expect(computed("#plain", "color")).not_to eq(computed("#onlist", "color"))
      find("#before").send_keys(:tab)
      expect(ring).to eq([ "solid", "2px", token("--focus") ])
    end
  end

  # The wish pages' class `c-wishes` and the status line (spec 105 FR-1): measured at a 361px viewport, which leaves 313px of
  # content once the body's 8px margins and the page's 16px gutters are taken off, the width the row's worst case is measured
  # at. (A 345px viewport, the 360px phone less a classic scrollbar, leaves 297px here: the body's margins are not in spec
  # 060's 313px.)
  describe "a page with the c-wishes class" do
    let(:long_word) { "B" * 60 }

    # Opens the Locations page in a frame whose viewport is 361px wide, empties its `main` (keeping `classes`) and adds `html`.
    def in_wishes_frame(html, classes: "c-main c-page c-wishes", &)
      expect(open_in_viewport_frame(locations_path, viewport: 361, ready: "main")).to eq(361)
      within_narrow_frame do
        blank_host(classes:)
        add_to_main(html)
        yield
      end
    end

    # Where main's content ends: its right edge less its padding, which is what a long word must stay inside.
    def content_right = box("main")["right"] - computed("main", "padding-right").first.to_f

    def heads_html
      title = %(<div class="c-pagehead"><div><h1 class="c-pagehead__title">#{'N' * 141}</h1></div></div>)
      confirm = %(<div class="c-confirm"><h1>Remove #{'N' * 141} from your wishlist?</h1><p>C21 · 263 · Foil, want 1. This removes the wish.</p></div>)
      title + confirm
    end

    it "wraps a long page title and a Remove heading inside a word", :aggregate_failures do
      in_wishes_frame(heads_html) do
        expect(page_fits_sideways?).to be(true)
        expect(box(".c-pagehead__title")["right"]).to be <= content_right + 0.5
        expect(box(".c-confirm h1")["right"]).to be <= content_right + 0.5
      end
    end

    it "scrolls the same heads sideways without the class (the measure can fail)" do
      in_wishes_frame(heads_html, classes: "c-main c-page") { expect(page_fits_sideways?).to be(false) }
    end

    def fields_html
      %(<form class="c-form"><div class="c-field"><p class="c-field__label">Location</p><p class="c-field__value">#{long_word}</p></div></form>)
    end

    it "keeps a read-only value and its label without a margin, the value breaking inside a word", :aggregate_failures do
      in_wishes_frame(fields_html) do
        expect(computed("p.c-field__label", "margin-top", "margin-bottom")).to eq(%w[0px 0px])
        expect(computed(".c-field__value", "margin-top", "margin-bottom")).to eq(%w[0px 0px])
        expect(page_fits_sideways?).to be(true)
      end
    end

    it "gives the same label and value a margin and a sideways scroll without the class (the measure can fail)", :aggregate_failures do
      in_wishes_frame(fields_html, classes: "c-main c-page") do
        expect(computed("p.c-field__label", "margin-top")).not_to eq([ "0px" ])
        expect(page_fits_sideways?).to be(false)
      end
    end

    def status_html(place)
      sentence = "Added 2 × Sol Ring (C21 · 263) to #{place}, and you still want 1."
      undo = %(<form class="c-status__action" method="post" action="#"><button class="c-btn c-btn--secondary c-btn--sm" type="submit">Undo</button></form>)
      %(<div class="c-status__message c-status__message--action"><span>#{sentence}</span>#{undo}</div>)
    end

    # The layout's own `div#status`, a sibling before `main` (the rule that reaches it is `body:has(.c-wishes)`).
    def fill_status(html) = page.execute_script("document.getElementById('status').innerHTML = arguments[0]", html)

    it "keeps a 60-character location in the real status line inside 313px", :aggregate_failures do
      in_wishes_frame("") do
        fill_status(status_html(long_word))
        message = box("#status .c-status__message")
        expect(message["width"]).to be_within(1).of(313)
        expect(page_fits_sideways?).to be(true)
        expect(box("#status .c-status__message span")["right"]).to be <= message["right"]
        expect(box("#status .c-status__action .c-btn")["right"]).to be <= message["right"]
      end
    end

    it "scrolls the same status line sideways when main has no c-wishes (the measure can fail)" do
      in_wishes_frame("", classes: "c-main c-page") do
        fill_status(status_html(long_word))
        expect(page_fits_sideways?).to be(false)
      end
    end

    def location_html(plain: false)
      select = %(<select id="location"><option>#{long_word}</option><option>Blue binder</option></select>)
      plain ? select : %(<form class="c-form"><div class="c-field"><label class="c-field__label" for="location">Location</label>#{select}</div></form>)
    end

    # No new rule: `.c-field select` already has `min-width:0; max-width:100%` (spec 040 AC-7.1), recorded here as a pass.
    it "holds a 60-character Location option inside the form at 313px, by the existing select rule", :aggregate_failures do
      in_wishes_frame(location_html) do
        expect(page_fits_sideways?).to be(true)
        expect(box("#location")["right"]).to be <= content_right + 0.5
      end
    end

    it "lets a select outside a field scroll the page with the same option (the measure can fail)" do
      in_wishes_frame(location_html(plain: true)) { expect(page_fits_sideways?).to be(false) }
    end

    def radios_html = %(<form class="c-form"><fieldset class="c-choices c-pick"><legend class="c-field__label">Printing</legend><label class="c-check"><input type="radio" name="printing" checked>Any printing</label><label class="c-check"><input type="radio" name="printing">This printing, M10 · 146</label></fieldset></form>)

    it "gives each Printing radio's row the 44px floor on a coarse pointer", :aggregate_failures do
      visit locations_path
      blank_host(classes: "c-main c-page c-wishes")
      add_to_main(radios_html)
      expect(box(".c-check")["height"]).to be < 44
      apply_coarse_rules(needs: [ ".c-wishes .c-pick .c-check" ])
      expect(evaluate('return [ ...document.querySelectorAll(".c-check") ].map((el) => el.getBoundingClientRect().height)')).to all(be >= 44)
    end

    it "leaves the rows under 44px on a coarse pointer without the class (the measure can fail)" do
      visit locations_path
      blank_host(classes: "c-main c-page")
      add_to_main(radios_html)
      apply_coarse_rules(needs: [ ".c-wishes .c-pick .c-check" ])
      expect(evaluate('return [ ...document.querySelectorAll(".c-check") ].map((el) => el.getBoundingClientRect().height)')).to all(be < 44)
    end
  end
end
