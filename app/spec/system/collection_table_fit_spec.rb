require "rails_helper"

# Issue #208: just above the 640px breakpoint the wide table's other columns need about 531px, so a name column that held
# its whole name pushed the table past .c-collection for a container of 640 to about 670px, even with a short place name.
# The name column gives (one line, an ellipsis) in a band of 640 to 699px of container, so the table is never wider than its
# container from 640px up for a short name. From 700px up the place line gives instead (spec 048), and for 700 to 819px the
# cells' side padding is tighter for the rows in which nothing else can give (#536).
# A frame is 95px wider than its container: 735px is a container of 640px, 740px of 645px, 800px of 705px.
RSpec.describe "The wide collection table's fit", type: :system do
  let(:user) { system_sign_in_as(create(:user)) }
  let(:table_path) { collection_path(view: "table") }
  let(:spaced) { "Blue binder, shelf three, left side, behind the board games." } # 60 code points, as spec 048's

  def own(name, place)
    owned_printing(name, account: user.account, set: create(:catalog_set, code: "mh3"), number: "146",
                         location: create(:location, account: user.account, name: place))
  end

  # Measured in the narrow frame, from the top page (as collection_row_place_spec's #measures): the table's width and its
  # container's, and how many lines the name's link takes (a clamped name still lays out its second line, hidden).
  def measure_fit
    page.evaluate_script(<<~JS).symbolize_keys
      (() => {
        const doc = document.getElementById("narrow").contentWindow.document
        const range = doc.createRange()
        range.selectNodeContents(doc.querySelector(".c-table__name a"))
        return { table: doc.querySelector("table.c-table").getBoundingClientRect().width,
                 container: doc.querySelector(".c-collection").clientWidth,
                 lines: range.getClientRects().length }
      })()
    JS
  end

  def measure_at(width, path)
    expect(open_in_narrow_frame(path, width:, ready: "td.c-table__place")).to eq([ width, true ])
    measure_fit
  end

  describe "with a short place name" do
    [ 735, 740, 760, 800, 1280 ].each do |width|
      it "is no wider than .c-collection at a #{width}px frame", :aggregate_failures do
        own("Lightning Bolt", "Binder")
        visit table_path
        seen = measure_at(width, table_path)
        expect(seen[:table]).to be <= seen[:container] + 0.5
      end
    end
  end

  describe "in bulk mode, which adds a checkbox column" do
    [ 735, 740, 760, 800 ].each do |width|
      it "is no wider than .c-collection at a #{width}px frame", :aggregate_failures do
        own("Lightning Bolt", "Binder")
        visit collection_path(view: "table", bulk: 1)
        seen = measure_at(width, collection_path(view: "table", bulk: 1))
        expect(seen[:table]).to be <= seen[:container] + 0.5
      end
    end
  end

  describe "with a long card name" do
    it "cuts the name to one line at 740px, whole in its link's text, and still fits", :aggregate_failures do
      name = "Sword of Fire and Ice and Other Long Names of Cards"
      own(name, "Binder")
      visit table_path
      seen = measure_at(740, table_path)
      expect(seen[:table]).to be <= seen[:container] + 0.5
      expect(seen[:lines]).to be > 1 # laid out on more than one line, all but the first clamped away
      within_narrow_frame { expect(find(".c-table__item a").text).to eq(name) }
    end

    it "keeps the name where it is when a keyboard focus reaches its link", :aggregate_failures do
      own("Lightning Bolt", "Binder")
      visit table_path
      open_in_narrow_frame(table_path, width: 740, ready: "td.c-table__place")
      within_narrow_frame do
        find(".c-table__item a").evaluate_script("this.focus()")
        expect(page.evaluate_script("[...document.querySelectorAll('.c-table__name, .c-table__name a')].map((el) => el.scrollTop)")).to eq([ 0, 0 ])
      end
    end
  end

  # Issue #536: from 700px of container nothing in these rows can give (the name's band stops at 699px and the Location column
  # is already as narrow as its content), so the collection table's cells take space-1 side padding for 700 to 819px.
  describe "with a 20-character name, a paid price and a wide finish or currency (#536)" do
    # The account keeps one location either way, so the Location column shows and an unplaced row reads "No location".
    def own_wide_row(finish: "etched", currency: "GBP", placed: true, paid: 1200, quantity: 1)
      user.account.update!(currency:)
      binder = create(:location, account: user.account, name: "Blue binder")
      owned_printing("Swords to Plowshares", account: user.account, set: create(:catalog_set, code: "mh3"), number: "214",
                     location: (binder if placed), price_paid_cents: paid, quantity:, finish:, condition: "near_mint")
    end

    # Pins .c-collection in the open frame to each width, so the band's edges are exact on every platform (a frame's scrollbar
    # differs), and reads the first header's and cell's computed padding (top, then side) and whether the table fits.
    def at_edges
      page.evaluate_script(<<~JS).to_h { [ it["width"], it.values_at("head", "cell", "fits") ] }
        [699, 700, 819, 820].map((width) => {
          const doc = document.getElementById("narrow").contentWindow.document
          const container = doc.querySelector(".c-collection")
          container.style.width = `${width}px`
          const padding = (selector) => { const style = getComputedStyle(doc.querySelector(selector)); return `${style.paddingTop} ${style.paddingLeft}` }
          return { width: container.clientWidth, head: padding("table.c-table th"), cell: padding("table.c-table td"),
                   fits: doc.querySelector("table.c-table").getBoundingClientRect().width <= width + 0.5 }
        })
      JS
    end

    def expected_edges
      wide, tight = "8px 12px", "8px 4px" # space-2 above and below at every width
      { 699 => [ wide, wide, true ], 700 => [ tight, tight, true ], 819 => [ tight, tight, true ], 820 => [ wide, wide, true ] }
    end

    {
      "the issue's row (nonfoil, placed, GBP)" => { finish: "nonfoil" },
      "an etched row placed, GBP" => {},
      "an etched row placed, CHF" => { currency: "CHF" },
      "an etched row placed, CAD" => { currency: "CAD" },
      "an etched row with no location, GBP" => { placed: false },
      "an etched row with no location, CHF" => { currency: "CHF", placed: false },
      "an etched row with no location, CAD" => { currency: "CAD", placed: false },
      "a nonfoil row with no location, CHF" => { finish: "nonfoil", currency: "CHF", placed: false },
      "a nonfoil row with no location, CAD" => { finish: "nonfoil", currency: "CAD", placed: false },
      "the extreme row (1,200.00 paid, 9,999 copies)" => { paid: 120_000, quantity: 9999 }
    }.each do |label, row|
      it "fits #{label} at an 800px frame and at the band's edges, the name whole", :aggregate_failures do
        own_wide_row(**row)
        visit table_path
        seen = measure_at(800, table_path)
        expect(seen[:table]).to be <= seen[:container] + 0.5
        expect(seen[:lines]).to eq(1)
        expect(at_edges).to eq(expected_edges)
      end
    end

    { "an etched row with no location, CHF" => { currency: "CHF", placed: false }, "the extreme row" => { paid: 120_000, quantity: 9999 } }.each do |label, row|
      it "fits #{label} in bulk mode at an 800px frame and at the band's edges", :aggregate_failures do
        own_wide_row(**row)
        path = collection_path(view: "table", bulk: 1)
        visit path
        seen = measure_at(800, path)
        expect(seen[:table]).to be <= seen[:container] + 0.5
        expect(at_edges).to eq(expected_edges)
      end
    end
  end

  describe "with a long place name (spec 048)" do
    [ 800, 900, 1024 ].each do |width|
      it "keeps the card name whole at a #{width}px frame, as the wrapping place line gives instead", :aggregate_failures do
        own("Lightning Bolt", spaced)
        visit table_path
        seen = measure_at(width, table_path)
        expect(seen[:table]).to be <= seen[:container] + 0.5
        expect(seen[:lines]).to eq(1)
      end
    end
  end
end
