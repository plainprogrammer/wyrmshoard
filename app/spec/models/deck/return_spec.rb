require "rails_helper"

# Spec 142 Story 5 (AC-5.1, AC-5.2, AC-5.4, AC-8.2, AC-8.4): the borrowed copies of one printing in one zone of the member's
# own deck, returned to the household.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck and the card every example starts from
RSpec.describe Deck::Return, type: :model do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:entry) { create(:mtg_printing, finishes: %w[foil nonfoil]).entry }
  let(:binder) { create(:location, account: shared, name: "Binder") }

  def stamp = Household::Crossing.stamp(member.household_collection)

  # Borrows +count+ of a household lot of +quantity+ for a zone of the member's deck, and gives the borrowed lot.
  def borrow(count = 2, quantity: count, entry: self.entry, zone: "main", of: deck, location: binder, finish: "foil")
    source = create(:lot, account: shared, entry:, location:, finish:, quantity:)
    before = shared.lots.borrowed.ids
    Loan::Borrowing.new(household: shared, borrower: member, zone: of.zone(zone), picks: [ [ source, count ] ]).call!
    shared.lots.borrowed.where.not(id: before).sole
  end

  def giving_back(typed = {}, zone: "main", entry: self.entry, of: deck, user: member, stamp: self.stamp)
    described_class.new(user:, stamp:, deck_id: of.location_id.to_s, zone:, entry_key: entry.external_key, typed:)
  end

  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id) ]

  describe "#rows" do
    it "lists the borrowed lots of that printing in that zone, each prefilled with all", :aggregate_failures do
      foil = borrow(2)
      nonfoil = borrow(1, location: nil, finish: "nonfoil")
      borrow(1, zone: "sideboard")
      borrow(1, entry: create(:mtg_printing).entry)
      borrow(1, of: create(:deck, account: member.account, name: "Burn"))
      create(:lot, account: member.account, entry:, location: deck.zone("main"))

      rows = giving_back.rows

      expect(rows.map { [ it.lot, it.from, it.typed, it.errors ] })
        .to contain_exactly([ foil, binder, "2", [] ], [ nonfoil, nil, "1", [] ])
    end

    it "is empty with nothing borrowed there" do
      deck

      expect(giving_back.rows).to eq([])
    end

    it "keeps what was typed, a lot not posted at 0" do
      borrowed = borrow(2)
      borrow(1, location: nil, finish: "nonfoil")

      expect(giving_back({ borrowed.id.to_s => "1" }).rows.map(&:typed)).to contain_exactly("1", "0")
    end
  end

  describe "#save" do
    it "returns the copies typed and counts them", :aggregate_failures do
      borrowed = borrow(2, quantity: 3)

      giving = giving_back({ borrowed.id.to_s => "1" })

      expect(giving.save).to be(true)
      expect(giving.count).to eq(1)
      expect(borrowed.reload.quantity).to eq(1)
      expect(shared.lots.where(location: binder).sum(:quantity)).to eq(2)
    end

    it "refuses a count over the lot's, one that is no number and all zero, writing nothing", :aggregate_failures do
      borrowed = borrow(2)
      before = held

      [ "3", "x", "-1" ].each do |typed|
        giving = giving_back({ borrowed.id.to_s => typed })

        expect(giving.save).to be(false)
        expect(giving.rows.sole.errors).to eq([ "Choose from 1 to 2 copies." ])
      end

      giving = giving_back({ borrowed.id.to_s => "0" })
      expect(giving.save).to be(false)
      expect(giving.fieldset_errors).to eq([ "Choose from 1 to 2 copies." ])
      expect(held).to eq(before)
    end

    it "is not found for a lot that isn't borrowed there, unless none of it is asked", :aggregate_failures do
      borrowed = borrow(2)
      elsewhere = borrow(1, zone: "sideboard")
      before = held

      expect { giving_back({ borrowed.id.to_s => "1", elsewhere.id.to_s => "1" }).save }.to raise_error(ActiveRecord::RecordNotFound)
      expect(held).to eq(before)
      expect(giving_back({ borrowed.id.to_s => "1", elsewhere.id.to_s => "0" }).save).to be(true)
    end

    it "is refused after the member has left, writing nothing (AC-8.2)", :aggregate_failures do
      borrowed = borrow(2)
      drawn = stamp
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      before = held

      expect { giving_back({ borrowed.id.to_s => "1" }, stamp: drawn).save }.to raise_error(Household::Crossing::Refused)
      expect(held).to eq(before)
    end

    it "is not found for another member's deck (AC-8.4)" do
      borrow(2)

      expect { giving_back(user: members.first).save }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
