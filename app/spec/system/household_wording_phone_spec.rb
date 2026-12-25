require "rails_helper"

# Spec 127 AC-4.2: the household's words are longer than the ones they stand for, so the pages that say them are read at
# 360px: no sideways scroll, and no changed control or line cut off.
RSpec.describe "The household collection's words at 360px", type: :system do
  let(:member) { household_of_two.last }
  let(:household) { household_collection_of(member) }
  let(:set) { create(:catalog_set, code: "mom", name: "March of the Machine") }
  let(:card) { printing("Lightning Bolt", "123") }
  let(:missing) { printing("Counterspell", "124") }

  def printing(name, number)
    create(:mtg_printing, finishes: %w[nonfoil foil],
      entry: create(:catalog_entry, identity: create(:catalog_identity, name:), name:, set:, number:)).entry
  end

  before do
    create(:lot, account: household, entry: card, finish: "foil")
    create(:wish, account: household, entry: card, quantity: 2)
    missing
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(member)
    use_household_collection(member)
    visit collection_path
  end

  # A phone's 360px is its viewport. The narrow frame's classic scrollbar is taken out of its width, so the viewport frame.
  def open_at_360(path, ready: "main")
    expect(open_in_viewport_frame(path, viewport: 360, ready:)).to eq(360)
    expect(narrow_frame_fits?).to be(true), "#{path} scrolls sideways at 360px"
  end

  # The text of each element matching selector that is cut off: its box or its text past a side of the viewport or of an
  # ancestor that clips, or content larger than a box of its own that hides it.
  def cut(selector)
    page.evaluate_script(<<~JS, selector)
      [ ...document.querySelectorAll(arguments[0]) ].filter((element) => {
        if (!element.getClientRects().length) return false
        const hides = (style) => [ "hidden", "clip" ].includes(style)
        const own = getComputedStyle(element)
        if (hides(own.overflowX) && element.scrollWidth > element.clientWidth + 1) return true
        if (hides(own.overflowY) && element.scrollHeight > element.clientHeight + 1) return true
        const room = { left: 0, right: document.documentElement.clientWidth }
        for (let parent = element.parentElement; parent && parent !== document.body; parent = parent.parentElement) {
          if (getComputedStyle(parent).overflowX === "visible") continue
          const box = parent.getBoundingClientRect()
          room.left = Math.max(room.left, box.left)
          room.right = Math.min(room.right, box.right)
        }
        const text = document.createRange()
        text.selectNodeContents(element)
        return [ element.getBoundingClientRect(), ...text.getClientRects() ]
          .some((rect) => rect.width > 0 && (rect.left < room.left - 0.5 || rect.right > room.right + 0.5))
      }).map((element) => element.textContent.trim().replace(/\s+/g, " "))
    JS
  end

  # Waits for selector to say text, then expects nothing matching selector to be cut off.
  def expect_whole(selector, text)
    expect(page).to have_css(selector, text:)
    expect(cut(selector)).to eq([])
  end

  # The search field's placeholder, and whether its words fit inside the field: an input cuts them without scrolling.
  def search_placeholder
    page.evaluate_script(<<~JS)
      (() => { const input = document.querySelector(".c-filterbar input[type=search]")
        const style = getComputedStyle(input)
        const context = document.createElement("canvas").getContext("2d")
        context.font = `${style.fontWeight} ${style.fontSize} ${style.fontFamily}`
        const room = input.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
        return [ input.placeholder, context.measureText(input.placeholder).width <= room ] })()
    JS
  end

  def expect_at_360_bulk_mode
    open_at_360(collection_path(bulk: 1, q: "Nothing of this name"), ready: ".c-bulkhead")
    within_narrow_frame do
      expect(search_placeholder).to eq([ "Search the household collection", true ])
      expect_whole(".c-empty", "No cards in the household collection match")
    end
  end

  def expect_at_360_card_pages
    open_at_360(catalog_entry_path(card), ready: ".c-wish__onlist")
    within_narrow_frame do
      expect_whole(".c-section__title", "Household copies")
      expect_whole(".c-wish__onlist", "On the household wishlist: want 2")
    end
    open_at_360(catalog_entry_path(missing))
    within_narrow_frame do
      expect_whole(".c-empty", "The household collection doesn't have this card yet.")
      expect_whole(".c-empty", "This card isn't in any of the household collection's decks.")
    end
  end

  def expect_at_360_wishlist
    open_at_360(wishes_path, ready: ".c-wish__counts")
    within_narrow_frame { expect_whole(".c-wish__counts", "The household owns 1") }
  end

  def expect_at_360_deck_page
    deck = create(:deck, account: household)
    %w[nonfoil foil].each { create(:deck_proxy, account: household, zone: deck.zone("main"), entry: card, finish: it) }
    open_at_360(deck_path(deck), ready: ".c-proxy")
    within_narrow_frame do
      find("summary[aria-label='Actions for Lightning Bolt MOM · 123']").click
      expect_whole(".c-menu[open] .c-menu__item", "Use a household copy for Foil proxy")
      expect(page_fits_sideways?).to be(true)
    end
  end

  # One line whose wish is gone since, for the longer tag, and one added at this width, for the line and its status.
  def expect_at_360_number_entry
    changed = NumberEntry.add!(account: household, user: member, entry: missing, quantity: 1, finish: "nonfoil", line_key: "a" * 32,
      destination: "wishlist")
    changed.line.wish.destroy!
    open_at_360(collection_number_entry_path(type: "mtg", set: "mom", language: "en", to: "wishlist"), ready: "#line_number")
    within_narrow_frame do
      find_field("Number").send_keys("123", :enter)
      expect_whole(".c-status__message", "to the household wishlist.")
      expect_whole("#number_entry_list .c-list__meta", "on the household wishlist")
      expect_whole("#number_entry_list .c-tag", "Changed in the household wishlist")
      expect_whole("#number_entry_list .c-btn", "Undo")
      expect(page_fits_sideways?).to be(true)
    end
  end

  def expect_at_360_scanner
    expect(open_scanner_frame(width: 360, height: 640)).to eq(360)
    within_narrow_frame do
      show_synthetic_card
      click_on "Capture"
      find("button[aria-label='Add Lightning Bolt MOM · 123 Foil']", wait: 30).click
      expect(page).to have_css("#scanner_added_text", text: "Added Lightning Bolt")
      click_on "Undo"
      expect_whole("#scanner_added_text", "from the household collection.")
      expect_whole(".c-scan__line--added", "from the household collection.")
      expect(page_fits_sideways?).to be(true)
    end
  end

  it "keeps the household's longer words inside 360px (AC-4.2)", :aggregate_failures do
    expect_at_360_bulk_mode
    expect_at_360_card_pages
    expect_at_360_wishlist
    expect_at_360_deck_page
    expect_at_360_number_entry
    expect_at_360_scanner
  end
end
