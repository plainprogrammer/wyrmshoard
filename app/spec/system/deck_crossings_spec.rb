require "rails_helper"

# Spec 141 Story 1: from a deck's page to the household collection, on a phone, with the deck's menu worked by keyboard.
RSpec.describe "Moving a deck to the household collection", type: :system do
  let!(:member) { system_sign_in_as(household_of_two.last) }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing).entry }

  # Opens the deck's "…" menu with Enter and walks to the move by Tab, as a keyboard does.
  def follow_the_move_by_keyboard
    find(".c-item__actions summary").send_keys(:enter)
    expect(page).to have_css(".c-item__actions .c-menu__item", text: "Move to household collection…")
    expect(tab_to_text("Move to household collection…")).to be(true)
    page.driver.browser.action.send_keys(:enter).perform
  end

  it "moves a deck to the household collection from its page at 360px", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk from the deck page to the household's Decks
    deck = create(:deck, account: member.account, name: "Goblins")
    create(:lot, account: member.account, entry:, quantity: 3, location: deck.zone("main"))
    create(:deck_proxy, account: member.account, zone: deck.zone("main"), entry:, quantity: 2)
    visit collection_path

    expect(open_in_narrow_frame(deck_path(deck), width: 360, ready: ".c-item__actions")).to eq([ 360, true ])
    within_narrow_frame do
      follow_the_move_by_keyboard
      expect(page).to have_css("h1", text: "Move Goblins to the household collection?")
      expect(page_fits_sideways?).to be(true)

      click_on "Move deck"
      expect(page).to have_css("#status", text: "Moved Goblins to the household collection.")
      expect(page_fits_sideways?).to be(true)

      click_on "Household collection"
      expect(page).to have_css(".c-table tbody a", text: "Goblins")
      expect(page).to have_css(".c-table tbody td.is-num", text: "5", exact_text: true)
      expect(page_fits_sideways?).to be(true)
    end
    expect(shared.decks.map(&:name)).to eq([ "Goblins" ])
    expect(shared.lots.pluck(:quantity)).to eq([ 3 ])
    expect(member.account.decks).to be_empty
  end
end
