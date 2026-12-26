require "rails_helper"

# Spec 140 Story 6 in a browser: the move from bulk mode with scripting (AC-6.1's scripted half), and the bulk bar and the
# move page at four widths in both collections (AC-6.2). The move without scripting is spec/requests/bulk_crossings_spec.rb's.
RSpec.describe "Moving the selected lots to the other collection, in a browser", type: :system do
  let!(:member) { system_sign_in_as(household_of_two.last) }
  let(:own) { member.account }
  let(:shared) { household_collection_of(member) }

  def tick(name) = find("tbody tr", text: name).find("input[type=checkbox]").click

  it "moves ticked lots to the household collection with scripting", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk from the ticks to the line
    shelf = create(:location, account: shared, name: "Shelf box")
    owned_printing("Card A", account: own, quantity: 2)
    owned_printing("Card B", account: own, quantity: 1)
    owned_printing("Card C", account: own, quantity: 4)
    visit collection_path
    click_on "Edit many"

    tick "Card A"
    tick "Card B"
    expect(page).to have_css(".c-bulkbar__count", exact_text: "3 of 7 selected")
    within(".c-bulkbar__extra") { click_on "Move to household…" }
    expect(page).to have_css("h1", exact_text: "Move 3 items to the household collection")
    select "Shelf box", from: "Place in the household collection"
    click_on "Move to household"

    expect(page).to have_css("#status", text: "Moved 3 items to the household collection, Shelf box.")
    expect(page).to have_css(".c-bulkbar__count", exact_text: "0 of 4 selected")
    expect(shared.lots.where(location: shelf).sum(:quantity)).to eq(3)
    expect(own.lots.sum(:quantity)).to eq(4)
  end

  # Where each width holds the bulk actions. The bar gives way to its menu where the collection itself is narrower than
  # 640px (a container query), which a 640px window is once the page's own padding is taken off.
  def holders
    { 360 => ".c-bulkbar__more", 640 => ".c-bulkbar__more", 800 => ".c-bulkbar__extra", 1280 => ".c-bulkbar__extra" }
  end

  # A lot with all a row can show, in a place and with a price, so that the move page says all of its hints.
  def fill(account)
    owned_printing("Card in the #{account.kind} collection", account:, quantity: 9_999, finish: "foil", condition: "near_mint",
      price_paid_cents: 123_456, location: create(:location, account:, name: "Binder of the #{account.kind} collection"))
  end

  # In the frame +width+ px wide: bulk mode fits, +action+ is where that width holds it, and the move page it opens fits.
  def expect_the_action_to_open_the_move_page(width, action:, destination:)
    holder = holders.fetch(width)
    other = (holders.values.uniq - [ holder ]).sole
    expect(open_in_narrow_frame(collection_path(bulk: 1), width:, ready: ".c-bulkbar")).to eq([ width, true ]), "bulk mode at #{width}px"
    within_narrow_frame do
      expect(page).to have_no_css(other, visible: :visible)
      check "Select all"
      find(".c-bulkbar__more summary").click if holder == ".c-bulkbar__more"
      expect(page_fits_sideways?).to be(true), "the bulk bar at #{width}px"
      within(holder) { click_on action }
      expect(page).to have_css("h1", exact_text: "Move 9,999 items to #{destination}")
      expect(page).to have_text("They leave their places and decks here.").and have_text("Prices paid stay as written")
    end
    expect(narrow_frame_fits?).to be(true), "the move page at #{width}px"
  end

  it "fits bulk mode and the move page at 360, 640, 800 and 1280px in both collections", :aggregate_failures do
    shared.update!(currency: "GBP")
    fill(own)
    fill(shared)
    visit collection_path

    holders.each_key { expect_the_action_to_open_the_move_page(it, action: "Move to household…", destination: "the household collection") }
    use_household_collection(member)
    holders.each_key { expect_the_action_to_open_the_move_page(it, action: "Move to my collection…", destination: "your collection") }
  end
end
