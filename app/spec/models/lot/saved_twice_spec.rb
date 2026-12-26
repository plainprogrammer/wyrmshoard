require "rails_helper"

# Issue #548: two saves of one edit. Each example reads the lot for both saves before either writes, so one save runs
# between the other's read and its write. What they pin is the read inside the write (spec 139 decision 10).
RSpec.describe "Saving one lot's edit twice", type: :model do
  let(:account) { create(:user).account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:box) { create(:location, account:) }
  let(:lot) { held(quantity: 3) }

  def held(**attributes) = create(:lot, account:, entry:, finish: "nonfoil", condition: "near_mint", **attributes)

  # The lot as a request reads it before its write.
  def read = account.lots.find(lot.id)

  def copies = account.lots.order(:id).pluck(:id, :quantity)

  # What the other lot of the printing and finish differs in, and so what the edit changes to reach it.
  { "condition" => -> { { condition: "lightly_played" } },
    "place" => -> { { location: box } },
    "price paid" => -> { { price_paid_cents: 250 } } }.each do |difference, change|
    it "merges once when the edit reaches a lot that differs in #{difference}", :aggregate_failures do
      differs = instance_exec(&change)
      twin = held(quantity: 1, **differs)
      first, second = read, read
      edit = { quantity: 3, finish: "nonfoil", condition: "near_mint", price_paid_cents: nil, location: nil }.merge(differs)

      first.revise!(edit, shown_quantity: "3", shown_location: "")

      expect { second.revise!(edit, shown_quantity: "3", shown_location: "") }.to raise_error(ActiveRecord::RecordNotFound)
      expect(copies).to eq([ [ twin.id, 4 ] ])
    end
  end

  it "merges once when neither save shows a quantity or a place", :aggregate_failures do
    twin = held(quantity: 1, condition: "lightly_played")
    first, second = read, read

    first.revise!(condition: "lightly_played")

    expect { second.revise!(condition: "lightly_played") }.to raise_error(ActiveRecord::RecordNotFound)
    expect(copies).to eq([ [ twin.id, 4 ] ])
  end

  it "finds no lot to save once another request removed it", :aggregate_failures do
    stale = read
    read.remove!

    expect { stale.revise!({ quantity: 5 }, shown_quantity: "3") }.to raise_error(ActiveRecord::RecordNotFound)
    expect(account.lots).to be_empty
  end

  it "refuses the second save of a new quantity and keeps the first one's", :aggregate_failures do
    first, second = read, read

    first.revise!({ quantity: 5 }, shown_quantity: "3")

    expect { second.revise!({ quantity: 5 }, shown_quantity: "3") }.to raise_error(ActiveRecord::RecordInvalid)
    expect(second.errors[:quantity]).to eq([ Lot::CHANGED ])
    expect(copies).to eq([ [ lot.id, 5 ] ])
  end

  # A value equal to the one first read would not be written without the read inside the write.
  it "writes every given value over a change made after the lot was read" do
    stale = read
    read.revise!(price_paid_cents: 250)

    stale.revise!({ condition: "near_mint", price_paid_cents: nil }, shown_quantity: "3")

    expect(lot.reload).to have_attributes(price_paid_cents: nil, lot_key: Lot.key_for("nonfoil", "near_mint", nil))
  end
end
