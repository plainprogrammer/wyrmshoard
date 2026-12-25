require "rails_helper"

# Spec 139 decision 10, AC-6.1 to 6.4: a write of a lot read before its copies moved away puts none of them back.
RSpec.describe "A write of a lot that copies have moved from", type: :model do
  let(:member) { household_of_two.last }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:box) { create(:location, account:) }
  let(:lot) { own_lot("near_mint", quantity: 3) }

  def account = member.account

  def shared = household_collection_of(member)

  def own_lot(condition, **attributes) = create(:lot, account:, entry:, finish: "nonfoil", condition:, **attributes)

  # The lot as a request reads it before its write.
  def read = account.lots.find(lot.id)

  def state = Lot.order(:id).map(&:attributes)

  def move_with_move_copies(copies) = Lot::Move.new(lot: read, to: box, copies:).call!

  def move_with_a_crossing(copies)
    Lot::Crossing.new(user: member, to: "shared", stamp: Household::Crossing.stamp(shared), lot_id: lot.id.to_s, copies:).call!
  end

  [ [ "Move copies", :move_with_move_copies ], [ "a crossing", :move_with_a_crossing ] ].each do |way, mover|
    context "when the copies moved with #{way}" do
      it "refuses an edit drawn before the copies moved, and merges nothing", :aggregate_failures do
        twin = own_lot("lightly_played", quantity: 1)
        stale = read
        send(mover, "2")
        before = state

        expect { stale.revise!({ quantity: 3, finish: "nonfoil", condition: twin.condition, price_paid_cents: nil }, shown_quantity: "3") }
          .to raise_error(ActiveRecord::RecordInvalid) { |error| expect(error.record).to equal(stale) }
        expect(stale.errors[:quantity]).to eq([ Lot::CHANGED ])
        expect(stale.quantity).to eq(1)
        expect(state).to eq(before)
      end

      it "merges only what is left when no quantity is shown", :aggregate_failures do
        twin = own_lot("lightly_played", quantity: 1)
        stale = read
        send(mover, "2")

        expect(stale.revise!(condition: "lightly_played")).to eq(twin)
        expect(twin.reload.quantity).to eq(2)
        expect(Lot.exists?(lot.id)).to be(false)
      end

      it "removes what is left", :aggregate_failures do
        stale = read
        send(mover, "2")

        expect(stale.remove!).to eq(1)
        expect(Lot.exists?(lot.id)).to be(false)
        expect(Lot.sum(:quantity)).to eq(2)
      end

      it "finds no lot to edit or remove once all have moved", :aggregate_failures do
        own_lot("near_mint", quantity: 1, location: box) # so that Move copies merges, and the lot itself is removed
        edited, removed = read, read
        send(mover, "3")
        before = state

        expect(Lot.exists?(lot.id)).to be(false)
        expect { edited.revise!(quantity: 3) }.to raise_error(ActiveRecord::RecordNotFound)
        expect { removed.remove! }.to raise_error(ActiveRecord::RecordNotFound)
        expect(state).to eq(before)
      end
    end
  end

  it "finds no lot whose row left the account", :aggregate_failures do
    edited, removed = read, read
    read.update_columns(account_id: create(:user).account.id)
    before = state

    expect { edited.revise!(quantity: 5) }.to raise_error(ActiveRecord::RecordNotFound)
    expect { removed.remove! }.to raise_error(ActiveRecord::RecordNotFound)
    expect(state).to eq(before)
  end

  it "restores a bulk removal once for two that read it", :aggregate_failures do
    own_lot("near_mint", quantity: 3)
    selection = BulkSelection.for(member.sessions.create!, account)
    selection.record!(shown_ids: [], ticked_ids: [], header_rendered: false, header_ticked: true)
    removal = BulkRemoval.remove!(selection)
    first, second = BulkRemoval.find(removal.id), BulkRemoval.find(removal.id)
    sort = CollectionTable::Sort.parse(nil, nil)

    first.undo!(sort:)

    expect { second.undo!(sort:) }.to raise_error(BulkRemoval::NotUndoable)
    expect(account.lots.pluck(:quantity)).to eq([ 3 ])
  end
end
