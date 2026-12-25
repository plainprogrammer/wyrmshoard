require "rails_helper"

RSpec.describe "The loan contract", type: :model do
  it "leaves the household as it was after a borrow and a return", :aggregate_failures do
    pending "built by plan task T2"
    member = household_of_two.last
    household = household_collection_of(member)
    deck = create(:deck, account: member.account)
    place = create(:location, account: household, name: "Binder")
    lot = create(:lot, account: household, location: place, quantity: 3)

    moved = Loan::Borrowing.new(household:, borrower: member, zone: deck.zone("main"), picks: [ [ lot, 2 ] ]).call!
    borrowed = household.lots.borrowed.sole
    returned = Loan::Returning.new(household:, picks: [ [ borrowed, 2 ] ]).call!

    expect([ moved, returned ]).to eq([ 2, 2 ])
    expect(household.lots.reload.pluck(:location_id, :quantity)).to eq([ [ place.id, 3 ] ])
    expect(household.locations.loans).to be_empty
    expect(Loan.count).to eq(0)
  end
end
