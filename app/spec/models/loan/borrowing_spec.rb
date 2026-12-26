require "rails_helper"

# Spec 142 FR-1, decisions 2, 4 and 16: copies of a household's free lots lent into a loan for a zone of the borrower's deck.
RSpec.describe Loan::Borrowing, type: :model do
  let(:member) { household_of_two.last }
  let(:household) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account) }
  let(:binder) { create(:location, account: household, name: "Binder") }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def zone = deck.zone("main") # a method, not a `let`: the group is at RSpec/MultipleMemoizedHelpers' limit of five

  def lot_in(location, quantity, account: household, **attrs) = create(:lot, account:, entry:, location:, quantity:, **attrs)

  def borrow(picks, into: zone, by: member) = described_class.new(household:, borrower: by, zone: into, picks:).call!

  def reasons_of(picks)
    borrow(picks)
    nil
  rescue Lot::MoveIntoZone::Refused => refused
    refused.reasons
  end

  def loan_from(place, **attrs) = create(:loan, member:, zone:, from_location: place, **attrs)

  # Everything a borrow may write, to prove a refusal wrote nothing.
  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id), Location.loans.order(:id).pluck(:id) ]

  it "takes into a loan from a place and from no place", :aggregate_failures do
    placed = lot_in(binder, 3, finish: "foil", condition: "near_mint", price_paid_cents: 150)
    unplaced = lot_in(nil, 2)

    expect(borrow([ [ placed, 2 ], [ unplaced, 2 ] ])).to eq(4)
    expect(household.loans.order(:id).map { [ it.from_location, it.borrower, it.zone ] })
      .to eq([ [ binder, member, zone ], [ nil, member, zone ] ])
    expect(household.locations.loans.pluck(:name)).to eq([ member.name, member.name ])
    expect(household.lots.borrowed.order(:id).pluck(:finish, :condition, :price_paid_cents, :quantity))
      .to eq([ [ "foil", "near_mint", 150, 2 ], [ nil, nil, nil, 2 ] ])
    expect(household.lots.not_borrowed.pluck(:id, :location_id, :quantity)).to eq([ [ placed.id, binder.id, 1 ] ])
    expect(member.account.lots).to be_empty
  end

  it "gains in a lot of its own, never moving the source's row (decision 4)", :aggregate_failures do
    source = lot_in(binder, 1)

    borrow([ [ source, 1 ] ])

    expect(Lot.exists?(source.id)).to be(false)
    expect(household.lots.borrowed.sole.id).not_to eq(source.id)
  end

  it "adds to the matching loan, one borrowed lot holding the sum (AC-1.5)", :aggregate_failures do
    lot = lot_in(binder, 4)
    worn = lot_in(binder, 1, condition: "damaged")

    borrow([ [ lot, 1 ] ])
    borrow([ [ lot, 2 ], [ worn, 1 ] ])

    expect(household.loans.count).to eq(1)
    expect(household.lots.borrowed.order(:id).pluck(:condition, :quantity)).to eq([ [ nil, 3 ], [ "damaged", 1 ] ])
  end

  it "opens a new loan for another zone or another borrower", :aggregate_failures do
    lot = lot_in(binder, 3)
    owner = household.household.users.where.not(id: member.id).sole

    borrow([ [ lot, 1 ] ])
    borrow([ [ lot, 1 ] ], into: deck.zone("sideboard"))
    borrow([ [ lot, 1 ] ], into: create(:deck, account: owner.account).zone("main"), by: owner)

    expect(household.loans.count).to eq(3)
    expect(household.lots.borrowed.pluck(:quantity)).to eq([ 1, 1, 1 ])
  end

  it "matches no unlinked loan, and takes the oldest of two that match", :aggregate_failures do
    unlinked = create(:loan, :unlinked, member:)
    oldest, newer = 2.times.map { loan_from(nil) }

    borrow([ [ lot_in(nil, 2), 2 ] ])

    expect(Lot.where(location_id: oldest.location_id).sum(:quantity)).to eq(2)
    expect(Lot.where(location_id: [ unlinked.location_id, newer.location_id ])).to be_empty
    expect(household.loans.count).to eq(3)
  end

  it "names the loan location as the borrower is named inside the write (decision 10)" do
    lot = lot_in(binder, 1)
    User.where(id: member.id).update_all(name: "Samantha")

    borrow([ [ lot, 1 ] ])

    expect(household.locations.loans.sole.name).to eq("Samantha")
  end

  describe "the cap, over every borrower and source (decision 16, AC-1.6)" do
    def lent(loan, quantity, **attrs) = lot_in(loan.location, quantity, **attrs)

    before do
      owner = household.household.users.where.not(id: member.id).sole
      lent(create(:loan, member: owner), 5_000)
      lent(loan_from(create(:location, account: household)), 4_998)
    end

    it "refuses past 9,999 borrowed of one identity and writes nothing", :aggregate_failures do
      first = lot_in(binder, 1)
      second = lot_in(nil, 1)
      before = held

      expect(reasons_of([ [ first, 1 ], [ second, 1 ] ])).to eq({ second.id => :cap })
      expect(held).to eq(before)
    end

    it "lends the 9,999th copy, and another identity's copies freely", :aggregate_failures do
      same = lot_in(binder, 1)
      dearer = lot_in(binder, 3, price_paid_cents: 100)

      expect(borrow([ [ same, 1 ], [ dearer, 3 ] ])).to eq(4)
      expect(household.lots.borrowed.where(price_paid_cents: nil).sum(:quantity)).to eq(9_999)
    end
  end

  describe "a refusal" do
    it "names a lot that is no longer free, one of another account and one that is gone, writing nothing", :aggregate_failures do
      zoned = lot_in(create(:deck, account: household).zone("main"), 1)
      borrowed = lot_in(create(:loan, member:).location, 1)
      theirs = lot_in(nil, 1, account: member.account)
      gone = lot_in(binder, 1).tap(&:destroy!)
      before = held

      expect(reasons_of([ zoned, borrowed, theirs, gone ].map { [ it, 1 ] }))
        .to eq([ zoned, borrowed, theirs, gone ].to_h { [ it.id, :not_free ] })
      expect(held).to eq(before)
    end

    it "names a count over the lot and a lot the vocabulary no longer saves, and lends none of the others", :aggregate_failures do
      good = lot_in(binder, 2)
      short = lot_in(nil, 1)
      stale = lot_in(binder, 1, condition: "damaged")
      stale.update_columns(finish: "etched")
      before = held

      expect(reasons_of([ [ good, 2 ], [ short, 2 ], [ stale, 1 ] ])).to eq({ short.id => :count, stale.id => :not_saveable })
      expect(reasons_of([ [ good, 0 ] ])).to eq({ good.id => :count })
      expect(held).to eq(before)
    end

    it "is raised for programming errors: not a zone, a zone not the borrower's, not a household collection, a lot twice", :aggregate_failures do
      lot = lot_in(binder, 2)
      others = create(:deck, account: create(:user).account).zone("main")

      expect { borrow([ [ lot, 1 ] ], into: binder) }.to raise_error(ArgumentError, /not a zone/)
      expect { borrow([ [ lot, 1 ] ], into: others) }.to raise_error(ArgumentError, /borrower/)
      expect { described_class.new(household: member.account, borrower: member, zone:, picks: []) }
        .to raise_error(ArgumentError, /household collection/)
      expect { borrow([ [ lot, 1 ], [ lot, 1 ] ]) }.to raise_error(ArgumentError, /twice/)
    end
  end
end
