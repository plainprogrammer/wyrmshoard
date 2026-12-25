require "rails_helper"

# Spec 142 decisions 3 to 5: borrowed copies go back to where each loan took them from.
RSpec.describe Loan::Returning, type: :model do
  let(:member) { household_of_two.last }
  let(:household) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account) }
  let(:binder) { create(:location, account: household, name: "Binder") }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def zone = deck.zone("main") # a method, not a `let`: the group is at RSpec/MultipleMemoizedHelpers' limit of five

  def lot_in(location, quantity, **attrs) = create(:lot, account: household, entry:, location:, quantity:, **attrs)

  # Borrows +quantity+ copies of a new lot in +place+ and answers the borrowed lot.
  def borrowed(quantity, from: binder, **attrs)
    source = lot_in(from, quantity, **attrs)
    Loan::Borrowing.new(household:, borrower: member, zone:, picks: [ [ source, quantity ] ]).call!
    household.lots.borrowed.order(:id).last
  end

  def give_back(picks) = described_class.new(household:, picks:).call!

  def reasons_of(picks)
    give_back(picks)
    nil
  rescue Lot::MoveIntoZone::Refused => refused
    refused.reasons
  end

  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id), Location.loans.order(:id).pluck(:id) ]

  def free_copies = household.lots.not_borrowed.order(:id).pluck(:location_id, :quantity)

  it "returns to its source, merging with the lot of that identity there (AC-5.2)", :aggregate_failures do
    lot = borrowed(2)
    there = lot_in(binder, 1)

    expect(give_back([ [ lot, 1 ] ])).to eq(1)
    expect(free_copies).to eq([ [ binder.id, 2 ] ])
    expect(there.reload.quantity).to eq(2)
    expect(lot.reload.quantity).to eq(1)
    expect(household.loans.count).to eq(1)
  end

  it "returns to no location when the source was removed, or there was none (AC-5.2)", :aggregate_failures do
    from_binder = borrowed(2)
    from_nowhere = borrowed(1, from: nil)
    binder.destroy!

    expect(give_back([ [ from_binder, 2 ], [ from_nowhere, 1 ] ])).to eq(3)
    expect(free_copies).to eq([ [ nil, 3 ] ])
  end

  it "keeps the loan while its location holds another lot, and removes both with the last copy (AC-5.7)", :aggregate_failures do
    one = borrowed(1)
    other = borrowed(1, condition: "damaged")
    expect(household.loans.count).to eq(1)

    give_back([ [ one, 1 ] ])

    expect([ household.loans.count, household.locations.loans.count ]).to eq([ 1, 1 ])

    give_back([ [ other, 1 ] ])

    expect([ household.loans.count, household.locations.loans.count ]).to eq([ 0, 0 ])
  end

  it "refuses a source lot past 9,999 and writes nothing (AC-5.4)", :aggregate_failures do
    first = borrowed(1, from: nil)
    second = borrowed(2)
    lot_in(binder, 9_998)
    before = held

    expect(reasons_of([ [ first, 1 ], [ second, 2 ] ])).to eq({ second.id => :cap })
    expect(held).to eq(before)
    expect(give_back([ [ second, 1 ] ])).to eq(1)
    expect(household.lots.not_borrowed.where(location_id: binder.id).sum(:quantity)).to eq(9_999)
  end

  it "returns a finish and condition the catalog no longer offers (AC-5.8)", :aggregate_failures do
    lot = borrowed(2)
    lot.update_columns(finish: "etched", condition: "gone", lot_key: Lot.key_for("etched", "gone", nil, lot.location_id))

    expect(give_back([ [ lot, 1 ] ])).to eq(1)
    expect(give_back([ [ lot, 1 ] ])).to eq(1)
    expect(household.lots.sole).to have_attributes(finish: "etched", condition: "gone", quantity: 2, location_id: binder.id,
      lot_key: Lot.key_for("etched", "gone", nil, binder.id))
    expect(household.loans.count).to eq(0)
  end

  it "refuses a lot that isn't borrowed, is gone or is another household's, and a count out of range", :aggregate_failures do
    lot = borrowed(2)
    free = lot_in(binder, 1, condition: "damaged")
    elsewhere = create(:lot, account: create(:loan).account, entry:)
    elsewhere.update!(location: elsewhere.account.loans.sole.location)
    gone = borrowed(1, from: nil, finish: "foil").tap(&:destroy!)
    before = held

    expect(reasons_of([ [ lot, 1 ], [ free, 1 ], [ elsewhere, 1 ], [ gone, 1 ] ]))
      .to eq([ free, elsewhere, gone ].to_h { [ it.id, :not_free ] })
    expect(reasons_of([ [ lot, 3 ] ])).to eq({ lot.id => :count })
    expect(reasons_of([ [ lot, 0 ] ])).to eq({ lot.id => :count })
    expect(held).to eq(before)
  end

  it "is raised for a lot named twice" do
    lot = borrowed(2)

    expect { give_back([ [ lot, 1 ], [ lot, 1 ] ]) }.to raise_error(ArgumentError, /twice/)
  end

  describe ".all!" do
    it "returns every copy in those loans and leaves the others", :aggregate_failures do
      borrowed(2)
      borrowed(1, condition: "damaged")
      kept = create(:loan, :unlinked, member:)
      lot_in(kept.location, 4)

      expect(described_class.all!(household:, loans: household.loans.where.not(id: kept.id))).to eq(3)
      expect(household.loans).to contain_exactly(kept)
      expect(household.lots.not_borrowed.sum(:quantity)).to eq(3)
      expect(described_class.all!(household:, loans: Loan.none)).to eq(0)
    end
  end
end
