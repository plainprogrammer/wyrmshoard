require "rails_helper"

# Spec 142 AC-5.3, AC-5.4: "Mark returned", the form and the write. It writes the household collection only.
RSpec.describe Lot::Return, type: :model do
  let(:loan) { create(:loan, :unlinked) }
  let(:household) { loan.account }
  let(:entry) { create(:mtg_printing).entry }
  let(:borrowed) { create(:lot, account: household, entry:, location: loan.location, quantity: 3, finish: "nonfoil") }

  def held = household.lots.order(:id).map { [ it.location_id, it.quantity ] }

  def refusal(copies)
    form = described_class.new(account: household, lot_id: borrowed.id, copies:)
    expect { form.call! }.to raise_error(ActiveRecord::RecordInvalid)
    form.errors[:copies]
  end

  it "returns the copies and says how many", :aggregate_failures do
    form = described_class.new(account: household, lot_id: borrowed.id, copies: " 2 ")

    expect(form.call!).to eq(form)
    expect(form.count).to eq(2)
    expect(form.lot.entry).to eq(entry)
    expect(held).to contain_exactly([ loan.location_id, 1 ], [ nil, 2 ])
  end

  it "refuses a count out of range and changes nothing", :aggregate_failures do
    borrowed

    [ "0", "4", "x", "", "1.5", nil ].each do |copies|
      expect(refusal(copies)).to eq([ "Choose from 1 to 3 copies." ]), copies.inspect
    end
    expect(held).to eq([ [ loan.location_id, 3 ] ])
  end

  it "refuses a return that would pass 9,999 at the source and changes nothing", :aggregate_failures do
    borrowed
    create(:lot, account: household, entry:, quantity: Lot::MAX_QUANTITY, finish: "nonfoil")

    expect(refusal("1")).to eq([ Lot::FULL_MESSAGE ])
    expect(held).to contain_exactly([ loan.location_id, 3 ], [ nil, Lot::MAX_QUANTITY ])
  end

  it "finds no lot that isn't borrowed by this account", :aggregate_failures do
    free = create(:lot, account: household, entry:)
    elsewhere = create(:loan, :unlinked)
    theirs = create(:lot, account: elsewhere.account, entry:, location: elsewhere.location)

    [ free, theirs ].each do |lot|
      form = described_class.new(account: household, lot_id: lot.id, copies: "1")
      expect { form.call! }.to raise_error(ActiveRecord::RecordNotFound)
    end
    expect([ free.reload.quantity, theirs.reload.quantity ]).to eq([ 1, 1 ])
  end
end
