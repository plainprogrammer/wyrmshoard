require "rails_helper"

# Spec 110 AC-1.6, AC-5.1 and AC-5.2 in headless Firefox: what a phone reads of the list, where the card page's line sits and
# the six-link header. Firefox won't open a window narrower than 500px, so the widths are a frame's.
RSpec.describe "Wishlist", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }
  let(:account) { user.account }

  def printing(name)
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, name:, identity: create(:catalog_identity, name:))).entry
  end

  # Every name, counts line and price of the list: its text, and whether it is drawn whole inside the page's width.
  def row_parts
    page.evaluate_script(<<~JS)
      [ ...document.querySelectorAll(".c-wish__name, .c-wish__counts, .c-wish__pay") ].map((el) => {
        const box = el.getBoundingClientRect()
        return { text: el.textContent.trim().replace(/\\s+/g, " "),
                 whole: box.width > 0 && box.left >= 0 && box.right <= document.documentElement.clientWidth && el.scrollWidth <= el.clientWidth + 1 }
      })
    JS
  end

  # AC-1.6: the longest name a card has (141 characters, here with no space to break at), a 200-character note with none, the
  # most copies and the most money.
  it "reads every row at 360px without sideways scroll, opened from More", :aggregate_failures do
    long = "W" * 141
    create(:wish, account:, identity: create(:catalog_identity, name: long), quantity: 9_999, max_price_cents: Wish::MAX_PRICE_CENTS, note: "n" * 200)
    create(:wish, account:, entry: printing("Sol Ring"), finish: "foil", quantity: 9_999, max_price_cents: Wish::MAX_PRICE_CENTS)
    system_sign_in_as(user)

    expect(open_in_viewport_frame(more_path, viewport: 360, ready: ".c-more")).to eq(360)
    within_narrow_frame do
      within("main") { click_link "Wishlist" }
      expect(page).to have_css("ul.c-wishlist li.c-wish", count: 2)
      expect(page_fits_sideways?).to be(true)
      expect(row_parts.reject { it["whole"] }).to be_empty
      expect(row_parts.map { it["text"] }).to eq([
        "Sol Ring", "Want 9,999 · You own 0", "You'd pay $99,999,999.99",
        long, "Want 9,999 · You own 0", "You'd pay $99,999,999.99" ])
    end
  end

  # AC-5.1: the line pulls itself up under the head elsewhere, which inside a face section would draw it over the type line.
  it "shows the card page line between the type line and the rules text without overlap", :aggregate_failures do
    entry = printing("Lightning Bolt")
    create(:wish, account:, identity: entry.identity, quantity: 3)
    system_sign_in_as(user)

    [ 1280, 360 ].each do |width|
      open_in_narrow_frame(catalog_entry_path(entry), width:, ready: ".c-wish__onlist")
      within_narrow_frame do
        type, line, rules = [ ".c-face .c-item__type", ".c-wish__onlist", ".c-face .c-rules" ].map { box(it) }
        expect(line["height"]).to be > 0
        expect(line["top"]).to be >= type["bottom"], "#{width}px: the line overlaps the type line"
        expect(rules["top"]).to be >= line["bottom"], "#{width}px: the rules text overlaps the line"
      end
    end
  end

  it "fits the six header links on one line at 640px, Wishlist current on the list", :aggregate_failures do
    system_sign_in_as(user)

    open_in_narrow_frame(wishes_path, width: 640, ready: ".c-appbar__nav")
    within_narrow_frame do
      expect(header_fit["links"]).to eq(6)
      expect(header_fits?(header_fit)).to be(true)
      expect(page).to have_css(".c-appbar__nav a[aria-current=page]", text: "Wishlist")
    end
  end
end
