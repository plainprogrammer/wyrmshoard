require "rails_helper"

# Spec 117 in headless Firefox: Got it from a wish's row and back again (Stories 1 to 3), and what a phone shows of its
# pages and message (AC-5.1). Firefox won't open a window narrower than 500px, so the width is a frame's; it has a fine
# pointer too, so the touch floor is measured with the stylesheets' coarse rules applied (`CoarsePointer`). The request
# specs hold the refusals.
RSpec.describe "Got it", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }
  let(:account) { user.account }

  def card(name = "Sol Ring") = create(:catalog_identity, name:)

  def printing(identity, set: create(:catalog_set, code: "c21"), number: "263", **attributes)
    entry = create(:catalog_entry, identity:, name: identity.name, set:, number:, **attributes)
    create(:mtg_printing, finishes: %w[nonfoil foil], entry:).entry
  end

  # Every button, field and select of the page's `main`, the back arrow and the status line's button, as drawn: its name
  # and height.
  def controls
    page.evaluate_script(<<~JS)
      [ ...document.querySelectorAll(".c-appbar__back, main :is(.c-btn, .c-input, select), #status .c-btn") ]
        .map((el) => ({ name: (el.getAttribute("aria-label") || el.textContent.trim() || el.value || el.className).slice(0, 30),
                        height: el.getBoundingClientRect().height }))
        .filter((control) => control.height > 0)
    JS
  end

  # The page as a touch screen draws it: nothing scrolls sideways and no control is under 44px.
  def expect_fit_for_touch(name)
    inject_coarse(needs: [ ".c-btn, .c-input", ".c-field select, .c-select select" ])
    expect(page_fits_sideways?).to be(true), "#{name}: scrolls sideways"
    expect(controls).not_to be_empty, "#{name}: no control is drawn"
    expect(controls.select { it["height"] < 44 }).to be_empty, "#{name}: controls under 44px high"
  end

  # The row's menu, the chooser and the form, for two of the three wanted.
  def get_two_from_the_row_menu
    find("summary[aria-label='Actions for Sol Ring, any printing, Foil']").click
    click_link "Got it"
    expect(page).to have_css("h1", text: "Which printing did you get?")
    click_link "Choose Sol Ring C21 · 263"
    expect(page).to have_css("h1", text: "Got it: Sol Ring")
    fill_in "Quantity", with: "2"
    select "Near mint (NM)", from: "Condition"
    select "Blue binder", from: "Location"
    click_button "Got it"
  end

  it "gets a card from the row menu and undoes it", :aggregate_failures do
    create(:location, account:, name: "Blue binder")
    create(:wish, account:, identity: printing(card).identity, finish: "foil", quantity: 3)
    system_sign_in_as(user)
    visit wishes_path

    get_two_from_the_row_menu
    expect(page).to have_css("#status", text: "Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1.")
    expect(page).to have_css("li.c-wish", text: "Want 1")
    within("#status") { click_button "Undo" }

    expect(page).to have_css("#status", text: "Undid 2 × Sol Ring (C21 · 263), and you now want 3.")
    expect(page).to have_css("li.c-wish", text: "Want 3")
    expect(account.lots).to be_empty
  end

  it "writes the form's read-only Printing in the mono face", :aggregate_failures do
    wish = create(:wish, account:, entry: printing(card), finish: "foil")
    system_sign_in_as(user)
    visit new_wish_acquisition_path(wish)

    expect(page).to have_css(".c-field__value .is-data", text: "C21 · 263")
    expect(computed(".c-field__value .is-data", "font-family").first).to include(mono_family)
  end

  # The longest name a card has (141 characters) and a location of 60, neither with a space to break at, a long set name in
  # the Set select, a second page of printings in another language and the most copies.
  def a_wish_that_strains_a_phone
    identity = card("W" * 141)
    create(:location, account:, name: "B" * Location::Name::MAX_LENGTH)
    set = create(:catalog_set, code: "clb", name: "Commander Legends: Battle for Baldur's Gate Promos and Extras")
    13.times { |i| printing(identity, set:, number: (i + 100).to_s, language: "ja") }
    create(:wish, account:, identity:, finish: "foil", quantity: 9_999)
  end

  # A field or button brought up clear of the fixed tab bar, which lies over the foot of the window, as a thumb scrolls it.
  def brought_up(element)
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", element)
    element
  end

  # One copy from the form on the page into the long location, then the message.
  def get_one_into_the_long_location
    place = "B" * Location::Name::MAX_LENGTH
    fill_in "Quantity", with: "1"
    brought_up(find_field("Location")).select(place)
    brought_up(find_button("Got it")).click
    expect(page).to have_css("#status .c-btn", text: "Undo")
    expect(page).to have_css("#status", text: "to #{place}, and you still want 9,998.")
  end

  it "fits 360px", :aggregate_failures do # AC-5.1
    wish = a_wish_that_strains_a_phone
    system_sign_in_as(user)

    expect(open_in_viewport_frame(new_wish_acquisition_path(wish), viewport: 360, ready: ".c-pager")).to eq(360)
    within_narrow_frame do
      expect_fit_for_touch("the chooser")
      first(:link, "Choose").click
      expect(page).to have_css("form.c-form")
      expect_fit_for_touch("the form")
      get_one_into_the_long_location
      expect_fit_for_touch("the message")
    end
  end
end
