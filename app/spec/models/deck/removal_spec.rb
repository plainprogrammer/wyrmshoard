require "rails_helper"

# Spec 142 decision 12, AC-5.5, AC-8.7: a deck is removed with its borrowed copies given back first, in one write.
RSpec.describe Deck::Removal, type: :model do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:binder) { create(:location, account: shared, name: "Binder") }

  def stamp = Household::Crossing.stamp(member.household_collection)
  def removal(shown:, stamp: self.stamp, of: deck) = described_class.new(deck: of, user: member, shown:, stamp:)
  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id, :zone_id), Location.order(:id).pluck(:id) ]

  describe "#call!" do
    it "returns the copies borrowed into every zone, then removes the deck, and says how many came back", :aggregate_failures do
      lend_to_zone(member, deck, "main", quantity: 2, location: binder)
      lend_to_zone(member, deck, "sideboard", quantity: 1)

      expect(removal(shown: 3).call!).to eq(3)

      expect(Deck.where(id: deck.id)).to be_empty
      expect(Loan.where(account: shared)).to be_empty
      expect(shared.locations.loans).to be_empty
      expect(shared.lots.pluck(:location_id, :quantity)).to contain_exactly([ binder.id, 2 ], [ nil, 1 ])
    end

    it "leaves the copies borrowed for another deck where they are", :aggregate_failures do
      other = create(:deck, account: member.account, name: "Elves")
      lend_to_zone(member, other, "main", quantity: 2)

      expect(removal(shown: 0).call!).to eq(0)

      expect(other.borrowed_copies).to eq(2)
      expect(Deck.where(id: deck.id)).to be_empty
    end

    it "refuses, changing nothing, when the deck holds more borrowed copies than the page showed", :aggregate_failures do
      lend_to_zone(member, deck, "main", quantity: 2)
      before = held

      expect { removal(shown: 1).call! }.to raise_error(Household::Crossing::Refused)
      expect(held).to eq(before)
    end

    it "removes when the deck holds fewer than the page showed", :aggregate_failures do
      lend_to_zone(member, deck, "main", quantity: 1)

      expect(removal(shown: 4).call!).to eq(1)
      expect(Deck.where(id: deck.id)).to be_empty
    end

    it "without a stamp removes a deck that borrows nothing", :aggregate_failures do
      deck

      expect(removal(shown: 0, stamp: nil).call!).to eq(0)
      expect(Deck.where(id: deck.id)).to be_empty
    end

    it "without a stamp refuses a deck that borrows, which it could not return, whatever the page showed", :aggregate_failures do
      lend_to_zone(member, deck, "main", quantity: 2)
      before = held

      expect { removal(shown: 2, stamp: nil).call! }.to raise_error(Household::Crossing::Refused)
      expect(held).to eq(before)
      expect(Deck.where(id: deck.id)).to exist
    end

    it "finds the deck through the member's own collection, so another's is not found" do
      theirs = create(:deck, account: members.first.account)

      expect { removal(shown: 0, of: theirs).call! }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "lets a lot in a zone refuse the delete, with the returns rolled back", :aggregate_failures do
      lend_to_zone(member, deck, "main", quantity: 2)
      create_lot_in_zone(deck, "main")
      before = held

      expect { removal(shown: 2).call! }.to raise_error(ActiveRecord::InvalidForeignKey)
      expect(held).to eq(before)
    end
  end
end
