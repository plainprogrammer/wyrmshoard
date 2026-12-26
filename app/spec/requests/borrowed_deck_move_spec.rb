require "rails_helper"

# Spec 142 and spec 141's request to it: a deck that holds borrowed copies doesn't move. A move deletes the deck's zones and
# makes new ones in the other collection, which would cut the loans from them.
RSpec.describe "Moving a deck that holds borrowed copies", type: :request do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Goblins") }

  before { sign_in_as(member) }

  def borrow(copies)
    loan = create(:loan, member:, zone: deck.zone("main"))
    create(:lot, account: loan.account, location: loan.location, quantity: copies)
    loan
  end

  def move = post(deck_crossing_path(deck), params: { kind: "personal", direction: "shared", household_stamp: Household::Crossing.stamp(shared) })

  def state = [ Location, Deck, Lot, Loan ].map { it.order(:id).map(&:attributes) }

  def page_text = Nokogiri::HTML5(response.body).at_css("main").text.squish

  it "is refused with a sentence, and nothing changes", :aggregate_failures do
    borrow(2)
    before = state

    move

    expect(response).to have_http_status(:conflict)
    expect(page_text).to include("Goblins can't move yet", "Return the borrowed copies first.")
    expect(state).to eq(before)
  end

  it "moves once the copies are returned" do
    loan = borrow(1)
    Loan::Returning.all!(household: shared, loans: [ loan ])

    move

    expect(response).to redirect_to(decks_path)
  end

  it "moves a deck that borrows nothing while another deck borrows" do
    borrow(1)
    other = create(:deck, account: member.account, name: "Elves")

    post deck_crossing_path(other), params: { kind: "personal", direction: "shared", household_stamp: Household::Crossing.stamp(shared) }

    expect(response).to redirect_to(decks_path)
  end
end
