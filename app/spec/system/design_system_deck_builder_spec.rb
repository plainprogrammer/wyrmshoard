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

  describe "the plan tags" do
    before { add_to_main(plan_tags) }

    # The first of each tag, in the order Proxy, To pull, To get.
    def tag_selectors = %w[c-proxy c-topull c-toget].map { ".plan-tags .#{it}" }

    # One computed property of the three tags, in that order.
    def of_tags(property) = tag_selectors.map { computed(it, property).first }

    # The border colour of every drawn tag, on every surface.
    def tag_borders = evaluate("return [...document.querySelectorAll('.plan-tags > span')].map((tag) => getComputedStyle(tag).borderTopColor)")

    # The text colour of every drawn tag and of its count.
    def tag_words = evaluate("return [...document.querySelectorAll('.plan-tags > span, .plan-tags > span b')].map((el) => getComputedStyle(el).color)")

    %w[light dark].each do |name|
      it "tells the three tags apart by their outline, in the #{name} theme", :aggregate_failures do
        theme(name)
        expect(of_tags("border-top-style")).to eq(%w[dashed solid dotted])
        expect(of_tags("border-top-width")).to eq(%w[1px 1px 2px])
        expect(tag_selectors.map { box(it)["height"] }).to eq([ 22, 22, 22 ])
        expect(of_tags("background-color")).to eq([ "rgba(0, 0, 0, 0)" ] * 3)
      end

      it "keeps each outline at 3:1 and each word at 4.5:1 on every surface, in the #{name} theme", :aggregate_failures do
        theme(name)
        %w[--surface --surface-raised --surface-sunken].each do |surface|
          expect(contrast(token("--ink-muted"), token(surface))).to be >= 3
          expect(contrast(token("--ink"), token(surface))).to be >= 4.5
        end
        expect(tag_borders).to eq([ token("--ink-muted") ] * 9)
        expect(tag_words).to eq([ token("--ink") ] * 18)
      end
    end

    it "can fail the contrast measure" do
      expect(contrast(token("--line"), token("--surface"))).to be < 3
    end

    # An element's text content, which is what assistive technology reads: the gap between the word and the count is layout.
    def content_of(selector) = evaluate("return document.querySelector(#{selector.to_json}).textContent")

    it "carries its word and its count" do
      expect(%w[c-topull c-toget].map { content_of(".plan-tags .#{it}") }).to eq([ "To pull 1", "To get 2" ])
    end
  end

  # 80px rows with one button each, standing in for the build rows.
  def placeholder_rows(count)
    rows = (1..count).map { %(<div style="box-sizing:border-box;height:80px;padding:var(--space-3)"><button type="button" class="c-btn c-btn--secondary">Row #{it}</button></div>) }
    %(<div class="sample-rows">#{rows.join}</div>)
  end

  # The parts of a build screen whose Considering holds `body` and whose other zones hold `rest`.
  def shell_parts(body = placeholder_rows(12), action: "", card: "", deck: "Atraxa counters", place: "Bulk box 2", rest: zone_empty("Main"), **screen)
    { appbar: build_appbar(deck:, sub: "Building · Commander"), bar: build_bar(action:, card:, place:),
      main: build_screen(deck:, place:, zones: sample_zones(body, rest:), current: "considering", **screen) }
  end

  # How many of the elements a selector matches are displayed.
  def shown(selector)
    evaluate("return [...document.querySelectorAll(#{selector.to_json})].filter((el) => el.getClientRects().length > 0).length")
  end

  # Scrolls the page to a fraction of its way down.
  def scroll_down(fraction) = page.execute_script("window.scrollTo(0, (document.documentElement.scrollHeight - window.innerHeight) * #{fraction})")

  # A tall zone with one 44px button at a known place, between two links focus can come from.
  def target_body
    link = ->(id, left) { %(<a href="#" id="#{id}" style="position:absolute;top:1500px;left:#{left}px">#{id}</a>) }
    target = %(<button type="button" id="target" class="c-btn c-btn--secondary" style="position:absolute;top:1500px;left:100px;height:44px">Target</button>)
    %(<div style="position:relative;height:3000px">#{link.call("before", 0)}#{target}#{link.call("after", 220)}</div>)
  end

  # What reaches past the right edge of the row or tile that holds it, for every one that is displayed.
  def overflowing(selector)
    evaluate(<<~JS)
      return [...document.querySelectorAll(#{selector.to_json})].filter((holder) => holder.getClientRects().length > 0).flatMap((holder) => {
        const right = holder.getBoundingClientRect().right + 0.5
        return [...holder.querySelectorAll("*")].filter((el) => el.getClientRects().length > 0 && el.getBoundingClientRect().right > right)
          .map((el) => el.getAttribute("class") ?? el.tagName)
      })
    JS
  end

  describe "the shell under 992px" do
    # Each zone tab: its words, whether it is the current one, and how it shows that without colour.
    def tabs
      evaluate(<<~JS)
        return [...document.querySelectorAll(".c-zonetabs a")].map((tab) => {
          const at = tab.getBoundingClientRect(), style = getComputedStyle(tab)
          return [tab.textContent, tab.getAttribute("aria-current"), style.fontWeight, style.boxShadow !== "none",
            at.width > 0 && at.left >= 0 && at.right <= window.innerWidth] })
      JS
    end

    %w[light dark].each do |name|
      it "shows one zone and every tab at 360px, the current one marked, in the #{name} theme", :aggregate_failures do
        in_build(360, 640, **shell_parts) do
          theme(name)
          expect(page_fits_sideways?).to be(true)
          expect(shown(".c-buildzone")).to eq(1)
          expect(tabs).to eq([ [ "Considering 1,234", "true", "600", true, true ], [ "Main 62", nil, "400", false, true ],
            [ "Commander 1", nil, "400", false, true ] ])
        end
      end
    end

    it "can fail: a tab row that cannot wrap overflows" do
      in_build(360, 640, **shell_parts) do
        add_style(".c-zonetabs { flex-wrap:nowrap }")
        nav = evaluate("const el = document.querySelector('.c-zonetabs'); return el.scrollWidth > el.clientWidth")
        expect(nav || !page_fits_sideways?).to be(true)
      end
    end

    it "keeps the summary and the foot bar in view, with 240px between them", :aggregate_failures do
      long = "x" * 60
      in_build(360, 640, **shell_parts(action: "Cut #{long} to #{long}.", deck: long, place: long)) do
        scroll_down(0.5)
        summary, bar = box(".c-build__side"), box(".c-buildbar")
        expect(summary["top"]).to be >= box(".c-appbar")["bottom"]
        expect(summary["bottom"]).to be <= 640
        expect(bar["bottom"]).to be <= box(".c-tabbar")["top"]
        expect(bar["top"] - summary["bottom"]).to be >= 240
      end
    end

    it "at the page's end the foot bar covers neither the last row nor the footer", :aggregate_failures do
      in_build(360, 640, **shell_parts(action: "Cut Evolution Sage to Bulk box 2.")) do
        scroll_down(1)
        bar = box(".c-buildbar")
        expect(box(".sample-rows > div:last-child")["bottom"]).to be <= bar["top"]
        expect(box(".c-footer")["top"]).to be >= bar["bottom"]
        expect(box(".c-footer > *:last-child")["bottom"]).to be <= box(".c-tabbar")["top"]
      end
    end

    it "lets the summary scroll away on a short screen", :aggregate_failures do
      in_build(639, 360, **shell_parts(action: "Cut Evolution Sage to Bulk box 2.")) do
        scroll_down(0.5)
        expect(box(".c-build__side")["bottom"]).to be < 57
        expect(box(".c-buildbar")["top"]).to be >= 57
        expect(box(".c-buildbar")["bottom"]).to be <= box(".c-tabbar")["top"]
      end
    end
  end

  describe "the shell's chrome" do
    # [app bar Done, head actions, head cuts, foot cuts], each 1 when it is displayed.
    def chrome = %w[.c-appbar__done .c-build__actions .c-build__headcuts .c-buildbar__cuts].map { shown(it) }

    it "puts Done and the cuts line in the app bar and the foot bar at 360px, the heading kept for assistive technology", :aggregate_failures do
      in_build(360, 640, **shell_parts) do
        expect(chrome).to eq([ 1, 0, 0, 1 ])
        expect(shown(".c-appbar__title")).to eq(1)
        expect(box(".c-build__title")["width"]).to eq(1)
        expect(find(".c-build__title").text(:all)).to eq("Atraxa counters")
      end
    end

    it "puts both in the page head from 640px, where an empty last action takes no room", :aggregate_failures do
      in_build(640, 640, **shell_parts) do
        expect(chrome).to eq([ 0, 1, 1, 0 ])
        expect(shown(".c-appbar__title")).to eq(0)
        expect(box(".c-buildbar")["height"]).to eq(0)
        expect(computed(".c-lastaction", "display")).not_to eq([ "none" ])
      end
    end

    it "ends the zone on screen with its add field from 640px, and not at 360px", :aggregate_failures do
      { 360 => 0, 640 => 1, 1071 => 1 }.each do |viewport, fields|
        in_build(viewport, 800, **shell_parts) do
          expect([ viewport, shown(".c-buildzone__add"), shown(".c-buildzone.is-current .c-buildzone__add") ]).to eq([ viewport, fields, fields ])
        end
      end
    end

    # A foot bar whose status region holds only the whitespace a view's template leaves in it.
    def blank_bar(**parts) = build_bar(**parts).sub('role="status"></div>', %(role="status">\n  </div>))

    it "takes a status region holding only whitespace for empty", :aggregate_failures do
      in_build(640, 640, **shell_parts.merge(bar: blank_bar)) { expect(box(".c-buildbar")["height"]).to eq(0) }
      in_build(568, 320, **shell_parts.merge(bar: blank_bar(card: card_actions("Evolution Sage", "WAR · 159")))) do
        expect(shown(".c-buildbar__cuts")).to eq(1)
      end
    end

    it "gives the small curve a count over each column and a text alternative", :aggregate_failures do
      in_build(360, 640, **shell_parts) do
        counts = evaluate("return [...document.querySelectorAll('.c-curve--mini .c-curve__count')].filter((el) => el.getClientRects().length > 0).map((el) => el.textContent)")
        expect(counts).to eq(%w[2 9 16 15 9 6 5])
        expect(find(".c-curve--mini .c-curve__avg").text).to eq("solid owned, hatched not yet")
        label = find(".c-curve--mini [role=img]")["aria-label"]
        expect([ "0, 2", "1, 9", "2, 16", "3, 15", "4, 9", "5, 6", "6+, 5" ].reject { label.include?("#{it} cards") }).to eq([])
        expect(label).to include("Hatched means not held")
      end
    end

    it "starts the split at the top of the small curve, with no gap under the count", :aggregate_failures do
      in_build(390, 844, **shell_parts) do
        expect(box(".c-buildsum__text")["top"]).to eq(box(".c-curve--mini")["top"])
        expect(box(".c-buildsum__split")["top"] - box(".c-buildsum__count")["bottom"]).to be <= 4
      end
    end

    it "says the last action in a status region with Undo" do
      in_build(360, 640, **shell_parts(action: "Cut Evolution Sage to Bulk box 2.")) do
        expect(find(".c-buildbar [role=status]")).to have_text("Cut Evolution Sage to Bulk box 2.").and have_button("Undo")
      end
    end
  end

  describe "the shell from 992px" do
    # The width of each zone, in order, 0 for one that is not displayed.
    def zone_widths = evaluate("return [...document.querySelectorAll('.c-buildzone')].map((el) => el.getBoundingClientRect().width)")

    [ 1072, 1280 ].each do |viewport|
      it "lays the zones in columns with the panel beside them at #{viewport}px", :aggregate_failures do
        in_build(viewport, 800, **shell_parts(rest: placeholder_rows(3))) do
          expect(zone_widths).to all(be >= 300)
          expect([ shown(".c-zonetabs"), shown(".c-build__shape") ]).to eq([ 0, 1 ])
          expect(box(".c-build__side")["left"]).to be >= box(".c-build__zones")["right"]
          expect(page_fits_sideways?).to be(true)
        end
      end
    end

    it "reads every mana value in the panel's curve, which stands in for the small one", :aggregate_failures do
      in_build(1280, 800, **shell_parts) do
        label = find(".c-shape .c-curve [role=img]")["aria-label"]
        expect([ "0, 2", "1, 9", "2, 16", "3, 15", "4, 9", "5, 6", "6+, 5" ].reject { label.include?("#{it} cards") }).to eq([])
        expect(label).to include("Average mana value 3.1", "Hatched means not held")
      end
    end

    it "keeps one zone and the tabs at 1071px", :aggregate_failures do
      in_build(1071, 800, **shell_parts(rest: placeholder_rows(3))) do
        expect([ shown(".c-zonetabs"), shown(".c-build__shape"), shown(".c-buildzone") ]).to eq([ 1, 0, 1 ])
      end
    end

    { "beside the columns" => {}, "with a panel taller than the screen" => { shape: %(<div style="height:1500px"></div>) },
      "with no panel" => { mods: "c-build--bare", shape: "" } }.each do |how, screen|
      it "keeps the count in view over long columns, #{how}", :aggregate_failures do
        in_build(1280, 700, **shell_parts(placeholder_rows(60), rest: placeholder_rows(60), **screen)) do
          scroll_down(0.5)
          count = box(".c-buildsum__count")
          expect(count["top"]).to be >= box(".c-appbar")["bottom"]
          expect(count["bottom"]).to be <= 700
          expect(count["left"]).to be >= box(".c-build__zones")["right"]
        end
      end
    end

    it "shows the pull list's line under the columns only with no panel", :aggregate_failures do
      in_build(1280, 800, **shell_parts(mods: "c-build--bare", shape: "")) do
        expect(shown(".c-build__pull")).to eq(1)
        expect(box(".c-build__pull")["top"]).to be >= box(".c-build__zones")["bottom"]
      end
      in_build(1280, 800, **shell_parts) { expect(shown(".c-build__pull")).to eq(0) }
    end

    it "shows one zone under its tabs, beside the panel, with c-build--one", :aggregate_failures do
      in_build(1280, 800, **shell_parts(mods: "c-build--one", rest: placeholder_rows(3))) do
        expect([ shown(".c-zonetabs"), shown(".c-buildzone"), shown(".c-build__shape") ]).to eq([ 1, 1, 1 ])
        expect(box(".c-build__zones")["width"]).to eq(480)
        expect(box(".c-build__side")["left"]).to be >= box(".c-zonetabs")["right"]
        expect(box(".c-build__side")["top"]).to eq(box(".c-zonetabs")["top"])
      end
    end
  end

  describe "the build row" do
    let(:sage) { { name: "Evolution Sage", set: "WAR · 159" } }

    # A build screen whose Considering holds one group of rows.
    def rows_screen(*rows, **screen) = shell_parts(build_group("Creatures", rows.size, rows), **screen)

    # The accessible name of every button in the rows, as Firefox computes it, less the space it puts before the words of
    # a positioned span ("Cut : …").
    def button_names = all(".c-buildrow button").map { it.native.accessible_name.sub(" : ", ": ") }

    # The move button's words as displayed, the card's name left out.
    def move_label
      evaluate(<<~JS)
        const shown = (node) => node.nodeType === 3 || (!node.classList.contains("c-sr") && getComputedStyle(node).display !== "none")
        return [...document.querySelector(".c-buildrow__move").childNodes].filter(shown).map((node) => node.textContent).join("").trim()
      JS
    end

    # The boxes of the stepper, Cut and the move button.
    def action_boxes = [ ".c-stepper", ".c-stepper + button", ".c-buildrow__move" ].map { box(".c-buildrow__actions #{it}") }

    it "draws Cut and the move button, and a stepper only where there are several copies", :aggregate_failures do
      in_build(360, 640, **rows_screen(build_row(**sage), build_row(**sage, stepper: 4))) do
        rows = all(".c-buildrow")
        expect(rows.map { it.all(".c-buildrow__actions > button", text: "Cut").size }).to eq([ 1, 1 ])
        expect(rows.map { it.all(".c-buildrow__move").size }).to eq([ 1, 1 ])
        expect(rows.map { it.all(".c-stepper").size }).to eq([ 0, 1 ])
      end
    end

    it "names the card and printing in every button", :aggregate_failures do
      in_build(360, 640, **rows_screen(build_row(**sage, stepper: 4))) do
        card = "Evolution Sage, WAR · 159"
        expect(button_names).to eq([ "One fewer: #{card}", "One more: #{card}", "Cut: #{card}", "Move to Main: #{card}" ])
        expect(find(".c-stepper[role=group]")["aria-label"]).to eq("Copies of #{card}")
      end
    end

    it "shows one move label per layout, filled under 992px", :aggregate_failures do
      [ [ 360, "Move to Main", "--brand" ], [ 1280, "To Main", "--surface-raised" ] ].each do |viewport, words, fill|
        in_build(viewport, 800, **rows_screen(build_row(**sage))) do
          expect(move_label).to eq(words)
          expect(computed(".c-buildrow__move", "background-color")).to eq([ token(fill) ])
        end
      end
    end

    it "puts the stepper on its own line in a narrow list and beside the buttons in a wide one", :aggregate_failures do
      in_build(360, 640, **rows_screen(build_row(**sage, stepper: 4))) do
        stepper, cut, move = action_boxes
        expect(cut["top"]).to eq(move["top"])
        expect(stepper["bottom"]).to be <= cut["top"]
      end
      in_build(1280, 800, **rows_screen(build_row(**sage, stepper: 4))) do
        expect(action_boxes.map { (it["top"] + it["bottom"]) / 2 }.uniq.size).to eq(1)
      end
    end

    [ 360, 1072 ].each do |viewport|
      it "shows every part of the worst-case row and overflows nowhere at #{viewport}px", :aggregate_failures do
        in_build(viewport, 800, **rows_screen(worst_case_row)) do
          expect(shown(".c-buildrow :is(.c-proxy, .c-topull, .c-toget, .c-borrowed, .c-legal, .c-buildrow__free, .c-cost, .c-stepper)")).to eq(8)
          expect(page_fits_sideways?).to be(true)
          expect(overflowing(".c-buildrow")).to eq([])
        end
      end
    end

    it "shows the worst-case row in a 300px column with nothing overflowing", :aggregate_failures do
      in_build(640, 800, main: %(<div style="width:300px">#{build_group("Creatures", 1, worst_case_row)}</div>)) do
        expect(box(".c-buildrow")["width"]).to eq(300)
        expect(overflowing(".c-buildrow")).to eq([])
      end
    end

    it "can fail: a row that cannot wrap overflows" do
      in_build(640, 800, main: %(<div style="width:300px">#{build_group("Creatures", 1, worst_case_row)}</div>)) do
        add_style(".c-buildrow__actions { flex-wrap:nowrap }")
        expect(overflowing(".c-buildrow")).not_to be_empty
      end
    end

    [ 360, 640, 1072 ].each do |viewport|
      it "keeps a 60-character deck and place name and 1,234 of 99 inside the page at #{viewport}px" do
        long = "x" * 60
        in_build(viewport, 800, **rows_screen(worst_case_row, deck: long, place: long, summary: build_summary(count: "1,234", togo: "1,135 over"))) do
          expect(page_fits_sideways?).to be(true)
        end
      end
    end
  end

  describe "the view switch and the find box" do
    # A build screen with the tools above an empty zone.
    def tools_screen = shell_parts(zone_empty("Considering"), tools: build_tools)

    # The labels of the find fields that are displayed.
    def find_fields
      evaluate("return [...document.querySelectorAll('.c-buildfind input')].filter((el) => el.getClientRects().length > 0).map((el) => el.ariaLabel)")
    end

    { 360 => "Find in Considering", 1280 => "Find in this deck" }.each do |viewport, label|
      it "offers List, Cards and One card with one pressed, and \"#{label}\" at #{viewport}px", :aggregate_failures do
        in_build(viewport, 800, **tools_screen) do
          expect(all(".c-buildfind .c-seg button").map(&:text)).to eq([ "List", "Cards", "One card" ])
          expect(all(".c-buildfind .c-seg button[aria-pressed=true]").map(&:text)).to eq([ "List" ])
          expect(find_fields).to eq([ label ])
          expect(page_fits_sideways?).to be(true)
          expect(overflowing(".c-buildfind")).to eq([])
        end
      end
    end

    # With the three views the box cannot share a phone's line with the switch and still show its words.
    it "gives the find box a line wide enough to read on a phone", :aggregate_failures do
      in_build(390, 844, **tools_screen) do
        expect(box(".c-buildfind__zone")["width"]).to be >= 192
        expect(box(".c-buildfind .c-seg")["top"]).to be >= box(".c-buildfind__zone")["bottom"]
      end
    end

    [ false, true ].each do |coarse|
      it "fills the switch from edge to edge with the pressed choice at 1280px#{" on a coarse pointer" if coarse}", :aggregate_failures do
        in_build(1280, 800, **tools_screen) do
          apply_coarse_rules(needs: [ ".c-shell--build :is(.c-btn, .c-input, .c-seg button, .c-menu__item, .c-appbar__back)" ]) if coarse
          switch, pressed = [ ".c-buildfind .c-seg", ".c-buildfind .c-seg button[aria-pressed=true]" ].map { box(it) }
          expect([ pressed["top"] - switch["top"], switch["bottom"] - pressed["bottom"] ]).to eq([ 1, 1 ])
        end
      end
    end

    it "sits in the page head's row from 992px, the box beside the switch", :aggregate_failures do
      in_build(1280, 800, **tools_screen) do
        expect(box(".c-build__tools")["top"]).to eq(box(".c-build__head")["top"])
        find, switch = [ ".c-buildfind__deck", ".c-buildfind .c-seg" ].map { box(it) }
        expect(switch["left"]).to be >= find["right"]
        expect(switch["top"]).to be < find["bottom"]
      end
    end
  end

  describe "the Cards view" do
    # A tile with the fullest content there can be.
    def worst_case_tile
      card_tile(name: "x" * 60, set: "WAR · 159", move: "Considering", stepper: "9,999",
        tags: [ proxy_tag("1,234"), topull_tag("1,234"), toget_tag("1,234"), borrowed_tag("1,234") ].join(" "))
    end

    # A build screen in the Cards view whose Considering holds three tiles, the first as full as it can be.
    def cards_screen(**screen)
      tiles = [ worst_case_tile, card_tile(name: "Eternal Witness", set: "UMA · 163", move: "Main"),
        card_tile(name: "Deepglow Skate", set: "CM2 · 39", move: "Main", tags: proxy_tag(1)) ]
      shell_parts(card_grid(tiles), tools: build_tools(pressed: "Cards"), summary: build_summary(compact: true), **screen)
    end

    # The [left, top] of each tile on screen.
    def tile_places
      evaluate("return [...document.querySelectorAll('.c-buildtile')].filter((el) => el.getClientRects().length > 0).map((el) => [el.getBoundingClientRect().left, el.getBoundingClientRect().top])")
    end

    it "stands two tiles across at 360px with nothing overflowing", :aggregate_failures do
      in_build(360, 640, **cards_screen) do
        first, second, third = tile_places
        expect(second[1]).to eq(first[1])
        expect(second[0]).to be > first[0]
        expect(third[1]).to be > first[1]
        expect(page_fits_sideways?).to be(true)
        expect(overflowing(".c-buildtile")).to eq([])
      end
    end

    it "keeps the buttons of neighbouring tiles level, with a tag or without" do
      in_build(360, 640, **shell_parts(card_grid([ card_tile(name: "Deepglow Skate", set: "CM2 · 39", move: "Main", tags: proxy_tag(1)),
        card_tile(name: "Eternal Witness", set: "UMA · 163", move: "Main") ]), tools: build_tools(pressed: "Cards"))) do
        expect(evaluate("return [...document.querySelectorAll('.c-buildtile__actions')].map((el) => el.getBoundingClientRect().top)").uniq.size).to eq(1)
      end
    end

    it "gives each tile its name, set, tags and buttons, named for the card", :aggregate_failures do
      in_build(360, 640, **cards_screen) do
        tile = all(".c-buildtile")[2]
        expect(tile).to have_css(".c-tile__missing", text: "Deepglow Skate").and have_css(".c-buildtile__meta .c-proxy")
        expect(tile).to have_css(".c-buildtile__meta", text: "CM2 · 39")
        expect(tile.all("button").map { it.native.accessible_name.sub(" : ", ": ") })
          .to eq([ "Cut: Deepglow Skate, CM2 · 39", "To Main: Deepglow Skate, CM2 · 39" ])
      end
    end

    # A column is at least 300px: the narrowest still holds two tiles and their longest button.
    [ 300, 316 ].each do |width|
      it "stands two tiles across in a #{width}px column with nothing overflowing", :aggregate_failures do
        column = %(<div class="c-build"><div class="c-build__zones" style="display:block;width:#{width}px">#{card_grid([ worst_case_tile ] * 2)}</div></div>)
        in_build(1280, 800, main: column) do
          expect(tile_places.map(&:last).uniq.size).to eq(1)
          expect(overflowing(".c-buildtile")).to eq([])
        end
      end
    end

    it "lays the tiles in the zones' columns at 1072px with nothing overflowing", :aggregate_failures do
      in_build(1072, 800, **cards_screen) do
        expect(page_fits_sideways?).to be(true)
        expect(overflowing(".c-buildtile")).to eq([])
        expect(box(".c-buildtile")["left"] - box(".c-buildzone")["left"]).to be >= 12
      end
    end

    it "can fail: tiles with a wide floor stand one across" do
      in_build(360, 640, **cards_screen) do
        add_style(".c-buildgrid { grid-template-columns:repeat(auto-fill, minmax(300px, 1fr)) }")
        first, second = tile_places
        expect(second[1]).to be > first[1]
      end
    end
  end

  describe "the One card view" do
    let(:sage) { { name: "Evolution Sage", set: "WAR · 159" } }

    # A build screen in the One card view: the head, the compact count, the tabs, the tools, the card and its buttons.
    def card_screen(action: "", stepper: nil, **card)
      body = one_card(**sage, tags: topull_tag(1), where: "1 free in Binder 2 · card 12 of 48", **card)
      shell_parts(body, action:, card: card_actions(sage[:name], sage[:set], stepper:), mods: "c-build--one",
        tools: build_tools(pressed: "One card"), summary: build_summary(compact: true))
    end

    # The parts that have to be seen together: those on the page, then the buttons in the foot bar.
    def current_card = ".c-onecard__item.is-current .c-onecard__media"
    def page_parts = [ current_card, *%w[prev next name meta where].map { ".c-onecard__#{it}" } ]
    def bar_parts = [ ".c-buildbar__card > :first-child", ".c-buildbar__card > :last-child" ]

    # The parts not wholly in view: a part of the page between the count block and the foot bar, a button of the bar above
    # the tab bar.
    def out_of_view
      evaluate(<<~JS)
        const rect = (selector) => document.querySelector(selector).getBoundingClientRect()
        const within = (selector, top, bottom) => {
          const at = rect(selector)
          return at.width > 0 && at.left >= 0 && at.right <= window.innerWidth && at.top >= top && at.bottom <= bottom
        }
        const under = rect(".c-build__side").bottom, bar = rect(".c-buildbar").top, tabs = rect(".c-tabbar").top
        return [...#{page_parts.to_json}.filter((s) => !within(s, under, bar)), ...#{bar_parts.to_json}.filter((s) => !within(s, bar, tabs))]
      JS
    end

    # How much of each neighbour's width the row shows.
    def neighbours_shown
      evaluate(<<~JS)
        const row = document.querySelector(".c-onecard__row").getBoundingClientRect()
        return [...document.querySelectorAll(".c-onecard__item:not(.is-current) .c-onecard__media")].map((el) => {
          const at = el.getBoundingClientRect()
          return Math.round(Math.min(at.right, row.right) - Math.max(at.left, row.left))
        })
      JS
    end

    # Scrolls until the card is just under the count block, or as far as the page goes.
    def bring_card_up
      page.execute_script(<<~JS)
        const media = document.querySelector(#{current_card.to_json}).getBoundingClientRect()
        window.scrollBy(0, media.top - document.querySelector(".c-build__side").getBoundingClientRect().bottom - 8)
      JS
    end

    # How far the current card's centre is from its row's.
    def off_centre
      card, row = [ ".c-onecard__item.is-current", ".c-onecard__row" ].map { box(it) }
      ((card["left"] + card["right"]) - (row["left"] + row["right"])).abs / 2
    end

    it "shows the card, its neighbours, its buttons and position at once", :aggregate_failures do
      in_build(390, 844, **card_screen) do
        expect(out_of_view).to eq([])
        expect(neighbours_shown).to all(be_between(20, box(current_card)["width"] - 1))
        expect(find(".c-onecard__where").text).to eq("1 free in Binder 2 · card 12 of 48")
      end
    end

    [ [ 360, 640, "" ], [ 390, 844, "Cut Evolution Sage to Bulk box 2." ] ].each do |viewport, height, action|
      it "fits them together at #{viewport} by #{height} once the card is under the count block", :aggregate_failures do
        in_build(viewport, height, **card_screen(action:)) do
          bring_card_up
          expect(out_of_view).to eq([])
          expect(box(current_card)["width"]).to be >= 140
          expect(page_fits_sideways?).to be(true)
        end
      end
    end

    it "can fail: a card too big for the screen cannot be seen with its buttons" do
      in_build(360, 640, **card_screen) do
        add_style(".c-onecard { --onecard-card:300px }")
        bring_card_up
        expect(out_of_view).not_to be_empty
      end
    end

    it "gives the card way to the screen: 220px at most, smaller on a short one, never under 140px" do
      widths = [ [ 390, 960 ], [ 390, 844 ], [ 390, 700 ] ].map do |viewport, height|
        in_build(viewport, height, **card_screen) { box(current_card)["width"].round }
      end
      expect(widths).to eq([ 220, 198, 140 ])
    end

    it "runs the card row to the shell's edges under 640px, with no sideways scroll", :aggregate_failures do
      in_build(360, 640, **card_screen) do
        row, main = [ ".c-onecard__row", "main" ].map { box(it) }
        expect(row.values_at("left", "right")).to eq(main.values_at("left", "right"))
        expect(page_fits_sideways?).to be(true)
      end
      in_build(640, 640, **card_screen) do
        expect(box(".c-onecard__row")["right"]).to be <= content_right
      end
    end

    { "with a card either side" => {}, "at the first card" => { before: nil } }.each do |how, card|
      it "does not scroll the card row as served, the card centred #{how}", :aggregate_failures do
        in_build(360, 640, **card_screen(**card)) do
          expect(computed(".c-onecard__row", "overflow-x", "scroll-snap-type")).to eq(%w[hidden none])
          expect(off_centre).to be <= 1
        end
      end
    end

    it "draws a disabled button in place of the link at an end", :aggregate_failures do
      in_build(360, 640, **card_screen(before: nil)) do
        expect(page).to have_css("button.c-onecard__prev[disabled][aria-label='Previous card']")
        expect(page).to have_css("a.c-onecard__next[aria-label='Next card']")
        expect(shown(".c-onecard__item--none")).to eq(1)
        expect(computed(".c-onecard__item--none", "visibility")).to eq([ "hidden" ])
      end
    end

    it "snaps one card at a time once script turns scrolling on", :aggregate_failures do
      in_build(360, 640, **card_screen(swipe: true)) do
        expect(computed(".c-onecard__row", "scroll-snap-type", "overscroll-behavior-x", "scroll-behavior", "overflow-x"))
          .to eq([ "x mandatory", "contain", "auto", "auto" ])
        expect(computed(".c-onecard__item", "scroll-snap-align", "scroll-snap-stop")).to eq(%w[center always])
      end
    end

    it "can bring the first and the last card to the middle once it scrolls", :aggregate_failures do
      in_build(360, 640, **card_screen(swipe: true)) do
        row = "document.querySelector('.c-onecard__row')"
        { 0 => "first", "#{row}.scrollWidth" => "last" }.each do |left, which|
          page.execute_script("#{row}.scrollLeft = #{left}")
          card, holder = [ ".c-onecard__item:#{which}-child", ".c-onecard__row" ].map { box(it) }
          expect(card["left"] + card["right"]).to be_within(2).of(holder["left"] + holder["right"])
        end
      end
    end

    it "has no empty card to stop on once it scrolls, at either end", :aggregate_failures do
      { { before: nil } => "0", { after: nil } => "row.scrollWidth" }.each do |card, left|
        in_build(360, 640, **card_screen(swipe: true, **card)) do
          expect(shown(".c-onecard__item--none")).to eq(0)
          page.execute_script("const row = document.querySelector('.c-onecard__row'); row.scrollLeft = #{left}")
          expect(off_centre).to be <= 2
        end
      end
    end

    it "keeps the bar's buttons on one line with a stepper at 360px", :aggregate_failures do
      in_build(360, 640, **card_screen(stepper: "9,999")) do
        middles = evaluate("return [...document.querySelectorAll('.c-buildbar__card > *')].map((el) => { const at = el.getBoundingClientRect(); return (at.top + at.bottom) / 2 })")
        expect([ middles.size, middles.uniq.size ]).to eq([ 3, 1 ])
        expect(overflowing(".c-buildbar__card")).to eq([])
        expect(box(".c-buildbar__card > :first-child")["width"]).to be > 60
      end
    end

    it "lets the two buttons share the bar on a phone", :aggregate_failures do
      in_build(360, 640, **card_screen) do
        cut, move = [ ":first-child", ":last-child" ].map { box(".c-buildbar__card > #{it}") }
        expect(move["right"] - cut["left"]).to eq(box(".c-buildbar__card")["width"] - 32)
      end
    end

    it "keeps the two buttons a button's width, centred, from 640px", :aggregate_failures do
      in_build(1280, 800, **card_screen) do
        cut, move, holder = [ " > :first-child", " > :last-child", "" ].map { box(".c-buildbar__card#{it}") }
        expect([ cut["width"], move["width"] ]).to all(be <= 224)
        expect(cut["left"] + move["right"]).to be_within(1).of(holder["left"] + holder["right"])
      end
    end

    it "stands the card in the column beside the panel from 992px", :aggregate_failures do
      in_build(1280, 800, **card_screen) do
        expect(off_centre).to be <= 1
        expect(box(".c-onecard")["right"]).to be <= box(".c-build__side")["left"]
        expect(page_fits_sideways?).to be(true)
        expect(overflowing(".c-onecard__caption")).to eq([])
      end
    end
  end

  # A result with the longest strings there can be.
  def worst_case_result
    result(name: "x" * 60, set: "WAR · 159", has: "1,234 free in #{"y" * 60}", first: "Add my copy", cost: mana_cost(*%w[6 G G U U U]))
  end

  # The parts of a build screen with Add cards open, its zones holding placeholder rows.
  def adding_screen(section = nil, rest: placeholder_rows(3), screen: {}, **found)
    adding_parts(section || add_cards(free: free_results, other: other_results, **found), rest:, **screen)
  end

  describe "Add cards" do
    # How many of the parts the panel stands in place of are displayed.
    def page_behind = %w[.c-build__side .c-zonetabs .c-build__tools .c-build__zones .c-build__pull].sum { shown(it) }

    def head_controls = shown(".c-build__head :is(a, button, input, summary)")

    it "is a page of its own under 992px, with Close from 640px", :aggregate_failures do
      in_build(360, 640, **adding_screen) do
        expect([ page_behind, shown(".c-addcards__close"), head_controls ]).to eq([ 0, 0, 0 ])
        expect([ box(".c-addcards__title")["width"], box(".c-build__title")["width"] ]).to eq([ 1, 1 ])
        expect(find(".c-appbar__back")["aria-label"]).to eq("Back to Atraxa counters")
      end
      [ 640, 1071 ].each do |viewport|
        in_build(viewport, 800, **adding_screen) do
          expect([ page_behind, shown(".c-addcards__close"), head_controls ]).to eq([ 0, 1, 0 ])
          expect(box(".c-build__title")["width"]).to eq(1)
          expect(box(".c-addcards__title")["width"]).to be > 1
        end
      end
    end

    [ 1072, 1280 ].each do |viewport|
      it "is a panel left of the zones at #{viewport}px, the count in one line above", :aggregate_failures do
        in_build(viewport, 800, **adding_screen(rest: placeholder_rows(60))) do
          expect(box(".c-addcards")["right"]).to be <= box(".c-build__zones")["left"]
          expect([ shown(".c-build__shape"), shown(".c-curve--mini"), shown(".c-addcards__close") ]).to eq([ 0, 0, 1 ])
          expect(box(".c-build__side")["top"]).to be < box(".c-addcards")["top"]
          expect(box(".c-build__side")["height"]).to be <= 60
          expect(box(".c-build__head")["width"]).to be > 1
          expect(page_fits_sideways?).to be(true)
        end
      end

      it "keeps the one-line count in view as the page scrolls at #{viewport}px", :aggregate_failures do
        in_build(viewport, 800, **adding_screen(rest: placeholder_rows(60))) do
          scroll_down(0.5)
          expect(box(".c-build__side")["top"]).to eq(box(".c-appbar")["bottom"])
          expect(box(".c-buildsum__count")["bottom"]).to be <= box(".c-build__side")["bottom"]
        end
      end
    end

    { "no panel" => { mods: "c-build--bare", shape: "" }, "one zone at a time" => { mods: "c-build--one" } }.each do |how, screen|
      it "keeps the tabs away and the zones as wide as the rest at 1280px, with #{how}", :aggregate_failures do
        in_build(1280, 800, **adding_screen(screen:)) do
          expect(shown(".c-zonetabs")).to eq(0)
          expect(box(".c-build__zones")["right"]).to be_within(1).of(content_right)
          lines = all(".c-build__pull").map { box(".c-build__pull")["top"] }
          expect(lines.size).to eq(how == "no panel" ? 1 : 0)
          expect(lines).to all(be >= [ box(".c-addcards")["bottom"], box(".c-build__zones")["bottom"] ].max)
        end
      end
    end

    # The accessible name of every displayed button reading "Change".
    def change_names = all("button", text: "Change").map { it.native.accessible_name.sub(" : ", ": ") }

    it "names each \"Change\" for what it changes", :aggregate_failures do
      in_build(1280, 800, **adding_screen) { expect(change_names).to eq([ "Change: where cuts go", "Change: where cards are added" ]) }
      in_build(360, 640, **shell_parts) { expect(change_names).to eq([ "Change: where cuts go" ]) }
    end

    it "names where cards go, the field, the two scopes and each group's count", :aggregate_failures do
      in_build(360, 640, **adding_screen) do
        expect(find(".c-addcards__dest")).to have_text("Adding to Considering", normalize_ws: true).and have_button("Change")
        expect(page).to have_css(".c-addcards__search input[type=search][aria-label='Search cards']")
        expect(all(".c-addcards [role=group][aria-label='Search in'] button").map(&:text)).to eq([ "My free copies", "All cards" ])
        expect(all(".c-addcards__group").map(&:text)).to eq([ "Free in your collection 2", "Not free or not owned 2" ])
      end
    end

    it "says where each card is and gives one first action", :aggregate_failures do
      in_build(360, 640, **adding_screen) do
        expect(all(".c-result__has").map(&:text)).to eq([ "1 free in Binder 2", "2 free in Bulk box 1",
          "Your 1 copy is in Izzet Tempo › Considering.", "You own none." ])
        firsts = all(".c-result__actions > button").map { it.native.accessible_name.sub(" : ", ": ") }
        expect(firsts).to eq([ "Add my copy: Evolution Sage, WAR · 159", "Add my copy: Flux Channeler, WAR · 52",
          "Plan it: Thrummingbird, C16 · 100", "Plan it: Contagion Engine, SOM · 145" ])
        expect(all(".c-result summary").map { it["aria-label"] }.first).to eq("More for Evolution Sage, WAR · 159")
        expect(all(".c-result").map { it.all(".c-menu__item", visible: :all).map { |item| item.text(:all) } }.uniq)
          .to eq([ [ "Add a proxy", "Add a new copy" ] ])
      end
    end

    { 360 => [ 4, 0 ], 640 => [ 0, 4 ] }.each do |viewport, marks|
      it "draws the other actions' button as #{marks.first.zero? ? "\"More\"" : "\"…\""} at #{viewport}px" do
        in_build(viewport, 800, **adding_screen) do
          expect([ shown(".c-result__dots"), shown(".c-result__more") ]).to eq(marks)
        end
      end
    end

    it "says that nothing matched, and keeps the field and the switch", :aggregate_failures do
      in_build(360, 640, **adding_screen(free: [], other: [], query: "proliferate")) do
        expect(find(".c-addcards .c-zone__empty").text).to eq("No cards match “proliferate”.")
        expect([ shown(".c-addcards__search"), shown(".c-addcards .c-seg"), shown(".c-addcards__group") ]).to eq([ 1, 1, 0 ])
      end
    end

    # Puts the last result's menu trigger just above the foot bar, without asking the page to reveal anything.
    def trigger_above_bar
      page.execute_script(<<~JS)
        const trigger = [...document.querySelectorAll(".c-result summary")].at(-1)
        window.scrollBy(0, trigger.getBoundingClientRect().bottom - document.querySelector(".c-buildbar").getBoundingClientRect().top + 4)
      JS
    end

    # Clicks the last result's trigger once its menu's controller has connected (spec/system/menu_tab_bar_clearance_spec.rb:
    # a click before then opens the menu with nothing listening).
    def open_last_menu
      connected = page.evaluate_async_script(<<~JS)
        const done = arguments[arguments.length - 1], started = Date.now()
        const details = [...document.querySelectorAll(".c-result details.c-menu")].at(-1)
        const tick = () => {
          if (window.Stimulus?.getControllerForElementAndIdentifier(details, "menu")) { details.querySelector("summary").click(); done(true) }
          else if (Date.now() - started > 5000) done(false)
          else setTimeout(tick, 50)
        }
        tick()
      JS
      expect(connected).to be(true), "the menu's controller didn't connect within 5 s"
    end

    # Waits, with no sleep in Ruby, until the scroll position has held for 300ms: the controller's scroll is smooth.
    def settle
      page.evaluate_async_script(<<~JS)
        const done = arguments[arguments.length - 1]
        let last = null, same = 0
        const tick = () => {
          if (window.scrollY === last) same += 1; else { same = 0; last = window.scrollY }
          if (same >= 6) done(last); else setTimeout(tick, 50)
        }
        tick()
      JS
    end

    def open_menu_above_bar
      trigger_above_bar
      open_last_menu
      expect(page).to have_css(".c-result details[open] .c-menu__list")
      settle
    end

    it "clears the foot bar with an opened menu", :aggregate_failures do
      in_build(360, 640, **adding_screen) do
        open_menu_above_bar
        list = box(".c-result details[open] .c-menu__list")
        expect(list["bottom"]).to be <= box(".c-buildbar")["top"]
        expect(list["top"]).to be >= box(".c-appbar")["bottom"]
        expect([ list["left"] >= 0, list["right"] <= 360 ]).to eq([ true, true ])
      end
    end

    it "can fail: with no clearance the opened list stays behind the foot bar" do
      in_build(360, 640, **adding_screen) do
        add_style(".c-shell--build:not(.c-shell--untabbed) .c-menu__list { scroll-margin-bottom:0 }")
        open_menu_above_bar
        expect(box(".c-result details[open] .c-menu__list")["bottom"]).to be > box(".c-buildbar")["top"]
      end
    end

    [ 360, 1072 ].each do |viewport|
      it "overflows nowhere at #{viewport}px with 60-character names", :aggregate_failures do
        long = "x" * 60
        section = add_cards(free: [ worst_case_result ], other: [ worst_case_result ], zone: long, query: long)
        in_build(viewport, 800, **adding_screen(section)) do
          expect(page_fits_sideways?).to be(true)
          expect(overflowing(".c-result")).to eq([])
          expect(overflowing(".c-addcards")).to eq([])
        end
      end
    end
  end

  describe "the pull list" do
    # The parts of the pull list's screen.
    def pull_screen(deck: "Atraxa counters", places: pull_places, to_get: pull_wanted) = pull_parts(places:, to_get:, deck:)

    def texts(selector) = all(selector).map { it.text(normalize_ws: true) }

    it "groups what to pull by place, then what to get, with no action there", :aggregate_failures do
      in_build(360, 640, **pull_screen) do
        expect(texts(".c-pull__counts, .c-pull__note")).to eq([ "5 to pull · 2 to get", "Grouped by where your free copies are." ])
        expect(texts("h2.c-pull__place")).to eq([ "Binder 2 3", "Bulk box 1 2", "To get 2" ])
        expect(texts(".c-pull__meta").values_at(2, 3, 4)).to eq([ "WAR · 52 · foil · ×1", "CMR · 350 · nonfoil · ×2", "2XM · 168 · ×1" ])
        names = all(".c-pull__row button").map { it.native.accessible_name.sub(" : ", ": ") }
        expect([ names.size, names.first ]).to eq([ 4, "In the deck: Evolution Sage, WAR · 159" ])
        expect(all("h2 + ul").last).to have_no_css("a, button")
        expect(texts(".c-pull__has")).to eq([ "You own none.", "Your 1 copy is in Izzet Tempo › Considering." ])
      end
    end

    it "says there is nothing to pull or get, with no groups", :aggregate_failures do
      in_build(360, 640, **pull_screen(places: {}, to_get: [])) do
        expect(find(".c-pull .c-zone__empty").text).to eq("Nothing to pull or get.")
        expect(shown(".c-pull__place, .c-pull__counts, .c-pull__note")).to eq(0)
      end
    end

    it "leaves the title to the app bar on a phone, and draws it from 640px", :aggregate_failures do
      { 360 => true, 640 => false }.each do |viewport, hidden|
        in_build(viewport, 800, **pull_screen) do
          expect(box(".c-pull__title")["width"] == 1).to eq(hidden)
          expect(shown(".c-appbar__title")).to eq(hidden ? 1 : 0)
        end
      end
    end

    # From 640px the header has no back arrow, so the deck's name is the way back. On a phone the arrow is, and a link
    # nobody sees must not take focus.
    it "leads back to the deck by its name from 640px, and by the back arrow alone on a phone", :aggregate_failures do
      in_build(360, 640, **pull_screen) do
        expect(shown(".c-pull__deck")).to eq(0)
        expect(find(".c-appbar__back")["aria-label"]).to eq("Back to Atraxa counters")
      end
      in_build(640, 640, **pull_screen) do
        expect(find(".c-pull__deck a").text).to eq("Atraxa counters")
        expect(computed(".c-pull__deck a", "color")).to eq([ token("--brand") ])
      end
    end

    [ 360, 1280 ].each do |viewport|
      it "overflows nowhere at #{viewport}px with 60-character names, one column of 720px at most", :aggregate_failures do
        long = "x" * 60
        lists = { places: { long => [ pull_line(long, "WAR · 159", count: 1234) ] },
                  to_get: [ { name: long, set: "WAR · 159", count: 1234, has: "Your 1,234 copies are in #{long} › #{long}." } ] }
        in_build(viewport, 800, **pull_screen(deck: long, **lists)) do
          expect(page_fits_sideways?).to be(true)
          expect(overflowing(".c-pull")).to eq([])
          expect(overflowing(".c-buildbar")).to eq([])
          expect(box(".c-pull")["width"]).to be <= 720
        end
      end
    end

    it "keeps its foot line above the tab bar, over no line at the page's end", :aggregate_failures do
      many = { places: { "Binder 2" => Array.new(12) { pull_line("Evolution Sage", "WAR · 159") } } }
      in_build(360, 640, **pull_screen(**many)) do
        expect(box(".c-buildbar")["bottom"]).to be <= box(".c-tabbar")["top"]
        expect(find(".c-pull__foot")).to have_text("Scanning a card into the deck clears its line too.").and have_link("Scan into deck")
        scroll_down(1)
        expect(all(".c-pull__row").size).to eq(14)
        expect(box(".c-pull")["bottom"]).to be <= box(".c-buildbar")["top"]
      end
    end
  end

  describe "keyboard focus" do
    # A key press as a keyboard makes it: WebDriver's element keys would scroll the element into view first.
    def press_tab(back: false)
      keys = page.driver.browser.action
      keys.key_down(:shift) if back
      keys.send_keys(:tab)
      keys.key_up(:shift) if back
      keys.perform
    end

    # The focused control, and the edges of the two stuck parts it must be between.
    def focused_control
      evaluate(<<~JS)
        const rect = (el) => el.getBoundingClientRect(), at = rect(document.activeElement)
        return { name: document.activeElement.textContent.trim(), top: at.top, bottom: at.bottom,
          under: Math.max(...["header.c-appbar", ".c-build__side"].map((part) => rect(document.querySelector(part)).bottom)),
          over: rect(document.querySelector(".c-buildbar")).top }
      JS
    end

    # Each control focused while Tab goes through the rows and Shift+Tab comes back, from the last zone tab.
    def walk_the_rows(count)
      evaluate("document.querySelector('.c-zonetabs a:last-child').focus()")
      forward = Array.new(count) { press_tab || focused_control }
      stuck = box(".c-build__side")["top"]
      { forward:, stuck:, back: Array.new(count - 1) { press_tab(back: true) || focused_control } }
    end

    # Where the button ends up when focus reaches it with Tab, or Shift+Tab, from each starting height down the viewport.
    def landings(back:)
      (0..600).step(6).map do |start|
        page.execute_script(<<~JS, start, back ? "after" : "before")
          window.scrollTo(0, document.getElementById("target").getBoundingClientRect().top + window.scrollY - arguments[0])
          document.getElementById(arguments[1]).focus({ preventScroll: true })
        JS
        press_tab(back:)
        focused_control.merge("start" => start)
      end
    end

    # The controls a stuck part covers, wholly or in part.
    def hidden(found) = found.reject { it["top"] >= it["under"] && it["bottom"] <= it["over"] }

    it "keeps a focused control clear of the summary and the foot bar", :aggregate_failures do
      in_build(360, 640, **shell_parts) do
        walked = walk_the_rows(12)
        expect(walked[:forward].map { it["name"] }).to eq((1..12).map { "Row #{it}" })
        expect(walked[:back].map { it["name"] }).to eq((1..11).map { "Row #{it}" }.reverse)
        expect(walked[:stuck]).to eq(57)
        expect(hidden(walked[:forward])).to eq([])
        expect(hidden(walked[:back])).to eq([])
      end
    end

    # Firefox leaves a control where it is while a line of it shows inside its margins, so rows that happen to land well
    # prove little: every starting height is tried.
    it "leaves no control partly under a stuck part, wherever it starts from", :aggregate_failures do
      [ [ 360, 640 ], [ 568, 320 ] ].each do |viewport, height|
        in_build(viewport, height, **shell_parts(target_body, action: "Cut Evolution Sage to Bulk box 2.")) do
          [ false, true ].each do |back|
            found = landings(back:)
            expect(found.map { it["name"] }.uniq).to eq([ "Target" ])
            expect(hidden(found)).to eq([])
          end
        end
      end
    end

    # A tall zone holding one row or tile under its `wrap`, with room to scroll either way and a link focus can come from.
    def name_body(item)
      %(<a href="#" id="before">before</a><div style="height:1500px"></div>#{item}<div style="height:1500px"></div>)
    end

    # Where the card's name link ends up when focus reaches it from each starting height, forwards from the control before
    # it (the link above the zone) and backwards from the first button after it.
    def name_landings(name_selector, height, before: "#before")
      [ false, true ].flat_map do |back|
        (0..height).step(6).map do |start|
          page.execute_script(<<~JS, name_selector, start, back, before)
            const [selector, start, back, before] = arguments
            const link = document.querySelector(selector)
            window.scrollTo(0, link.getBoundingClientRect().top + window.scrollY - start)
            const from = back ? link.closest("li").querySelector("summary, button") : document.querySelector(before)
            from.focus({ preventScroll: true })
          JS
          press_tab(back:)
          focused_control.merge("start" => start, "back" => back)
        end
      end
    end

    # A card name that wraps to four lines is taller than a button, so the margin that clears a button leaves its first line
    # under the count block from some starting heights.
    { "row" => ".c-buildrow__name", "tile" => ".c-buildtile__name" }.each do |kind, selector|
      [ 640, 560 ].each do |height|
        it "keeps a four-line #{kind} name clear of the stuck parts at 360 by #{height}, wherever it starts from", :aggregate_failures do
          long = "x" * 60
          card = { name: long, set: "WAR · 159" }
          item = if kind == "row"
            build_group("Creatures", 1, build_row(**card, cost: mana_cost(*%w[6 G G U U U])))
          else
            card_grid([ card_tile(**card, move: "Main") ] * 2)
          end
          in_build(360, height, **shell_parts(name_body(item), action: "Cut Evolution Sage to Bulk box 2.")) do
            expect(box(selector)["height"]).to be >= 80
            found = name_landings(selector, height)
            expect(found.map { it["name"] }.uniq).to eq([ long ])
            expect(hidden(found).map { it.values_at("back", "start", "top", "bottom", "under", "over") }).to eq([])
          end
        end
      end
    end

    [ 640, 560 ].each do |height|
      it "keeps a four-line result name clear of the stuck parts at 360 by #{height}, wherever it starts from", :aggregate_failures do
        long = "x" * 60
        section = add_cards(free: [ result(name: long, set: "WAR · 159", has: "1 free in Binder 2", first: "Add my copy", cost: mana_cost(*%w[6 G G U U U])) ], other: [])
        in_build(360, height, **adding_screen(name_body(section))) do
          expect(box(".c-result__name")["height"]).to be >= 80
          found = name_landings(".c-result__name", height, before: ".c-addcards .c-seg button:last-child")
          expect(found.map { it["name"] }.uniq).to eq([ long ])
          expect(hidden(found).map { it.values_at("back", "start", "top", "bottom", "under", "over") }).to eq([])
        end
      end
    end

    # Under 560px high the count block scrolls away, and the name has only the app bar over it.
    [ [ 639, 360 ], [ 640, 360 ], [ 568, 320 ] ].each do |viewport, height|
      it "keeps a four-line tile name clear of the stuck parts at #{viewport} by #{height}, wherever it starts from", :aggregate_failures do
        long = "x" * 60
        item = card_grid([ card_tile(name: long, set: "WAR · 159", move: "Main") ] * 4)
        in_build(viewport, height, **shell_parts(name_body(item), action: "Cut Evolution Sage to Bulk box 2.")) do
          expect(box(".c-buildtile__name")["height"]).to be >= 60
          found = name_landings(".c-buildtile__name", height)
          expect(found.map { it["name"] }.uniq).to eq([ long ])
          expect(hidden(found).map { it.values_at("back", "start", "top", "bottom", "under", "over") }).to eq([])
        end
      end
    end

    # A row's controls in the order Tab reaches them, by their text.
    def row_controls(name)
      of = ": #{name}, WAR · 159"
      [ name, "−One fewer#{of}", "+One more#{of}", "Cut#{of}", "Move toTo Considering#{of}" ]
    end

    it "keeps every control of the fullest rows clear of the summary and the foot bar", :aggregate_failures do
      rows = build_group("Creatures", 4, Array.new(4) { worst_case_row })
      in_build(360, 640, **shell_parts(rows, action: "Cut #{"x" * 60} to #{"x" * 60}.")) do
        walked = walk_the_rows(20)
        expect(walked[:forward].map { it["name"] }).to eq(row_controls("x" * 60) * 4)
        expect(hidden(walked[:forward])).to eq([])
        expect(hidden(walked[:back])).to eq([])
      end
    end

    # The pull list's link in the panel, the count block and the parts it must be between, once it has focus.
    def panel_link
      evaluate(<<~JS)
        const rect = (selector) => document.querySelector(selector).getBoundingClientRect(), at = document.activeElement.getBoundingClientRect()
        return { name: document.activeElement.textContent.trim(), top: at.top, bottom: at.bottom,
          under: Math.max(rect("header.c-appbar").bottom, rect(".c-buildsum").bottom), over: rect(".c-buildbar").top }
      JS
    end

    # The link as Tab from "Done", and Shift+Tab from the first row, reach it, half way down the columns.
    def reach_panel_link
      [ [ ".c-build__actions a:last-child", false ], [ ".sample-rows button", true ] ].map do |from, back|
        scroll_down(0.5)
        page.execute_script("document.querySelector(arguments[0]).focus({ preventScroll: true })", from)
        press_tab(back:)
        panel_link
      end
    end

    it "brings the panel's pull list link into view from 992px, under the count", :aggregate_failures do
      in_build(1280, 700, **shell_parts(placeholder_rows(60), rest: placeholder_rows(60), action: "Cut Evolution Sage to Bulk box 2.")) do
        found = reach_panel_link
        expect(found.map { it["name"] }.uniq).to eq([ "Pull list: 3 to pull, 1 to get" ])
        expect(hidden(found)).to eq([])
      end
    end

    it "can fail: a side column stuck whole keeps the panel's link below the screen" do
      in_build(1280, 700, **shell_parts(placeholder_rows(60), rest: placeholder_rows(60), action: "Cut Evolution Sage to Bulk box 2.")) do
        add_style(".c-build:not(.c-build--adding) .c-build__side { position:sticky; align-self:start }")
        expect(hidden(reach_panel_link)).not_to be_empty
      end
    end

    it "gives a select and a text area the clearance a button has", :aggregate_failures do
      fields = %(<select aria-label="s"></select><textarea aria-label="t"></textarea><button type="button" class="probe">b</button>)
      { [ 360, 640 ] => %w[268px 278px], [ 568, 320 ] => %w[108px 217px] }.each do |(viewport, height), margins|
        in_build(viewport, height, **shell_parts(fields)) do
          found = [ "select", "textarea", "button.probe" ].map { computed(".c-buildzone.is-current #{it}", "scroll-margin-top", "scroll-margin-bottom") }
          expect(found).to eq([ margins ] * 3)
        end
      end
    end

    { "bottom" => :forward, "top" => :back }.each do |margin, direction|
      it "can fail: with no #{margin} scroll margin a row control hides, walking #{direction}" do
        in_build(360, 640, **shell_parts) do
          add_style(".c-shell--build :is(.c-main, .c-footer) :is(a, button, input, select, textarea, summary) { scroll-margin-#{margin}:0 }")
          expect(hidden(walk_the_rows(12)[direction])).not_to be_empty
        end
      end
    end

    # The control that has focus and the stuck parts that lie over any of it, a field measured with its border. A part
    # counts while it is stuck or fixed and doesn't hold the control; the app bar, the foot bar and the tab bar's own
    # controls are not judged. Nil once focus has left the page's content, at `stop` or out of the frame.
    def focus_found(stop)
      evaluate(<<~JS)
        const el = document.activeElement
        if (el === document.body || el.closest(#{stop.to_json})) return null
        if (el.closest("header.c-appbar, .c-buildbar, .c-tabbar")) return {}
        const lost = document.hasFocus() ? [] : ["the page lost system focus"]
        const at = (el.closest("label.c-input") ?? el).getBoundingClientRect()
        const covered = [...document.querySelectorAll("header.c-appbar, .c-build__side, .c-buildsum, .c-buildbar, .c-tabbar")]
          .filter((part) => !part.contains(el) && ["sticky", "fixed"].includes(getComputedStyle(part).position))
          .filter((part) => {
            const over = part.getBoundingClientRect()
            return over.height > 0 && at.top < over.bottom - 0.5 && at.bottom > over.top + 0.5 && at.left < over.right - 0.5 && at.right > over.left + 0.5
          })
          .map((part) => `${part.className} ${Math.round(part.getBoundingClientRect().top)}-${Math.round(part.getBoundingClientRect().bottom)}`)
        if (at.top < -0.5 || at.bottom > window.innerHeight + 0.5) covered.push("off screen")
        covered.push(...lost)
        return { name: (el.getAttribute("aria-label") ?? el.textContent).trim().slice(0, 40), top: Math.round(at.top), bottom: Math.round(at.bottom), covered,
          last: el === [...document.querySelectorAll(".c-footer a")].at(-1) }
      JS
    end

    # Each control of the content that focus reaches, one key press at a time, until it leaves at `stop`; going forwards it
    # also ends on the footer's last link.
    def steps(back:, stop:)
      found = []
      200.times do
        press_tab(back:)
        at = focus_found(stop) or break
        found << at.merge("way" => back ? "back" : "forward") if at.key?("name")
        break if !back && at["last"]
      end
      found
    end

    # How many controls of the content and the footer a keyboard can reach.
    def reachable
      evaluate(<<~JS)
        const controls = ".c-main :is(a, button:not([disabled]), input, summary), .c-footer a"
        return [...document.querySelectorAll(controls)].filter((el) => el.getClientRects().length > 0 && !el.closest("details:not([open]) .c-menu__list, [inert]")).length
      JS
    end

    # Tab from the app bar to the footer's last link, and Shift+Tab from there back: how many controls each way reached,
    # against how many there are, and those a stuck part lies over. Focus must never leave the page: from 640px there is no
    # tab bar after the footer, and a page that has lost system focus keeps moving focus on Shift+Tab but scrolls
    # erratically, leaving one control in three different places from one starting point. So {#focus_found} fails any step
    # taken without it.
    def walk_screen
      page.execute_script(<<~JS)
        window.scrollTo(0, 0)
        const shown = [...document.querySelectorAll("header.c-appbar a")].find((el) => el.getClientRects().length > 0)
        shown.focus({ preventScroll: true })
      JS
      forward = steps(back: false, stop: ".c-tabbar")
      ways = [ forward, [ focus_found("header.c-appbar").merge("way" => "back"), *steps(back: true, stop: "header.c-appbar") ] ]
      { reached: ways.map(&:size), there: [ reachable ] * 2, covered: ways.flatten.reject { it["covered"].empty? } }
    end

    # Spec 164 decision 5. A small phone on its side has no room for a 44px control between the app bar and three lines.
    it "gives the cuts line way to a focused control where three lines leave it no room", :aggregate_failures do
      { [ "One card", 568, 320 ] => 0, [ "One card", 639, 360 ] => 1, [ "List", 568, 320 ] => 1 }.each do |(name, viewport, height), lines|
        in_build(viewport, height, **every_screen[name]) do
          expect([ name, height, shown(".c-buildbar__cuts") ]).to eq([ name, height, lines ])
          expect(shown(".c-lastaction__text")).to eq(1)
        end
      end
    end

    # Spec 164 AC-3.9, AC-3.10 and decision 7: the whole of every screen, with its real content.
    [ [ 360, 640 ], [ 640, 360 ], [ 639, 360 ], [ 568, 320 ] ].each do |viewport, height|
      it "leaves no focused control under a stuck part on any screen at #{viewport} by #{height}", :aggregate_failures do
        every_screen.each do |name, parts|
          in_build(viewport, height, **parts) do
            walked = walk_screen
            expect([ name, walked[:reached] ]).to eq([ name, walked[:there] ])
            expect([ name, walked[:covered] ]).to eq([ name, [] ])
          end
        end
      end
    end
  end

  describe "44px" do
    # The build controls that are displayed, menus opened: each one's name and size, and whether it is a button, which
    # has to be as wide as it is high.
    def build_controls
      evaluate(<<~JS)
        document.querySelectorAll("details.c-menu").forEach((menu) => menu.open = true)
        const controls = ".c-shell--build :is(.c-btn, .c-input, .c-seg button, .c-menu__item, .c-zonetabs a, .c-appbar__back)"
        return [...document.querySelectorAll(controls)].filter((el) => el.getClientRects().length > 0).map((el) => {
          const at = el.getBoundingClientRect()
          return { name: (el.getAttribute("aria-label") ?? el.textContent).trim().slice(0, 40), css: el.className,
            width: at.width, height: at.height, button: !el.matches(".c-input") }
        })
      JS
    end

    def too_small(found) = found.select { it["height"] < 43.5 || (it["button"] && it["width"] < 43.5) }

    let(:rule) { ".c-shell--build :is(.c-btn, .c-input, .c-seg button, .c-menu__item, .c-appbar__back)" }

    # Spec 164 AC-4.4 and AC-7.3: every screen at a phone's width, and wide with a touch screen's rules.
    [ [ 360, false ], [ 1280, true ] ].each do |viewport, coarse|
      it "gives every control 44px at #{viewport}px#{" on a coarse pointer" if coarse}", :aggregate_failures do
        every_screen.each do |name, parts|
          in_build(viewport, 800, **parts) do
            apply_coarse_rules(needs: [ rule ]) if coarse
            found = build_controls
            expect(found).not_to be_empty
            expect([ name, too_small(found) ]).to eq([ name, [] ])
          end
        end
      end
    end

    it "can fail at 1280px with a fine pointer" do
      in_build(1280, 800, **every_screen["List"]) do
        cut = build_controls.find { it["name"].start_with?("Cut:") }
        expect(too_small([ cut ])).not_to be_empty
      end
    end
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
