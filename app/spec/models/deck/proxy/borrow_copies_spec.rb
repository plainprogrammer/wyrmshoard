require "rails_helper"

# Spec 142 Story 2 at the model: a proxy of the member's own deck replaced by household copies, borrowed inside the crossing.
RSpec.describe Deck::Proxy::BorrowCopies, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let!(:proxy) { create(:deck_proxy, account: member.account, zone: deck.zone("main"), entry:, finish: "foil", quantity: 2) }

  def household_lot(quantity = 3, account: shared, **attributes) = create(:lot, account:, entry:, quantity:, finish: "foil", **attributes)

  def borrowing(typed = {}, shown = nil, stamp: Household::Crossing.stamp(shared), by: proxy)
    shown ||= typed.to_h { |id, _| [ id, Lot.find(id).quantity.to_s ] }
    described_class.new(proxy: by, user: member, stamp:, typed:, shown:)
  end

  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id), Deck::Proxy.order(:id).pluck(:id, :quantity) ]

  it "lists the household's free lots of the card, none of the member's own", :aggregate_failures do
    create(:lot, account: member.account, entry:, finish: "foil")
    mine = household_lot
    household_lot(1, location: create(:deck, account: shared).zone("main"))

    expect(borrowing.groups.map { |name, rows| [ name, rows.map(&:lot) ] }).to eq([ [ "This printing", [ mine ] ] ])
  end

  it "borrows into the proxy's zone and lowers the proxy (AC-2.3)", :aggregate_failures do
    lot = household_lot
    form = borrowing({ lot.id.to_s => "1" })

    expect(form.save).to be(true)
    expect(form.used).to eq(1)
    expect(proxy.reload.quantity).to eq(1)
    expect(lot.reload.quantity).to eq(2)
    expect(shared.loans.sole).to have_attributes(borrower: member, zone: deck.zone("main"))
    expect(shared.lots.borrowed.sum(:quantity)).to eq(1)
    expect(member.account.lots).to be_empty
  end

  it "removes the proxy when every proxy is replaced" do
    lot = household_lot

    borrowing({ lot.id.to_s => "2" }).save

    expect(Deck::Proxy.exists?(proxy.id)).to be(false)
  end

  it "does neither when a pick is refused (AC-2.4)", :aggregate_failures do
    lot = household_lot
    loaned = create(:loan, member:)
    household_lot(Lot::MAX_QUANTITY, location: loaned.location)
    before = held
    form = borrowing({ lot.id.to_s => "1" })

    expect(form.save).to be(false)
    expect(form.rows.sole.errors).to eq([ Lot::FULL_MESSAGE ])
    expect(held).to eq(before)
  end

  it "takes no lot of another household, whatever the form names", :aggregate_failures do
    theirs = create(:loan, :unlinked).account
    lot = household_lot(account: theirs)
    before = held

    form = borrowing({ lot.id.to_s => "1" })

    expect(form.save).to be(false)
    expect(form.fieldset_errors).to eq([ Deck::Proxy::UseCopies::CHANGED ])
    expect(held).to eq(before)
  end

  it "lets a refused crossing out with nothing written (AC-8.6)", :aggregate_failures do
    lot = household_lot
    before = held

    expect { borrowing({ lot.id.to_s => "1" }, stamp: "stale").save }.to raise_error(Household::Crossing::Refused)
    expect(held).to eq(before)
  end

  it "raises RecordNotFound for a proxy removed since it was found" do
    lot = household_lot
    form = borrowing({ lot.id.to_s => "1" })
    proxy.destroy!

    expect { form.save }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
