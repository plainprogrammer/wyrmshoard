require "rails_helper"

# Spec 101 in the browser (decision 8; AC-2.4, AC-7.1): the market price block on the card page and the Market column of the
# collection table, in both themes, wide and on a phone, for a collector and for a visitor of an open catalog, and that the
# price text is readable and the pages don't scroll sideways. The values and the wording are the request specs'
# (`spec/requests/catalog/card_page_prices_spec.rb`, `spec/requests/collection_prices_spec.rb`); this file is the layout.
# Phone widths are loaded in a frame (spec/support/narrow_frame.rb), since headless Firefox won't open a window under 500px.
RSpec.describe "Market price", type: :system do
  let(:user) { create(:user) }
  let(:entry) do
    set = create(:catalog_set, code: "mh3", name: "Modern Horizons 3")
    owned_printing(card_name, account: user.account, set:, number: "214", finishes: %w[nonfoil foil], finish: "nonfoil", condition: "near_mint").entry
  end

  # What the examples that need another card, price or lot override: the realistic worst row below does.
  def card_name = "Lightning Bolt"
  def foil_cents = 310
  def japanese_lot_options = {}

  # The dark theme's surface, from tokens.css; the page has reached it when the body paints this.
  def dark_surface = "rgb(22, 21, 19)"
  def card_path = catalog_entry_path(entry)
  def table_path = collection_path(view: "table")

  # The clock is fixed so the date reads "Nov 12" whatever year the suite runs in.
  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  # The English nonfoil copy (priced for itself, made by `entry`) and a Japanese foil copy of the same card (priced through its
  # English twin).
  before do
    japanese = create(:catalog_entry, identity: entry.identity, name: card_name, set: entry.set, number: "214", language: "ja")
    create(:mtg_printing, entry: japanese, finishes: %w[nonfoil foil])
    create(:lot, account: user.account, entry: japanese, finish: "foil", condition: "near_mint", **japanese_lot_options)
    seed_market_price(entry, 142, finish: "nonfoil")
    seed_market_price(entry, foil_cents, finish: "foil")
    finish_price_run(on: Date.new(2026, 11, 12), languages: "en,ja")
  end

  # Pins the theme on the document the driver is in (the page, or the frame inside within_narrow_frame), and waits for the
  # surface to paint it: the page's colours ease for a moment, and a reading taken at once is a blend of the two themes.
  def use_theme(name)
    page.execute_script("document.documentElement.dataset.theme = #{name.to_json}")
    return unless name == "dark"

    page.document.synchronize(5) do
      raise Capybara::ExpectationNotMet, "the page is not dark yet" unless page.evaluate_script("getComputedStyle(document.body).backgroundColor") == dark_surface
    end
  end

  def block_fits? = page.evaluate_script("(() => { const block = document.getElementById('market-price'); return block.scrollWidth <= block.clientWidth })()")

  # Whether the table is no wider than the collection around it, the measure of `collection_table_fit_spec.rb`; call it inside the frame.
  def table_fits_container?
    page.evaluate_script("document.querySelector('table.c-table').getBoundingClientRect().width <= document.querySelector('.c-collection').clientWidth + 0.5")
  end

  def row_texts = page.all("#market-price .c-price__row", visible: :visible).map { it.text.squish }

  def sees_block
    expect(page).to have_css("#market-price", visible: :visible)
    expect(row_texts).to eq([ "Nonfoil $1.42", "Foil $3.10" ])
    expect(page).to have_css("#market-price .c-price__source", text: "TCGplayer market price via Scryfall · as of Nov 12", visible: :visible)
    expect(block_fits?).to be(true)
  end

  describe "the card page" do
    before { system_sign_in_as(user) }

    it "shows its prices in light and dark at wide and phone widths", :aggregate_failures do # AC-7.1
      %w[light dark].each do |theme|
        visit card_path
        use_theme(theme)
        sees_block

        expect(open_in_narrow_frame(card_path, width: 390, height: 844, ready: "#market-price")).to eq([ 390, true ])
        within_narrow_frame do
          use_theme(theme)
          sees_block
        end
      end
    end

    it "does not scroll sideways at 360px", :aggregate_failures do
      %w[light dark].each do |theme|
        expect(open_in_narrow_frame(card_path, width: 360, ready: "#market-price")).to eq([ 360, true ])
        within_narrow_frame { use_theme(theme) }
        expect(narrow_frame_fits?).to be(true)
      end
    end
  end

  describe "the collection table" do
    before { system_sign_in_as(user) }

    it "shows its Market column on a wide page and the price in the name line on a phone", :aggregate_failures do # AC-2.4
      visit table_path
      expect(page).to have_css("th.is-num", text: "Market", visible: :visible)
      expect(page.all("tbody td.is-num.is-opt", visible: :visible).map { it.text.squish }).to include("$1.42", "$3.10 English printing")
      expect(page).to have_css("td .c-price__tag", text: "English printing", visible: :visible)
      expect(page).to have_css("p.c-price__note", text: "TCGplayer market price via Scryfall · as of Nov 12", visible: :visible)

      expect(open_in_narrow_frame(table_path, width: 390, ready: "tbody tr:first-child")).to eq([ 390, true ])
      within_narrow_frame do
        expect(page).to have_no_css("th", text: "Market", visible: :visible)
        expect(page).to have_no_css("td .c-price__tag", visible: :visible) # the cell's tag is hidden with the column
        lines = page.all(".c-table__sub", visible: :visible).map { it.text.squish }
        expect(lines).to contain_exactly(a_string_ending_with("Nonfoil · NM · EN · $1.42"), a_string_ending_with("Foil · NM · JA · $3.10 English printing"))
        expect(page).to have_css("p.c-price__note", text: "as of Nov 12", visible: :visible)
      end
    end

    # A frame is 95px wider than its container: 800px is a container of 705px, 995px of 900px.
    it "hides the Market column and the note in a container of 640 to 899px, and shows them from 900px", :aggregate_failures do
      expect(open_in_narrow_frame(table_path, width: 800, ready: "tbody tr:first-child")).to eq([ 800, true ])
      within_narrow_frame do
        expect(table_fits_container?).to be(true)
        expect(page).to have_no_css("th", text: "Market", visible: :visible)
        expect(page).to have_no_css("td.c-table__market", visible: :visible)
        expect(page).to have_no_css("p.c-price__note", visible: :visible)
      end

      expect(open_in_narrow_frame(table_path, width: 995, ready: "tbody tr:first-child")).to eq([ 995, true ])
      within_narrow_frame do
        expect(page).to have_css("th", text: "Market", visible: :visible)
        expect(page).to have_css("p.c-price__note", text: "as of Nov 12", visible: :visible)
      end
    end

    it "does not scroll sideways at 360px", :aggregate_failures do
      %w[light dark].each do |theme|
        expect(open_in_narrow_frame(table_path, width: 360, ready: "tbody tr:first-child")).to eq([ 360, true ])
        within_narrow_frame { use_theme(theme) }
        expect(narrow_frame_fits?).to be(true)
      end
    end
  end

  # The widest realistic row: a 20-character name, a place that makes the Location column show, a paid price, a twin's three-digit
  # price with its tag and, for a GBP account, the currency code after it ("$120.00 USD"). Measured, its table needs 860px: it fits a
  # container from 900px up with the column shown, and the column is hidden below (spec 101 AC-2.8). A frame is 95px wider than its
  # container on a Mac: 900px is 805px, 995px is 900px. The offset differs a little by platform (on CI's Linux Firefox a 994px frame
  # showed the column, so its container was already 900px or more), so the hidden side is asserted well inside the band, at 980px, not on its edge.
  describe "the widest realistic row" do
    def card_name = "Swords to Plowshares"
    def foil_cents = 12_000
    def japanese_lot_options = { price_paid_cents: 1200, location: create(:location, account: user.account, name: "Blue binder") }

    before do
      user.account.update!(currency: "GBP")
      system_sign_in_as(user)
    end

    [ 900, 980 ].each do |width|
      it "hides the Market column and fits a #{width}px frame", :aggregate_failures do
        expect(open_in_narrow_frame(table_path, width:, ready: "tbody tr:first-child")).to eq([ width, true ])
        within_narrow_frame do
          expect(table_fits_container?).to be(true)
          expect(page).to have_no_css("th", text: "Market", visible: :visible)
          expect(page).to have_no_css("p.c-price__note", visible: :visible)
        end
      end
    end

    [ 995, 1024, 1280 ].each do |width|
      it "shows the price and its tag and fits a #{width}px frame", :aggregate_failures do
        expect(open_in_narrow_frame(table_path, width:, ready: "tbody tr:first-child")).to eq([ width, true ])
        within_narrow_frame do
          expect(table_fits_container?).to be(true)
          expect(page).to have_css("th", text: "Location", visible: :visible)
          expect(page.all("td.c-table__market", visible: :visible).map { it.text.squish }).to include("$1.42 USD", "$120.00 USD English printing")
        end
      end
    end

    it "labels the tagged price in the phone line, before the place", :aggregate_failures do # AC-4.9
      expect(open_in_narrow_frame(table_path, width: 390, ready: "tbody tr:first-child")).to eq([ 390, true ])
      within_narrow_frame do
        lines = page.all(".c-table__sub", visible: :visible).map { it.text.squish }
        expect(lines).to include(a_string_ending_with("Foil · NM · JA · $120.00 USD English printing · Blue binder"))
      end
    end
  end

  describe "a visitor of an open catalog", :public_catalog do
    it "sees the prices on the card page" do
      visit card_path
      expect(page).to have_no_css(".c-avatar")
      sees_block
    end
  end

  describe "contrast" do
    # WCAG 2 contrast ratio of two computed colours (the footer spec's measure).
    def contrast(one, other)
      light, dark = [ one, other ].map do |colour|
        red, green, blue = colour.scan(/[\d.]+/).first(3).map { |channel| (c = channel.to_f / 255) <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
        0.2126 * red + 0.7152 * green + 0.0722 * blue
      end.sort.reverse
      (light + 0.05) / (dark + 0.05)
    end

    # --brand in tokens.css, as computed (the footer spec's values): the colour of a link.
    def brand_colours = { "light" => "rgb(19, 89, 90)", "dark" => "rgb(95, 183, 178)" }

    # The text colour of an element and the first opaque background behind it, as computed.
    def colours_of(selector)
      page.evaluate_script(<<~JS, selector)
        ((selector) => {
          const element = document.querySelector(selector)
          let ground = element
          while (ground && /rgba\\(.*, 0\\)|transparent/.test(getComputedStyle(ground).backgroundColor)) ground = ground.parentElement
          return { text: getComputedStyle(element).color, ground: getComputedStyle(ground || document.documentElement).backgroundColor }
        })(arguments[0])
      JS
    end

    it "gives the price text and the muted source line at least 4.5:1 in both themes, and the source's name the brand colour", :aggregate_failures do # AC-7.1
      system_sign_in_as(user)
      %w[light dark].each do |theme|
        visit card_path
        use_theme(theme)
        expect(colours_of("#market-price .c-price__source a")["text"]).to eq(brand_colours.fetch(theme))
        [ "#market-price .c-price__amount", "#market-price .c-price__finish", "#market-price .c-price__source" ].each do |selector|
          found = colours_of(selector)
          expect(contrast(found["text"], found["ground"])).to be >= 4.5, "#{selector} in #{theme}: #{found}"
        end
      end
    end
  end
end
