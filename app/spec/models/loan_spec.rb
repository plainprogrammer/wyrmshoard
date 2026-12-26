require "rails_helper"

# Spec 142, ADR 0039: the row of a loan location, and the one way a deck finds the loans that are its own.
RSpec.describe Loan, type: :model do
  let(:member) { household_of_two.last }
  let(:deck) { create(:deck, account: member.account) }
  let(:zones) { member.account.locations.zones_of_decks }

  def lend(loan, quantity) = create(:lot, account: loan.account, location: loan.location, quantity:)

  describe "the factory" do
    it "makes a loan of a household's collection in its own loan location", :aggregate_failures do
      loan = create(:loan, member:)

      expect(loan.account).to eq(household_collection_of(member))
      expect([ loan.location.kind, loan.location.account_id ]).to eq([ "loan", loan.account_id ])
      expect([ loan.borrower, loan.zone.account_id ]).to eq([ member, member.account_id ])
      expect(loan.from_location).to be_nil
      expect(member.account.loans).to be_empty
    end

    it "makes an unlinked one with the trait", :aggregate_failures do
      loan = create(:loan, :unlinked, member:)

      expect([ loan.borrower_id, loan.zone_id ]).to eq([ nil, nil ])
      expect(loan.location.name).to eq(member.name)
    end
  end

  describe ".linked (FR-3)" do
    it "reads only the borrower's own zones in the current household", :aggregate_failures do
      linked = create(:loan, member:, zone: deck.zone("main"))
      create(:loan, :unlinked, member:)
      former = household_collection_of(household_of_two(name: "Kim").first)
      create(:loan, member:, account: former, zone: deck.zone("main"))
      owner = User.find(Membership.find_by!(user: member).household.memberships.where.not(user: member).sole.user_id)
      create(:loan, member:, borrower: owner, zone: deck.zone("main"))

      expect(described_class.count).to eq(4)
      expect(described_class.linked(owner: member.account, zones:)).to contain_exactly(linked)
      expect(described_class.linked(owner: member.account, zones: [ deck.zone("main").id ])).to contain_exactly(linked)
      expect(described_class.linked(owner: member.account, zones: [ deck.zone("sideboard").id ])).to be_empty
    end

    it "matches nothing for a shared owner" do
      create(:loan, member:, zone: deck.zone("main"))

      expect(described_class.linked(owner: household_collection_of(member), zones:)).to be_empty
    end

    it "is one statement" do
      create(:loan, member:, zone: deck.zone("main"))
      owner = member.account

      expect(count_queries { described_class.linked(owner:, zones: owner.locations.zones_of_decks).to_a }).to eq(1)
    end
  end

  describe ".copies_borrowed_by" do
    it "is the copies in the loans of that borrower, and no other's or an unlinked one's", :aggregate_failures do
      loan = create(:loan, member:)
      lend(loan, 3)
      lend(create(:loan, :unlinked, member:), 10)

      expect(described_class.copies_borrowed_by(member)).to eq(3)
      expect(described_class.copies_borrowed_by(create(:user))).to eq(0)
    end
  end

  describe ".unlink!" do
    it "nulls the borrower and the zone of that user's loans in that collection, and no other's", :aggregate_failures do
      mine = create(:loan, member:)
      theirs = create(:loan, member: household_of_two.last)

      described_class.unlink!(household: mine.account, user: member)

      expect(mine.reload).to have_attributes(borrower_id: nil, zone_id: nil)
      expect(theirs.reload.borrower_id).to be_present
    end
  end

  describe ".relabel!" do
    it "names the loan locations linked to the user for their name, as stored", :aggregate_failures do
      loan = create(:loan, member:)
      unlinked = create(:loan, :unlinked, member:)
      member.update!(name: "  Sam  Two ")

      described_class.relabel!(member)

      expect(loan.location.reload.name).to eq(member.name)
      expect(unlinked.location.reload.name).to eq("Sam")
    end
  end

  describe ".copies_of" do
    it "is the copies in those loans' locations, in one statement", :aggregate_failures do
      one = create(:loan, member:)
      two = create(:loan, member:, zone: deck.zone("main"))
      lend(one, 2)
      lend(one, 1)
      lend(two, 3)
      lend(create(:loan, :unlinked, member:), 10)
      create(:lot, account: one.account, quantity: 7)

      expect(described_class.copies_of(described_class.where(id: [ one.id, two.id ]))).to eq(6)
      expect(described_class.copies_of(described_class.none)).to eq(0)
      expect(count_queries { described_class.copies_of(described_class.where(id: one.id)) }).to eq(1)
    end
  end
end
