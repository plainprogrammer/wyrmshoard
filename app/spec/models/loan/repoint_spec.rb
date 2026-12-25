require "rails_helper"

# Spec 142 decision 12, AC-5.6: a zone's loans take another zone, joining a loan of the same borrower and source there.
RSpec.describe Loan::Repoint, type: :model do
  let(:member) { household_of_two.last }
  let(:household) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account) }
  let(:binder) { create(:location, account: household, name: "Binder") }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def considering = deck.zone("considering")

  def loan_in(key, from: binder, by: member) = create(:loan, member: by, zone: deck.zone(key), from_location: from)

  def lend(loan, quantity, **attrs) = create(:lot, account: household, entry:, location: loan.location, quantity:, **attrs)

  def repoint(*loans, to: considering) = described_class.new(household:, loans:, to_zone: to).call!

  def lots_of(loan) = household.lots.where(location_id: loan.location_id).order(:id).pluck(:finish, :quantity)

  it "moves a loan's zone and answers its copies", :aggregate_failures do
    loan = loan_in("sideboard")
    lot = lend(loan, 2)

    expect(repoint(loan)).to eq(2)
    expect(loan.reload.zone).to eq(considering)
    expect(lot.reload.location_id).to eq(loan.location_id)
  end

  it "joins the lot of a loan already there and removes the emptied one (AC-5.6)", :aggregate_failures do
    there = loan_in("considering")
    lend(there, 1)
    loan = loan_in("sideboard")
    lend(loan, 2)
    lend(loan, 1, finish: "foil")

    expect(repoint(loan)).to eq(3)
    expect(lots_of(there)).to eq([ [ nil, 3 ], [ "foil", 1 ] ])
    expect(Loan.where(id: loan.id)).to be_empty
    expect(Location.where(id: loan.location_id)).to be_empty
  end

  it "joins two loans re-pointed together when they share a borrower and source", :aggregate_failures do
    one = loan_in("main")
    two = loan_in("sideboard")
    lend(one, 1)
    lend(two, 2)

    expect(repoint(one, two)).to eq(3)
    expect(household.loans.sole).to have_attributes(id: one.id, zone_id: considering.id)
    expect(lots_of(one)).to eq([ [ nil, 3 ] ])
  end

  it "joins a finish the catalog no longer offers without judging it", :aggregate_failures do
    there = loan_in("considering")
    loan = loan_in("sideboard")
    lot = lend(loan, 2)
    lot.update_columns(finish: "etched", lot_key: Lot.key_for("etched", nil, nil, loan.location_id))

    expect(repoint(loan)).to eq(2)
    expect(lots_of(there)).to eq([ [ "etched", 2 ] ])
  end

  it "keeps a loan of another source apart", :aggregate_failures do
    there = loan_in("considering", from: nil)
    loan = loan_in("sideboard")
    lend(there, 1)
    lend(loan, 2)

    repoint(loan)

    expect(household.loans.where(zone: considering)).to contain_exactly(there, loan)
    expect([ lots_of(there), lots_of(loan) ]).to eq([ [ [ nil, 1 ] ], [ [ nil, 2 ] ] ])
  end

  it "is raised for a place, another account's zone and an unlinked loan", :aggregate_failures do
    loan = loan_in("sideboard")
    others = create(:deck, account: create(:user).account).zone("considering")

    expect { repoint(loan, to: binder) }.to raise_error(ArgumentError, /not a zone/)
    expect { repoint(loan, to: others) }.to raise_error(ArgumentError, /borrower/)
    expect { repoint(create(:loan, :unlinked, member:)) }.to raise_error(ArgumentError, /borrower/)
    expect(repoint).to eq(0)
  end
end
