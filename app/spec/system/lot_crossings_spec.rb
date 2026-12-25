require "rails_helper"

# Spec 139 Story 1: from a card's page to the household collection, on a phone, with the row's menu worked by keyboard.
RSpec.describe "Moving a lot's copies to the household collection", type: :system do
  let!(:member) { system_sign_in_as(household_of_two.last) }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing).entry }

  def line = "Moved 2 × #{entry.name} (#{entry.set.code.upcase} · #{entry.number}) to the household collection, Shelf box, " \
    "and 1 is still in your collection."

  # Opens the lot's actions menu with Enter and walks to the move by Tab, as a keyboard does.
  def follow_the_move_by_keyboard
    find("#copies summary").send_keys(:enter)
    expect(page).to have_css("#copies .c-menu__item", text: "Move to household collection…")
    expect(tab_to_text("Move to household collection…")).to be(true)
    page.driver.browser.action.send_keys(:enter).perform
  end

  it "gives copies to the household from a card's page at 360px", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk from the card page to the household's
    create(:lot, account: member.account, entry:, quantity: 3)
    shelf = create(:location, account: shared, name: "Shelf box")
    visit collection_path

    expect(open_in_narrow_frame(catalog_entry_path(entry), width: 360, ready: "#copies")).to eq([ 360, true ])
    within_narrow_frame do
      follow_the_move_by_keyboard
      expect(page).to have_css("h1", text: "to the household collection")
      expect(page_fits_sideways?).to be(true)

      fill_in "Copies", with: "2"
      select "Shelf box", from: "Place in the household collection"
      click_on "Move to household"
      expect(page).to have_css("#status", text: line)

      click_on "Household collection"
      expect(page).to have_css("#copies h2", text: "Household copies")
      expect(page).to have_css("#copies .c-table__sub", text: "Shelf box")
      expect(page).to have_css("#copies tbody td.is-num", text: "2", exact_text: true)
    end
    expect(member.account.lots.pluck(:quantity)).to eq([ 1 ])
    expect(shared.lots.pluck(:location_id, :quantity)).to eq([ [ shelf.id, 2 ] ])
  end
end
