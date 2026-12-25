require "rails_helper"

RSpec.describe Household, type: :model do
  describe ".name_for" do
    it "is the user's name and \"'s household\", the name cut to its first 88 characters (spec 090 decision 2, AC-1.5)", :aggregate_failures do
      expect(described_class.name_for("Ada")).to eq("Ada's household")
      expect(described_class.name_for("A")).to eq("A's household")
      long = described_class.name_for("é" * 100)
      expect([ long.length, long ]).to eq([ 100, "#{"é" * 88}'s household" ])
      expect(described_class.name_for("O'Neil")).to eq("O'Neil's household")
    end
  end

  describe ".of_one" do
    it "builds a household of one unsaved, named for the user (spec 122 decision 1)", :aggregate_failures do
      household = described_class.of_one("Ada")

      expect(household).to be_new_record
      expect(household.name).to eq(described_class.name_for("Ada"))
    end
  end

  describe "#admit!" do
    it "admits a user and keeps the household they left (spec 122 decision 1)", :aggregate_failures do
      user = create(:user)
      old = user.membership.household
      household = create(:household)
      households = described_class.count

      expect(household.admit!(user, role: :manager)).to eq(old)

      expect(Membership.where(user_id: user.id).pluck(:household_id, :role)).to eq([ [ household.id, "manager" ] ])
      expect(Account.find(user.account_id).household).to eq(household)
      expect([ described_class.count, described_class.exists?(old.id) ]).to eq([ households, true ])
    end
  end

  it "needs a name of 1 to 100 characters (AC-2.7)", :aggregate_failures do
    expect(build(:household, name: "").tap(&:validate).errors[:name]).to be_present
    expect(build(:household, name: "a" * 101).tap(&:validate).errors[:name]).to be_present
    expect(build(:household, name: "a" * 100)).to be_valid
  end

  it "can't be destroyed while it holds an account or a member, by the model or by the database (AC-2.9)", :aggregate_failures do
    user = create(:user)
    household = user.membership.household

    expect(household.destroy).to be(false)
    expect(described_class.exists?(household.id)).to be(true)
    expect { described_class.connection.execute("DELETE FROM households WHERE id = #{household.id}") }.to raise_error(ActiveRecord::InvalidForeignKey)
    expect(create(:household).destroy).to be_truthy
  end

  describe "its collection (spec 123)" do
    let(:owner) { create(:user) }
    let(:household) { owner.membership.household }

    it "has none until one is made" do
      expect(household.shared_account).to be_nil
    end

    it "makes one, with no user, nothing in it and the instance's default currency, and only once (spec 123 decision 1)", :aggregate_failures do
      allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR"))

      account = household.ensure_shared_account!

      expect(account).to have_attributes(kind: "shared", household:, currency: "EUR", user: nil)
      expect(account.holds_something?).to be(false)
      expect { expect(household.ensure_shared_account!).to eq(account) }.not_to change(Account, :count)
      expect(household.shared_account).to eq(account)
    end

    it "resets every member's sessions when it makes one, and no other household's (spec 123 decision 2)", :aggregate_failures do
      member = join_household(create(:user), of: owner)
      stranger = create(:user)
      Account.shared.where(household:).delete_all # the state before: a household of two with no collection
      mine = [ owner, owner, member ].map { it.sessions.create!(shared_collection: true) }
      theirs = stranger.sessions.create!(shared_collection: true)

      household.reload.ensure_shared_account!

      expect(mine.map { it.reload.shared_collection }).to eq([ false, false, false ])
      expect(theirs.reload.shared_collection).to be(true)
    end

    it "resets no session when the household already has one" do
      household.ensure_shared_account!
      session = owner.sessions.create!(shared_collection: true)

      household.ensure_shared_account!

      expect(session.reload.shared_collection).to be(true)
    end
  end
end
