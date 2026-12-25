require "rails_helper"

# Spec 123 decisions 2 and 4, FR-1: the working collection is resolved in one place, from the session's choice and the
# user's membership now, and nothing else; households show only when there is something to tell apart.
RSpec.describe Current, type: :model do
  after { described_class.reset }

  # Puts +user+ in a new session, loaded as `Authentication` loads it.
  def sign_in(user, shared: false)
    record = user.sessions.create!(shared_collection: shared)
    described_class.reset
    described_class.session = Session.includes(user: :account).find(record.id)
  end

  # Moves +user+'s membership and account to +household+ by SQL, leaving their sessions as they are.
  def move(user, to:)
    Membership.where(user_id: user.id).update_all(household_id: to.id, role: "member")
    Account.where(id: user.account_id).update_all(household_id: to.id)
  end

  describe ".account" do
    it "is the user's own collection by default" do
      _owner, member = household_of_two
      sign_in(member)

      expect(described_class.account).to eq(member.account)
    end

    it "is the household collection when the session says so" do
      _owner, member = household_of_two
      sign_in(member, shared: true)

      expect(described_class.account).to eq(household_collection_of(member))
    end

    it "never resolves to another household's collection (AC-2.6)", :aggregate_failures do
      _owner, member = household_of_two
      old = household_collection_of(member)
      other = create(:user).membership.household
      move(member, to: other)
      sign_in(member, shared: true)

      expect(described_class.account).to eq(member.account)

      new_shared = other.ensure_shared_account!
      sign_in(member, shared: true) # the choice as if still set, whoever set it

      expect(described_class.account).to eq(new_shared)
      expect(described_class.account).not_to eq(old)
    end

    it "reads the membership now, never the one the user object already holds" do
      _owner, member = household_of_two
      sign_in(member, shared: true)
      described_class.user.membership.household # loaded, and about to be stale
      move(member, to: create(:user).membership.household)

      expect(described_class.account).to eq(member.account)
    end

    it "is nil for a visitor" do
      expect(described_class.account).to be_nil
    end

    it "is resolved again when the session is assigned, and when the collection is reset", :aggregate_failures do
      _owner, member = household_of_two
      sign_in(member)
      expect(described_class.account).to eq(member.account)

      described_class.session.shared_collection = true
      expect(described_class.account).to eq(member.account) # once per request

      described_class.reset_collection
      expect(described_class.account).to eq(household_collection_of(member))

      sign_in(create(:user))
      expect(described_class.account).to eq(described_class.user.account)
    end

    it "brings the household's name with the household collection, at no further query" do
      _owner, member = household_of_two
      sign_in(member, shared: true)
      account = described_class.account

      expect(count_queries { account.household.name }).to eq(0)
    end
  end

  describe ".households_show?" do
    def show?(user, shared: false)
      sign_in(user, shared:)
      described_class.households_show?
    end

    it "does not for a household of one with no household collection, whatever another household holds" do
      household_of_two

      expect(show?(create(:user))).to be(false)
    end

    it "does not for a household of two with no household collection" do
      owner = create(:user)
      join_household(create(:user), of: owner)
      Account.shared.delete_all

      expect(show?(owner)).to be(false)
    end

    it "does for a household of two, in either collection", :aggregate_failures do
      owner, member = household_of_two

      expect([ show?(owner), show?(member), show?(member, shared: true) ]).to eq([ true, true, true ])
    end

    it "for a household back to one member, does only while the collection holds something or is the working one (AC-2.5)", :aggregate_failures do
      owner, member = household_of_two
      shared = household_collection_of(owner)
      member.destroy!

      expect(show?(owner)).to be(false)
      expect(show?(owner, shared: true)).to be(true)

      create(:wish, account: shared)
      expect(show?(owner)).to be(true)
    end

    it "does not for a visitor, and asks nothing", :aggregate_failures do
      expect(count_queries { expect(described_class.households_show?).to be(false) }).to eq(0)
      expect(count_queries { described_class.account }).to eq(0)
    end

    it "asks at most two queries with the account, however often (spec 123 Performance)", :aggregate_failures do
      _owner, member = household_of_two

      sign_in(member, shared: true)
      expect(count_queries { 2.times { [ described_class.account, described_class.households_show? ] } }).to be <= 2

      sign_in(member)
      expect(count_queries { 2.times { [ described_class.account, described_class.households_show? ] } }).to eq(1)

      sign_in(create(:user))
      expect(count_queries { 2.times { [ described_class.account, described_class.households_show? ] } }).to eq(1)
    end
  end
end
