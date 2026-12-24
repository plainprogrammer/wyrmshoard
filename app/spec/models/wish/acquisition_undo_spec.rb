require "rails_helper"

# Spec 117 decision 8 (Story 3): the Undo of a Got it takes the added copies out and puts the quantity back.
RSpec.describe Wish::Acquisition, "#undo!", type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:session) { user.sessions.create! }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def wish_for(quantity:, printing: entry, finish: "foil", **attributes)
    create(:wish, account:, entry: printing, finish:, quantity:, **attributes)
  end

  # What a Got it of `count` copies leaves behind: the copies in their lot, the wish lowered or gone, and the record.
  def got_it(wish, count, printing: wish.entry || entry)
    lot = Lot.add!(account:, entry: printing, quantity: count, finish: wish.finish || "foil")
    wish_data = described_class.snapshot(wish)
    left = wish.quantity - count
    left.zero? ? wish.destroy! : wish.update!(quantity: left)
    described_class.create!(session:, account:, lot:, wish: (wish unless left.zero?), quantity: count, wish_data:)
  end

  def another_printing
    create(:mtg_printing, entry: create(:catalog_entry, identity: entry.identity), finishes: %w[nonfoil foil]).entry
  end

  def state
    [ account.wishes.order(:id).map(&:attributes), account.lots.order(:id).map(&:attributes) ]
  end

  def expect_refusal(acquisition, error)
    before = state

    expect { acquisition.undo! }.to raise_error(error)
    expect(state).to eq(before)
  end

  it "takes the added copies out and puts the quantity back", :aggregate_failures do
    wish = wish_for(quantity: 3)
    acquisition = got_it(wish, 2)

    undone = acquisition.undo!

    expect(undone).to have_attributes(quantity: 2, entry:, wanted: 3, lot_removed: true)
    expect(account.lots).to be_empty
    expect(wish.reload.quantity).to eq(3)
    expect(acquisition.reload).not_to be_usable
  end

  it "makes a wish gone at zero again", :aggregate_failures do
    wish = wish_for(quantity: 1, max_price_cents: 400, note: "cube", created_at: 3.days.ago)
    made_at = wish.reload.created_at
    newer = create(:wish, account:, created_at: 1.day.ago)
    acquisition = got_it(wish, 1)

    undone = acquisition.undo!

    remade = account.wishes.order(created_at: :desc).last
    expect(undone).to have_attributes(wanted: 1, lot_removed: true)
    expect(account.wishes.order(created_at: :desc).first).to eq(newer)
    expect(remade).to have_attributes(catalog_identity_id: entry.catalog_identity_id, catalog_entry_id: entry.id,
      finish: "foil", quantity: 1, max_price_cents: 400, note: "cube", created_at: made_at)
    expect(account.lots).to be_empty
  end

  it "makes an any-printing wish again as one", :aggregate_failures do
    wish = wish_for(quantity: 2, printing: nil, identity: entry.identity, finish: nil)
    acquisition = got_it(wish, 2)

    acquisition.undo!

    expect(account.wishes.sole).to have_attributes(catalog_identity_id: entry.catalog_identity_id, catalog_entry_id: nil,
      finish: nil, quantity: 2)
  end

  it "takes only the added copies from a merged lot", :aggregate_failures do
    held = Lot.add!(account:, entry:, quantity: 1, finish: "foil")
    acquisition = got_it(wish_for(quantity: 2), 2)
    expect(held.reload.quantity).to eq(3)

    expect(acquisition.undo!).to have_attributes(lot_removed: false)
    expect(account.lots.sole).to have_attributes(id: held.id, quantity: 1)
  end

  it "refuses when the lot is gone or holds fewer", :aggregate_failures do
    fewer = got_it(wish_for(quantity: 3), 2)
    fewer.lot.update!(quantity: 1)
    expect_refusal(fewer, described_class::CopiesChanged)
    expect(fewer.reload).to be_usable

    fewer.lot.destroy!
    expect_refusal(fewer, described_class::CopiesChanged)
    expect(fewer.reload).to be_usable
  end

  it "makes no wish when the copies changed", :aggregate_failures do
    acquisition = got_it(wish_for(quantity: 1), 1)
    account.lots.sole.destroy!

    expect_refusal(acquisition, described_class::CopiesChanged)
    expect(account.wishes).to be_empty
  end

  it "refuses a spent record", :aggregate_failures do
    used = got_it(wish_for(quantity: 3), 1)
    used.undo!
    expect_refusal(used, described_class::NotUndoable)

    superseded = got_it(account.wishes.sole, 1)
    described_class.supersede!(session)
    expect_refusal(superseded, described_class::NotUndoable)

    ended = got_it(account.wishes.sole, 1)
    described_class.end_for!(account)
    expect_refusal(ended, described_class::NotUndoable)
  end

  it "acts once for two loaded records of one Got it (spec 117 AC-3.9)", :aggregate_failures do
    wish = wish_for(quantity: 3)
    Lot.add!(account:, entry:, quantity: 5, finish: "foil")
    id = got_it(wish, 2).id
    first, second = described_class.find(id), described_class.find(id)

    first.undo!

    expect_refusal(second, described_class::NotUndoable)
    expect(account.lots.sole.quantity).to eq(5)
    expect(wish.reload.quantity).to eq(3)
  end

  it "adds to the same wish as edited", :aggregate_failures do
    wish = wish_for(quantity: 3)
    acquisition = got_it(wish, 2)
    other = another_printing
    Wish.find(wish.id).revise!(entry: other, finish: "nonfoil", quantity: 5, max_price_cents: nil, note: "later")

    expect(acquisition.undo!).to have_attributes(wanted: 7, entry:)
    expect(account.wishes.sole).to have_attributes(id: wish.id, catalog_entry_id: other.id, finish: "nonfoil", quantity: 7,
      max_price_cents: nil, note: "later")
    expect(account.lots).to be_empty
  end

  it "adds to a matching wish added since, keeping its price", :aggregate_failures do
    acquisition = got_it(wish_for(quantity: 1, max_price_cents: 400, note: "cube"), 1)
    added_since = wish_for(quantity: 1, max_price_cents: 900)

    expect(acquisition.undo!).to have_attributes(wanted: 2)
    expect(account.wishes.sole).to have_attributes(id: added_since.id, quantity: 2, max_price_cents: 900, note: "cube")
  end

  it "makes the wish again beside one it was merged into", :aggregate_failures do
    other = another_printing
    wish = wish_for(quantity: 3, max_price_cents: 400, note: "cube")
    survivor = wish_for(quantity: 4, printing: other)
    acquisition = got_it(wish, 2)
    Wish.find(wish.id).revise!(entry: other, finish: "foil", quantity: 1, max_price_cents: nil, note: nil)

    expect(acquisition.undo!).to have_attributes(wanted: 2)
    expect(account.wishes.find_by!(catalog_entry_id: entry.id)).to have_attributes(quantity: 2, max_price_cents: 400, note: "cube")
    expect(survivor.reload.quantity).to eq(5)
    expect(account.wishes.count).to eq(2)
  end

  it "refuses over 9,999", :aggregate_failures do
    wish = wish_for(quantity: 3)
    acquisition = got_it(wish, 2)
    wish.update!(quantity: 9_998)

    expect_refusal(acquisition, ActiveRecord::RecordInvalid)
    expect(acquisition.reload).to be_usable
    expect { acquisition.undo! }.to raise_error(ActiveRecord::RecordInvalid) { |error|
      expect(error.record.errors[:quantity]).to eq([ "A wish can hold at most 9,999. You already want 9,998." ])
    }
  end

  it "leaves the wish as it was when the lot no longer saves", :aggregate_failures do
    Lot.add!(account:, entry:, quantity: 1, finish: "foil")
    acquisition = got_it(wish_for(quantity: 3), 2)
    MTG::Printing.find_by!(catalog_entry_id: entry.id).update!(finishes: %w[nonfoil])

    expect_refusal(acquisition, ActiveRecord::RecordInvalid)
    expect(acquisition.reload).to be_usable
  end

  it "writes nothing on a refusal inside a caller's transaction either", :aggregate_failures do
    Lot.add!(account:, entry:, quantity: 1, finish: "foil")
    acquisition = got_it(wish_for(quantity: 3), 2)
    MTG::Printing.find_by!(catalog_entry_id: entry.id).update!(finishes: %w[nonfoil])

    ApplicationRecord.transaction { expect_refusal(acquisition, ActiveRecord::RecordInvalid) }

    expect(account.wishes.sole.quantity).to eq(1)
  end
end
