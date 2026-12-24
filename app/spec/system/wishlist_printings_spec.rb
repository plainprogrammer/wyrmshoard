require "rails_helper"

# Spec 110 AC-2.6 in headless Firefox: "Add to wishlist" from a printings page's menu, on a wide screen and on a phone, where
# a page head's actions are hidden by default (FR-4). Firefox won't open a window narrower than 500px, so 360px is a frame's.
RSpec.describe "Wishlist from a printings page", type: :system do
  let(:user) { create(:user) }
  let(:entry) do
    identity = create(:catalog_identity, name: "Lightning Bolt")
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity:, name: identity.name)).entry
  end

  def path = catalog_identity_path(entry.identity, set: entry.set.code)

  def address = page.evaluate_script("location.pathname + location.search")

  # Whether the open menu's item is drawn inside the page's width, with no sideways scroll.
  def menu_inside?
    page.evaluate_script(<<~JS)
      (() => { const box = document.querySelector(".c-pagehead__actions .c-menu__item").getBoundingClientRect()
        const width = document.documentElement.clientWidth
        return box.width > 0 && box.left >= 0 && box.right <= width && document.documentElement.scrollWidth <= width })()
    JS
  end

  # Opens the menu, adds one of the card and lands back on the printings page.
  def add_from_the_menu
    find("summary[aria-label='More actions']").click
    expect(menu_inside?).to be(true)
    click_link "Add to wishlist"
    expect(page).to have_css("h1", text: "Add Lightning Bolt to your wishlist")
    expect(page).to have_no_css("input[type=radio]")
    click_button "Add to wishlist"
    expect(page).to have_css("#status", text: "Added Lightning Bolt to your wishlist.")
    expect(address).to eq(path)
  end

  before do
    entry
    system_sign_in_as(user)
  end

  it "adds from the menu at 1280px and returns to the same page", :aggregate_failures do
    page.driver.browser.manage.window.resize_to(1280, 900)
    visit path

    add_from_the_menu
    expect(user.account.wishes.map { [ it.identity, it.entry, it.quantity ] }).to eq([ [ entry.identity, nil, 1 ] ])
  end

  it "adds from the menu at 360px and returns to the same page", :aggregate_failures do
    expect(open_in_viewport_frame(path, viewport: 360, ready: ".c-pagehead__title")).to eq(360)

    within_narrow_frame { add_from_the_menu }
    expect(user.account.wishes.map { [ it.identity, it.entry, it.quantity ] }).to eq([ [ entry.identity, nil, 1 ] ])
  end
end
