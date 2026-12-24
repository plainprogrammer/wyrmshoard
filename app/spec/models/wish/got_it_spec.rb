require "rails_helper"

# Spec 117 decisions 3 to 7 (Stories 1, 2 and 4): a wish, or part of it, becomes owned copies in one write.
RSpec.describe Wish::GotIt, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:session) { user.sessions.create! }
  let(:entry) { printing }

  def printing(finishes: %w[nonfoil foil], **attributes)
    create(:mtg_printing, entry: create(:catalog_entry, **attributes), finishes:).entry
  end

  def wish_for(quantity: 3, printing: entry, finish: "foil", **attributes)
    create(:wish, account:, entry: printing, finish:, quantity:, **attributes)
  end

  def got_it(wish, shown: described_class.shown_for(wish), printing_key: nil, location: nil, **fields)
    fields = { quantity: "1", finish: "", condition: "", price_paid: "", location_id: location&.id.to_s }.merge(fields)
    described_class.new(session:, wish:, printing_key:, fields:, shown:, location:)
  end

  def state
    [ account.wishes.order(:id), account.lots.order(:id), Wish::Acquisition.order(:id) ].map { |rows| rows.reload.map(&:attributes) }
  end

  def earlier_record
    Wish::Acquisition.create!(session:, account:, quantity: 1, wish_data: { "note" => "earlier" })
  end

  describe "a write" do
    it "adds 2 of 3 and leaves 1", :aggregate_failures do
      location = create(:location, account:, name: "Blue binder")
      wish = wish_for(max_price_cents: 400, note: "cube")
      before = Wish::Acquisition.snapshot(wish.reload)

      write = got_it(wish, location:, quantity: "2", condition: "near_mint", price_paid: "4.50")

      expect(write.save).to eq(:done)
      lot = account.lots.sole
      expect(lot).to have_attributes(catalog_entry_id: entry.id, quantity: 2, finish: "foil", condition: "near_mint",
        price_paid_cents: 450, location_id: location.id)
      expect(wish.reload.quantity).to eq(1)
      expect(account.wish_acquisitions.sole).to have_attributes(session_id: session.id, lot_id: lot.id, wish_id: wish.id,
        quantity: 2, wish_data: before)
      expect(write).to have_attributes(entry:, location:, added: 2, remaining: 1, acquisition: account.wish_acquisitions.sole)
    end

    it "takes the fields and what was shown as request parameters", :aggregate_failures do
      wish = wish_for
      shown = ActionController::Parameters.new(described_class.shown_for(wish)).permit(:quantity, :printing, :finish)
      fields = ActionController::Parameters.new(quantity: "2", condition: "damaged").permit(:quantity, :condition)

      write = described_class.new(session:, wish:, printing_key: nil, fields:, shown:, location: nil)

      expect(write.save).to eq(:done)
      expect(account.lots.sole).to have_attributes(quantity: 2, condition: "damaged", location_id: nil)
    end

    it "removes the wish at zero", :aggregate_failures do
      wish = wish_for(quantity: 1, note: "cube")

      write = got_it(wish)

      expect(write.save).to eq(:done)
      expect(account.wishes).to be_empty
      expect(write).to have_attributes(added: 1, remaining: 0)
      expect(write.acquisition.reload).to have_attributes(wish_id: nil, wish_data: include("note" => "cube"))
    end

    it "merges into a lot of the same identity", :aggregate_failures do
      held = Lot.add!(account:, entry:, quantity: 1, finish: "foil", condition: "near_mint")

      expect(got_it(wish_for, quantity: "2", condition: "near_mint").save).to eq(:done)
      expect(account.lots.sole).to have_attributes(id: held.id, quantity: 3)
    end

    it "supersedes the session's earlier record", :aggregate_failures do
      earlier = earlier_record
      elsewhere = Wish::Acquisition.create!(session: user.sessions.create!, account:, quantity: 1, wish_data: { "note" => "there" })

      write = got_it(wish_for)

      expect(write.save).to eq(:done)
      expect(earlier.reload).not_to be_usable
      expect(elsewhere.reload).to be_usable
      expect(session.wish_acquisitions.usable).to eq([ write.acquisition ])
    end

    it "works on a retired printing wish", :aggregate_failures do
      wish = wish_for(printing: printing(retired_at: 1.day.ago))

      expect(got_it(wish).save).to eq(:done)
      expect(account.lots.sole.catalog_entry_id).to eq(wish.catalog_entry_id)
    end

    it "takes a printing wish's own printing, whatever the address names", :aggregate_failures do
      wish = wish_for

      expect(got_it(wish, printing_key: printing.external_key).save).to eq(:done)
      expect(account.lots.sole.catalog_entry_id).to eq(entry.id)
    end
  end

  describe "the quantity" do
    it "refuses a quantity over the wish, zero, blank and text", :aggregate_failures do
      wish = wish_for(quantity: 2)
      before = state

      [ "3", "0", "", "two", "1.5", "-1" ].each do |quantity|
        write = got_it(wish, quantity:)

        expect(write.save).to eq(:invalid), quantity.inspect
        expect(write.form.errors.to_hash).to eq(quantity: [ "Enter a number from 1 to 2." ])
        expect(write.form.quantity).to eq(quantity)
      end
      expect(state).to eq(before)
    end

    it "delimits a limit of 1,000 or more" do
      write = got_it(wish_for(quantity: 1_500), quantity: "1501")
      write.save

      expect(write.form.errors[:quantity]).to eq([ "Enter a number from 1 to 1,500." ])
    end

    it "starts at the wish's quantity" do
      expect(described_class::Form.for(wish: wish_for, entry:).quantity).to eq("3")
    end
  end

  describe "a refused add" do
    it "leaves everything at the lot cap", :aggregate_failures do
      Lot.add!(account:, entry:, quantity: 9_999, finish: "foil")
      wish = wish_for
      earlier = earlier_record
      before = state

      write = got_it(wish, quantity: "1")

      expect(write.save).to eq(:invalid)
      expect(write.form.errors[:quantity]).to eq([ "One lot can hold at most 9,999 copies." ])
      expect(state).to eq(before)
      expect(earlier.reload).to be_usable
      expect(wish.quantity).to eq(3)
    end

    it "writes nothing inside a caller's transaction either", :aggregate_failures do
      Lot.add!(account:, entry:, quantity: 9_999, finish: "foil")
      wish = wish_for
      earlier = earlier_record

      ApplicationRecord.transaction { expect(got_it(wish).save).to eq(:invalid) }

      expect(earlier.reload).to be_usable
    end

    it "leaves everything when the location was removed after it was found", :aggregate_failures do
      location = create(:location, account:)
      wish = wish_for
      earlier_record
      write = got_it(wish, location:)
      Location.find(location.id).destroy!
      before = state

      expect { write.save }.to raise_error(ActiveRecord::InvalidForeignKey)
      expect(state).to eq(before)
    end
  end

  describe "a wish that changed" do
    it "adds once for two writes from the wish both showed (spec 117 AC-4.6)", :aggregate_failures do
      id = wish_for.id
      first, second = Wish.find(id), Wish.find(id)
      shown = described_class.shown_for(second)

      expect(got_it(first, shown:, quantity: "2").save).to eq(:done)
      refused = got_it(second, shown:, quantity: "2")
      before = state

      expect(refused.save).to eq(:changed)
      expect(state).to eq(before)
      expect(account.lots.sole.quantity).to eq(2)
      expect(refused.form.quantity).to eq("1")
    end

    it "is not found by the second of two writes when the wish went at zero", :aggregate_failures do
      id = wish_for(quantity: 1).id
      first, second = Wish.find(id), Wish.find(id)
      shown = described_class.shown_for(second)

      expect(got_it(first, shown:).save).to eq(:done)
      before = state

      expect { got_it(second, shown:).save }.to raise_error(ActiveRecord::RecordNotFound)
      expect(state).to eq(before)
    end

    it "counts a lowered wish and an edited printing or finish as changed", :aggregate_failures do
      changes = [ { quantity: 2 }, { entry: printing }, { finish: "nonfoil" }, { finish: nil } ]

      changes.each do |change|
        wish = wish_for(printing: printing)
        shown = described_class.shown_for(wish)
        Wish.find(wish.id).update!(change)
        before = state

        write = got_it(wish, shown:, quantity: "99", condition: "damaged", price_paid: "2.00", location_id: "7")

        expect(write.save).to eq(:changed), change.keys.inspect
        expect(write.form.errors.to_hash).to eq(quantity: [ "This wish changed. Check it and try again." ])
        expect(write.form).to have_attributes(quantity: wish.reload.quantity.to_s, condition: "damaged", price_paid: "2.00",
          location_id: "7")
        expect(write.entry).to eq(wish.entry)
        expect(state).to eq(before)
      end
    end

    it "counts a missing or malformed shown as changed", :aggregate_failures do
      wish = wish_for
      shown = described_class.shown_for(wish)

      [ {}, nil, "junk", [ "junk" ], shown.except("finish"), shown.merge("quantity" => "03") ].each do |sent|
        expect(got_it(wish, shown: sent).save).to eq(:changed), sent.inspect
      end
      expect(account.lots).to be_empty
    end

    it "keeps the typed finish when the printing offers it", :aggregate_failures do
      wish = wish_for(finish: nil)

      kept = got_it(wish, shown: {}, finish: "nonfoil")
      kept.save
      dropped = got_it(wish, shown: {}, finish: "etched")
      dropped.save

      expect(kept.form.finish).to eq("nonfoil")
      expect(dropped.form.finish).to be_blank
    end

    it "is judged before the printing named, with no form when that can't be listed", :aggregate_failures do
      wish = wish_for(printing: nil, identity: entry.identity, finish: nil)

      write = got_it(wish, shown: {}, printing_key: "unknown")

      expect(write.save).to eq(:changed)
      expect(write).to have_attributes(entry: nil, form: nil)
    end
  end

  describe "the finish" do
    it "uses the wish's finish whatever is sent", :aggregate_failures do
      write = got_it(wish_for, finish: "nonfoil")

      expect(write.save).to eq(:done)
      expect(account.lots.sole.finish).to eq("foil")
      expect(write.form).to have_attributes(fixed_finish: "foil", finish: "foil", finish_required?: false)
    end

    it "asks for a finish when the printing has several", :aggregate_failures do
      wish = wish_for(finish: nil)

      blank = got_it(wish)
      expect(blank.save).to eq(:invalid)
      expect(blank.form.errors.to_hash).to eq(finish: [ "Choose a finish." ])
      expect(blank.form).to have_attributes(fixed_finish: nil, finish_required?: true)

      unlisted = got_it(wish, finish: "etched")
      expect(unlisted.save).to eq(:invalid)
      expect(unlisted.form.errors.to_hash).to eq(finish: [ "isn't available for this printing" ])
      expect(account.lots).to be_empty

      expect(got_it(wish, finish: "nonfoil").save).to eq(:done)
      expect(account.lots.sole.finish).to eq("nonfoil")
    end

    it "takes a printing with no finishes", :aggregate_failures do
      write = got_it(wish_for(printing: printing(finishes: []), finish: nil))

      expect(write.save).to eq(:done)
      expect(account.lots.sole.finish).to be_nil
      expect(write.form).to have_attributes(fixed_finish: nil, finish_required?: false)
    end

    it "offers finishes when the printing lost the wish's", :aggregate_failures do
      wish = wish_for
      MTG::Printing.find_by!(catalog_entry_id: entry.id).update!(finishes: %w[nonfoil etched])

      blank = got_it(wish)
      expect(blank.save).to eq(:invalid)
      expect(blank.form.errors.to_hash).to eq(finish: [ "Choose a finish." ])
      expect(blank.form).to have_attributes(fixed_finish: nil, finish_required?: true)

      expect(got_it(wish, finish: "nonfoil").save).to eq(:done)
      expect(account.lots.sole.finish).to eq("nonfoil")
    end
  end

  describe "a wish for any printing" do
    def any_wish(finish: "foil") = wish_for(printing: nil, identity: entry.identity, finish:)

    it "takes a choice", :aggregate_failures do
      wish = any_wish

      write = got_it(wish, printing_key: entry.external_key, quantity: "2")

      expect(write.save).to eq(:done)
      expect(account.lots.sole).to have_attributes(catalog_entry_id: entry.id, quantity: 2, finish: "foil")
      expect(wish.reload).to have_attributes(quantity: 1, catalog_entry_id: nil)
      expect(write.acquisition.wish_data).to include("catalog_entry_id" => nil, "catalog_identity_id" => entry.catalog_identity_id)
    end

    it "raises for a printing that is not a choice", :aggregate_failures do
      wish = any_wish
      before = state

      [ printing.external_key, "unknown" ].each do |key|
        expect { got_it(wish, printing_key: key).save }.to raise_error(ActiveRecord::RecordNotFound)
      end
      expect(state).to eq(before)
    end

    it "answers :no_printing with none", :aggregate_failures do
      wish = any_wish(finish: "etched")
      before = state

      expect(got_it(wish).save).to eq(:no_printing)
      expect(state).to eq(before)
    end

    it "answers :no_printing when the address names none", :aggregate_failures do
      write = got_it(any_wish)

      expect(write.save).to eq(:no_printing)
      expect(write).to have_attributes(entry: nil, form: nil, acquisition: nil)
    end
  end
end
