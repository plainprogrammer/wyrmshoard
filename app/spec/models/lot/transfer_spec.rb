require "rails_helper"

# Spec 173 FR-3, AC-2.14: copies moved as they are, whatever finish or condition they hold.
RSpec.describe Lot::Transfer, type: :model do
  let(:account) { create(:user).account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:box) { create(:location, account:, name: "Box") }
  let(:binder) { create(:location, account:, name: "Binder") }

  def lot_in(location, quantity: 3, **attributes) = create(:lot, account:, entry:, location:, quantity:, **attributes)

  def transfer(lot, to:, count: lot.quantity) = described_class.new(account:, lot:, to:, count:).call!

  def state = Lot.order(:id).map(&:attributes)

  it "moves every copy to a place with no twin, keeping the row, its finish, condition and price", :aggregate_failures do
    lot = lot_in(box, finish: "foil", condition: "damaged", price_paid_cents: 250)

    moved = transfer(lot, to: binder)

    expect(moved.id).to eq(lot.id)
    expect(moved.reload).to have_attributes(location: binder, quantity: 3, finish: "foil", condition: "damaged", price_paid_cents: 250,
      lot_key: Lot.key_for("foil", "damaged", 250, binder.id))
  end

  it "merges into the twin and removes the row", :aggregate_failures do
    lot = lot_in(box, finish: "foil")
    twin = lot_in(binder, quantity: 2, finish: "foil")

    expect(transfer(lot, to: binder)).to eq(twin)
    expect(twin.reload.quantity).to eq(5)
    expect(Lot.where(id: lot.id)).to be_empty
  end

  it "splits some copies off into a new lot, and into the twin when there is one", :aggregate_failures do
    lot = lot_in(box, quantity: 5, finish: "foil", price_paid_cents: 100)

    moved = transfer(lot, to: binder, count: 2)
    again = transfer(lot.reload, to: binder, count: 1)

    expect([ moved.id == lot.id, again ]).to eq([ false, moved ])
    expect([ lot.reload.quantity, moved.reload.quantity ]).to eq([ 2, 3 ])
    expect(moved).to have_attributes(location: binder, finish: "foil", price_paid_cents: 100, entry:, account:)
  end

  it "moves to no location and into a zone of a deck", :aggregate_failures do
    zone = create(:deck, account:).zone("main")
    lot = lot_in(box)

    expect(transfer(lot, to: nil)).to have_attributes(location: nil, lot_key: Lot.key_for(nil, nil, nil))
    expect(transfer(lot.reload, to: zone, count: 1).reload.location).to eq(zone)
    expect(lot.reload.quantity).to eq(2)
  end

  it "moves a lot whose finish is no longer offered, and whose condition is unknown", :aggregate_failures do
    whole = lot_in(box, finish: "foil", condition: "damaged")
    part = lot_in(binder, finish: "foil", condition: "near_mint")
    MTG::Printing.where(catalog_entry_id: entry.id).update_all(finishes: %w[nonfoil])
    Lot.where(id: whole.id).update_all(condition: "shredded", lot_key: Lot.key_for("foil", "shredded", nil, box.id))

    expect(transfer(Lot.find(whole.id), to: nil).reload).to have_attributes(location: nil, finish: "foil", condition: "shredded", quantity: 3)
    expect(transfer(Lot.find(part.id), to: nil, count: 1).reload).to have_attributes(location: nil, finish: "foil", quantity: 1)
    expect(part.reload.quantity).to eq(2)
  end

  it "refuses past 9,999 and changes nothing", :aggregate_failures do
    lot = lot_in(box, quantity: 2)
    lot_in(binder, quantity: 9_998)

    expect { expect { transfer(lot, to: binder) }.to raise_error(Lot::CapExceeded) }.not_to change { state }
    expect { expect { transfer(lot.reload, to: binder, count: 2) }.to raise_error(Lot::CapExceeded) }.not_to change { state }
  end

  it "refuses another account's lot or place, a deck's own row and the lot's own place", :aggregate_failures do
    lot = lot_in(box)
    deck = create(:deck, account:)
    foreign_lot = create(:lot, entry:)

    expect do
      expect { transfer(foreign_lot, to: box) }.to raise_error(ArgumentError)
      expect { transfer(lot, to: create(:location)) }.to raise_error(ArgumentError)
      expect { transfer(lot, to: deck.location) }.to raise_error(ArgumentError)
      expect { transfer(lot, to: box) }.to raise_error(ArgumentError)
    end.not_to change { state }
  end

  it "refuses a count outside 1 to the lot's copies", :aggregate_failures do
    lot = lot_in(box)

    expect { [ 0, 4, -1 ].each { |count| expect { transfer(lot, to: binder, count:) }.to raise_error(ArgumentError) } }.not_to change { state }
  end

  it "never moves a borrowed lot, nor copies into a loan's location", :aggregate_failures do
    owner = create(:user)
    member = join_household(create(:user, name: "Sam"), of: owner)
    household = household_collection_of(member)
    lend_to_zone(member, create(:deck, account: member.account), "main", entry:)
    borrowed = household.lots.borrowed.sole
    owned = create(:lot, account: household, entry:)

    expect do
      expect { described_class.new(account: household, lot: borrowed, to: nil, count: 1).call! }.to raise_error(ArgumentError)
      expect { described_class.new(account: household, lot: owned, to: borrowed.location, count: 1).call! }.to raise_error(ArgumentError)
    end.not_to change { state }
  end
end
