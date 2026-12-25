require "rails_helper"

# Spec 124 Story 3 in headless Firefox (FR-2, AC-3.4, AC-3.5): the wish list's widest rows at the container widths where the layout
# changes or is tightest, the note and the over-limit line beside the collection table's hidden note, and the colours of both themes.
# The wording of the rows and the note is the request specs' (`spec/requests/wishes_spec.rb`); this file is the layout.
#
# The pages are loaded in a frame (spec/support/narrow_frame.rb), since headless Firefox won't open a window under 500px.
# Set `WISHLIST_PRICE_SHOTS` to a directory outside the repository to save the screenshots `verification.md` records.
RSpec.describe "Wishlist prices", :card_images, type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:set) { create(:catalog_set, code: "mh3", name: "Modern Horizons 3") }

  # The clock is fixed so the date reads "Nov 12" whatever year the suite runs in.
  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  before do
    widest_rows
    finish_price_run(on: Date.new(2026, 11, 12), languages: "en,ja")
    system_sign_in_as(user)
  end

  def printing(name, number:, language: "en", **attributes)
    identity = Catalog::Identity.find_by(name:) || create(:catalog_identity, name:)
    entry = create(:catalog_entry, identity:, name:, set:, number:, language:, image_url: card_image_address, **attributes)
    create(:mtg_printing, entry:, finishes: %w[nonfoil foil]).entry
  end

  # A Japanese printing priced through its English twin, which is retired here: it holds the price and is never shown.
  def through_twin(name, number:, cents:)
    seed_market_price(printing(name, number:, retired_at: 1.day.ago), cents)
    printing(name, number:, language: "ja")
  end

  def wish(max_price_cents: Wish::MAX_PRICE_CENTS, quantity: 9_999, **attributes) = create(:wish, account:, max_price_cents:, quantity:, **attributes)

  # Prices are in US dollars, the source's first currency, so an account in USD reads one currency and one in GBP reads two.
  # In name order: a price of its own; a short row; a retired printing with no price; and a twin's price for any finish.
  def widest_rows
    force = printing("Force of Will", number: "28")
    seed_market_price(force, 6_200_000)
    wish(entry: force, finish: "nonfoil")
    bolt = printing("Lightning Bolt", number: "1")
    seed_market_price(bolt, 142)
    wish(identity: bolt.identity, max_price_cents: 300, quantity: 4)
    wish(entry: printing("Mana Crypt", number: "270", retired_at: 1.day.ago), finish: "foil")
    wish(entry: through_twin("Swords to Plowshares", number: "214", cents: 6_200_000))
  end

  def over_limit_line = "Sorting by market price works for up to 3 wishes. Filter by name to sort these."

  # The list sorted by market price over a lowered limit, so the page carries the over-limit line above the rows.
  def over_limit_path
    stub_const("Wish::List::PRICE_SORT_LIMIT", 3)
    wishes_path(sort: "market")
  end

  # Loads path in a frame whose `.c-collection` is exactly `container` px wide. A row answers its container, and the page's
  # gutters and the scrollbar differ with the width and the platform, so the frame is corrected by what it measured.
  def open_at_container(path, container)
    width = container + 80
    found = nil
    3.times do
      open_in_narrow_frame(path, width:, ready: ".c-collection", height: 1300)
      found = within_narrow_frame { page.evaluate_script("document.querySelector('.c-collection').clientWidth") }
      break if found == container

      width += container - found
    end
    expect(found).to eq(container)
  end

  def shown_prices = page.all(".c-wish__prices", visible: :visible).map { it.text.squish }

  # What isn't read whole on the list, in words: a part outside the collection or clipped, a figure, tag or sentence of the
  # prices broken across lines inside a word, parts of one row that overlap, or anything that scrolls sideways.
  def faults
    page.evaluate_script(<<~'JS')
      (() => {
        const faults = []
        const collection = document.querySelector(".c-collection").getBoundingClientRect()
        const said = (element) => element.className + ": " + element.textContent.trim().replace(/\s+/g, " ")
        const parts = ".c-wish__name, .c-wish__printing, .c-wish__counts, .c-wish__market, .c-wish__pay, .c-wish .is-data, " +
          ".c-price__tag, .c-wish .c-badge, .c-price__note, .c-wish__menu summary"
        for (const element of document.querySelectorAll(parts)) {
          const box = element.getBoundingClientRect()
          if (!(box.width > 0 && box.height > 0 && box.left >= collection.left - 0.5 && box.right <= collection.right + 0.5)) faults.push("outside " + said(element))
        }
        for (const element of document.querySelectorAll("main, main *")) {
          if (element.clientWidth > 1 && element.scrollWidth > element.clientWidth + 1) faults.push("scrolls sideways " + said(element))
        }
        const linesOf = (node, start, end) => {
          const range = document.createRange()
          range.setStart(node, start)
          range.setEnd(node, end)
          return new Set([ ...range.getClientRects() ].filter((rect) => rect.width > 0).map((rect) => Math.round(rect.top))).size
        }
        for (const element of document.querySelectorAll(".c-wish__counts, .c-wish__prices, .c-price__note")) {
          const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT)
          for (let node = walker.nextNode(); node; node = walker.nextNode()) {
            for (const word of node.data.matchAll(/\S+/g)) {
              if (linesOf(node, word.index, word.index + word[0].length) > 1) faults.push("broken word " + word[0])
            }
          }
        }
        for (const badge of document.querySelectorAll(".c-wish .c-badge")) {
          if (badge.scrollHeight > badge.clientHeight + 1) faults.push("wrapped " + said(badge))
        }
        for (const row of document.querySelectorAll(".c-wish")) {
          const boxes = [ ".c-wish__image", ".c-wish__body", ".c-wish__prices", ".c-wish__menu" ].map((part) => [ part, row.querySelector(part).getBoundingClientRect() ])
          boxes.forEach(([ one, a ], index) => boxes.slice(index + 1).forEach(([ other, b ]) => {
            if (Math.min(a.right, b.right) - Math.max(a.left, b.left) > 0.5 && Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 0.5) faults.push("overlap " + one + " " + other)
          }))
        }
        return faults
      })()
    JS
  end

  # Saves the frame as `<name>.png` under `WISHLIST_PRICE_SHOTS`, with a picture in every thumbnail slot; nothing without it.
  def screenshot(name)
    directory = ENV["WISHLIST_PRICE_SHOTS"]
    return if directory.blank?

    within_narrow_frame { give_card_pictures(".c-wish__image img", [ card_picture(63, 88) ]) }
    FileUtils.mkdir_p(directory)
    find("#narrow").native.save_screenshot(File.join(directory, "#{name}.png"))
  end

  describe "the widest rows (AC-3.4)" do
    # One currency: "Market from $62,000.00" with the twin's tag and the success badge on one row.
    def in_dollars
      [ "Market $62,000.00 You'd pay $99,999,999.99 At or under your price",
        "Market from $1.42 You'd pay $3.00 At or under your price",
        "No market price You'd pay $99,999,999.99",
        "Market from $62,000.00 English printing You'd pay $99,999,999.99 At or under your price" ]
    end

    # Two currencies: "Market from $62,000.00 USD" with the twin's tag beside "You'd pay £99,999,999.99", and no badge.
    def in_pounds
      [ "Market $62,000.00 USD You'd pay £99,999,999.99",
        "Market from $1.42 USD You'd pay £3.00",
        "No market price You'd pay £99,999,999.99",
        "Market from $62,000.00 USD English printing You'd pay £99,999,999.99" ]
    end

    { "USD" => :in_dollars, "GBP" => :in_pounds }.each do |currency, expected|
      it "reads every figure and tag whole at 313, 639, 640, 899 and 900px of container, in #{currency}", :aggregate_failures do
        account.update!(currency:)
        path = over_limit_path

        [ 313, 639, 640, 899, 900 ].each do |container|
          open_at_container(path, container)
          expect(narrow_frame_fits?).to be(true), "#{container}px: the page scrolls sideways"
          within_narrow_frame do
            expect(shown_prices).to eq(send(expected))
            expect(page).to have_css("p.c-price__note", text: over_limit_line, visible: :visible)
            expect(page).to have_css("ul.c-wishlist ~ p.c-price__note", text: "as of Nov 12", visible: :visible)
            expect(faults).to be_empty, "#{container}px: #{faults}"
          end
          screenshot("container-#{container}-#{currency.downcase}")
        end
      end
    end

    # The measure can fail: a prices block too narrow for a figure breaks it inside the word.
    it "flags a figure that breaks across lines" do
      open_at_container(wishes_path, 313)
      within_narrow_frame do
        add_style(".c-wish__prices { max-width:60px }")
        expect(faults).to include("broken word $99,999,999.99")
      end
    end
  end

  describe "the note under a list and under the table (AC-3.4)" do
    before { create(:lot, account:, entry: Catalog::Entry.find_by!(number: "1"), finish: "nonfoil", condition: "near_mint") }

    it "shows the wish list's note at 640px and 899px and still hides the table's", :aggregate_failures do
      path = over_limit_path

      [ 640, 899 ].each do |container|
        open_at_container(path, container)
        within_narrow_frame do
          expect(page).to have_css("p.c-price__note", text: over_limit_line, visible: :visible)
          expect(page).to have_css("ul.c-wishlist ~ p.c-price__note", text: "TCGplayer market price via Scryfall · as of Nov 12", visible: :visible)
        end

        open_at_container(collection_path(view: "table"), container)
        within_narrow_frame do
          expect(page).to have_css("table.c-table ~ p.c-price__note", visible: :all)
          expect(page).to have_no_css("p.c-price__note", visible: :visible)
        end
      end
    end
  end

  describe "the themes (AC-3.5)" do
    # The token each part of the list is written in, by selector.
    def inks
      { ".c-wish__market:not(.is-muted)" => "--ink", ".c-wish__market .is-data" => "--ink", ".c-wish__market.is-muted" => "--ink-muted",
        ".c-wish__pay" => "--ink", ".c-wish__pay .is-data" => "--ink", ".c-price__tag" => "--ink", ".c-wish .c-badge--success" => "--success",
        "ul.c-wishlist ~ p.c-price__note" => "--ink-muted", "p.c-price__note:has(+ ul.c-wishlist)" => "--ink-muted" }
    end

    # Pins the theme and waits until the page's surface and every part's colour are the theme's: colours ease for a moment, and
    # a reading taken at once is a blend of the two themes.
    def settle_theme(name)
      theme(name)
      page.document.synchronize(5) do
        wrong = { "body" => [ computed("body", "background-color").first, token("--surface") ] }
        inks.each { |selector, ink| wrong[selector] = [ computed(selector, "color").first, token(ink) ] }
        wrong.reject! { |_, (found, wanted)| found == wanted }
        raise Capybara::ExpectationNotMet, "#{name}: #{wrong}" if wrong.any?
      end
    end

    # WCAG 2 contrast ratio of two computed colours.
    def contrast(one, other)
      light, dark = [ one, other ].map do |colour|
        red, green, blue = colour.scan(/[\d.]+/).first(3).map { |channel| (c = channel.to_f / 255) <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
        0.2126 * red + 0.7152 * green + 0.0722 * blue
      end.sort.reverse
      (light + 0.05) / (dark + 0.05)
    end

    it "reads in light and dark", :aggregate_failures do
      path = over_limit_path

      [ 1280, 390 ].product(%w[light dark]).each do |width, name|
        open_in_narrow_frame(path, width:, ready: "ul.c-wishlist", height: 1300)
        within_narrow_frame do
          settle_theme(name)
          surface = token("--surface")
          inks.each_key do |selector|
            expect(page).to have_css(selector, visible: :visible)
            expect(contrast(computed(selector, "color").first, surface)).to be >= 4.5, "#{selector} at #{width}px in #{name}"
          end
          expect(faults).to be_empty, "#{width}px in #{name}: #{faults}"
        end
        expect(narrow_frame_fits?).to be(true), "#{width}px in #{name}: the page scrolls sideways"
        screenshot("#{name}-#{width}")
      end
    end
  end
end
