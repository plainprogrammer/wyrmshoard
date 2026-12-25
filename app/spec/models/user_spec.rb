require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it "normalises the email and requires a well-formed, unique one", :aggregate_failures do
      create(:user, email_address: "Ann@Example.test")

      expect(build(:user, email_address: "  ANN@example.TEST ").tap(&:validate).errors[:email_address]).to include("is already used")
      expect(build(:user, email_address: "no-at-sign").tap(&:validate).errors[:email_address]).to include("must look like name@example.com")
      expect(build(:user, email_address: "two@@x.test").tap(&:validate).errors[:email_address]).to be_present
      expect(build(:user, email_address: "sp ace@x.test").tap(&:validate).errors[:email_address]).to be_present
    end

    it "requires a name of at most 100 characters and a password of at least 12", :aggregate_failures do
      expect(build(:user, name: "").tap(&:validate).errors[:name]).to be_present
      expect(build(:user, name: "a" * 101).tap(&:validate).errors[:name]).to be_present
      expect(build(:user, password: "short").tap(&:validate).errors[:password]).to include("must be at least 12 characters")
    end
  end

  it "creates its own account" do
    expect { create(:user) }.to change(Account, :count).by(1)
  end

  it "starts its account at the instance default however it is created (spec 038 AC-3.1)", :aggregate_failures do
    allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR"))
    registration = Registration.new(name: "Ann", email_address: "ann@example.test", password: "a long enough secret", password_confirmation: "a long enough secret")
    registration.save

    expect(create(:user).account.currency).to eq("EUR")
    expect(User::Command.call(email: "bo@example.test", password: "a long enough secret").first.account.currency).to eq("EUR")
    expect(registration.user.reload.account.currency).to eq("EUR")
  end

  it "uses the first letter of the name as the avatar initial" do
    expect(build(:user, name: "james").initial).to eq("J")
  end

  it "can't have a household collection as its account (spec 123 decision 1)", :aggregate_failures do
    shared = create(:user).membership.household.ensure_shared_account!
    user = build(:user, account: shared)
    user.build_membership(household: shared.household, role: :member)

    expect(user).not_to be_valid
    expect(user.errors[:account]).to eq([ "can't be a household collection" ])
  end

  describe "household (spec 090)" do
    it "is made with a household named for it, an account in it and a manager membership (AC-1.1)", :aggregate_failures do
      user = create(:user, name: "Ada")

      expect(user.membership).to have_attributes(role: "manager", household: have_attributes(name: "Ada's household"))
      expect(user.account).to have_attributes(kind: "personal", household: user.membership.household)
      expect(Household.count).to eq(1)
    end

    it "gives a user with 100 characters a name of exactly 100 (AC-1.5)" do
      expect(create(:user, name: "n" * 100).membership.household.name).to eq("#{"n" * 88}'s household")
    end

    it "makes nothing for a user that is invalid (AC-1.6)", :aggregate_failures do
      expect { build(:user, name: "").save }.not_to change { [ Household.count, Membership.count, Account.count ] }
    end

    it "is refused when its membership is in another household than its account's (AC-2.6)", :aggregate_failures do
      user = create(:user)
      user.account.household = create(:household)

      expect(user).not_to be_valid
      expect(user.errors[:membership]).to be_present
      expect(create(:user)).to be_valid
    end

    it "removes its membership, its account and its household when it is deleted (AC-4.4)", :aggregate_failures do
      user = create(:user)
      household = user.membership.household

      user.destroy!

      expect([ Household.exists?(household.id), Membership.exists?(user_id: user.id), Account.exists?(user.account_id) ]).to eq([ false, false, false ])
    end

    it "reads no household or membership when a user loaded as a session loads it is validated, twice (AC-4.5)", :aggregate_failures do
      user = create(:user)
      loaded = Session.includes(user: :account).find(user.sessions.create!.id).user
      seen = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { seen << payload[:sql] if payload[:sql].match?(/\b(households|memberships)\b/i) }, "sql.active_record") do
        2.times { expect(loaded).to be_valid }
        loaded.update!(collection_view: "table")
      end
      expect(seen).to be_empty
    end

    it "keeps the invariants however it is made and deleted (AC-2.8)" do
      create(:user)
      create(:admin).destroy!
      expect_household_invariants!
    end
  end

  describe "a household's last member and its collection (spec 123 decision 11)" do
    let(:ada) { create(:user, name: "Ada") }
    let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
    let!(:shared) { household_collection_of(ada) }

    it "leaves no household and no account when the members are deleted one by one (AC-6.4)", :aggregate_failures do
      household = shared.household

      sam.destroy!
      expect(Account.exists?(shared.id)).to be(true) # the household still has a member

      described_class.find(ada.id).destroy!

      expect([ Household.exists?(household.id), Account.count, Membership.count ]).to eq([ false, 0, 0 ])
      expect_household_invariants!
    end

    it "never takes a household collection that holds something", :aggregate_failures do
      sam.destroy!
      create(:wish, account: shared)

      described_class.find(ada.id).destroy

      expect(Account.exists?(shared.id)).to be(true)
      expect(Household.exists?(shared.household_id)).to be(true)
      expect(shared.wishes.count).to eq(1)
    end
  end

  describe "the only member of a household whose collection holds something (spec 123 decision 11, AC-6.4, AC-9.3)" do
    let(:ada) { create(:user, name: "Ada") }
    let!(:shared) { ada.membership.household.ensure_shared_account! }

    def rows = [ described_class.count, Account.count, Membership.count, Household.count, Lot.count, Location.count, Wish.count ]

    {
      "a copy" => -> { create(:lot, account: shared) },
      "a place" => -> { create(:location, account: shared) },
      "a deck" => -> { create(:deck, account: shared) },
      "a wish" => -> { create(:wish, account: shared) }
    }.each do |what, hold|
      it "can't be deleted while the household collection holds #{what}: destroy answers false and writes nothing", :aggregate_failures do
        instance_exec(&hold)
        user = described_class.find(ada.id)

        expect(user.household_collection_stranded_by_delete?).to be(true)
        expect { expect(user.destroy).to be(false) }.not_to change { rows }
        expect(user.errors[:base]).to eq([ "is the only member of a household whose household collection isn't empty." ])
      end
    end

    it "can be deleted while the household collection is empty, whatever their own collection holds", :aggregate_failures do
      create(:lot, account: ada.account)
      create(:lot, account: create(:user).membership.household.ensure_shared_account!) # another household's cards
      user = described_class.find(ada.id)

      expect(user.household_collection_stranded_by_delete?).to be(false)
      expect(user.destroy).to be_truthy
      expect(Account.exists?(shared.id)).to be(false)
    end

    it "is not stranded by a delete while the household has another member, who keeps the collection", :aggregate_failures do
      sam = join_household(create(:user, name: "Sam"), of: ada)
      create(:lot, account: shared)
      user = described_class.find(sam.id)

      expect(user.household_collection_stranded_by_delete?).to be(false)
      expect { user.destroy! }.not_to change { [ Account.shared.count, Household.count, Lot.count ] }
      expect(described_class.find(ada.id).household_collection_stranded_by_delete?).to be(true)
    end

    it "is false for someone whose household has no household collection" do
      expect(create(:user).household_collection_stranded_by_delete?).to be(false)
    end
  end

  describe "a member's working state (spec 123 decision 9, AC-3.7)" do
    let(:ada) { create(:user, name: "Ada") }
    let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
    let(:shared) { household_collection_of(ada) }
    let(:entry) { create(:mtg_printing, finishes: %w[nonfoil]).entry }

    before { [ [ shared, ada ], [ shared, sam ], [ sam.account, sam ] ].each { |account, member| fill(account, member) } }

    def fill(account, member)
      NumberEntry.add!(account:, user: member, entry:, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
      Scanner::Sitting.add!(account:, user: member, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
      ImportUpload.store!(account:, user: member, bytes: "{}", plan: ImportHelpers::FakePlan.new("fp"))
    end

    def held(account, member) = [ account.number_entry(member), account.scanner_sitting(member), account.import_upload(member) ]

    it "discards one member's rows of one account, and their file", :aggregate_failures do
      blob = shared.import_upload(sam).file.blob

      sam.discard_working_state_in(shared)

      expect(held(shared, sam)).to eq([ nil, nil, nil ])
      expect([ ActiveStorage::Blob.exists?(blob.id), blob.service.exist?(blob.key) ]).to eq([ false, false ])
      expect(held(shared, ada) + held(sam.account, sam)).to all(be_present)
    end

    it "keeps every row when the delete of the user is refused", :aggregate_failures do
      expect(described_class.find(ada.id).destroy).to be(false) # the only manager

      expect(held(shared, ada)).to all(be_present)
    end

    it "reads nothing from a household collection for a caller that names no member" do
      expect(held(shared, nil) + [ shared.number_entry, shared.scanner_sitting, shared.import_upload ]).to all(be_nil)
    end

    it "needs a member where the account has no user of its own", :aggregate_failures do
      expect { NumberEntry.add!(account: shared, entry:, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16)) }
        .to raise_error(ActiveRecord::RecordInvalid, /User must exist/)
      expect { Scanner::Sitting.add!(account: shared, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16)) }
        .to raise_error(ActiveRecord::RecordInvalid, /User must exist/)
      expect { Scanner::Sitting.choose!(account: shared, condition: "near_mint") }.to raise_error(ActiveRecord::RecordInvalid, /User must exist/)
    end
  end

  describe "#claim_household_removal (spec 122 decision 7)" do
    let(:user) { create(:user).tap { it.update!(removed_from_household: "Ada's household") } }

    def statements(&)
      seen = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { seen << payload[:sql] }, "sql.active_record", &)
      seen
    end

    it "claims the notice once (AC-3.6)", :aggregate_failures do
      first = described_class.find(user.id)
      second = described_class.find(user.id)
      updated_at = first.updated_at
      travel 1.day

      expect([ first.claim_household_removal, second.claim_household_removal ]).to eq([ "Ada's household", nil ])
      expect(described_class.find(user.id)).to have_attributes(removed_from_household: nil, updated_at:)
      expect([ first, second ].map(&:removed_from_household)).to eq([ nil, nil ])
      expect([ first, second ].map(&:changed?)).to eq([ false, false ])
    end

    it "runs no query for a user owed nothing (AC-3.8)", :aggregate_failures do
      nothing = create(:user)

      expect(statements { expect(nothing.claim_household_removal).to be_nil }).to be_empty
    end

    [ ActiveRecord::StatementTimeout, SQLite3::BusyException ].each do |error|
      it "says nothing and leaves it owed when the database is busy (#{error})", :aggregate_failures do
        claimant = described_class.find(user.id)
        allow(described_class).to receive(:where).and_raise(error)

        expect(claimant.claim_household_removal).to be_nil
        expect(claimant.removed_from_household).to eq("Ada's household")
        expect(described_class.find(user.id).removed_from_household).to eq("Ada's household")
      end
    end
  end

  # No `before`: the `:committed` example builds its rows in its own body.
  describe "the delete of a manager where there can be two (spec 130 decision 8)" do
    let(:ada) { create(:user, name: "Ada") }
    let(:sam) { create(:user, name: "Sam") }

    def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

    # A request has the query cache on, and may have asked who is stranded before another process changed the roles.
    it "decides the delete on the roles as committed, past the query cache", :aggregate_failures, :backup, :committed do
      join_household(sam, of: ada)
      make_manager(sam)
      manager = described_class.find(ada.id)

      ActiveRecord::Base.cache do
        expect(manager.members_stranded_by_delete).to eq([])
        sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ sam.id ]) }

        expect(manager.destroy).to be(false)
      end
      expect(described_class.exists?(ada.id)).to be(true)
    end

    # The roles swap after the request loaded this user's own membership: its `role` there is the old one.
    it "judges the deleted user's own role as committed, not as the association read it", :aggregate_failures, :backup, :committed do
      join_household(sam, of: ada)
      make_manager(sam)
      Membership.where(user_id: ada.id).update_all(role: "member")
      person = described_class.find(ada.id)

      expect(person.membership.role).to eq("member")
      sqlite(instance_database) do |database|
        database.execute("UPDATE memberships SET role = 'manager' WHERE user_id = ?", [ ada.id ])
        database.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ sam.id ])
      end

      expect(person.destroy).to be(false)
      expect(described_class.exists?(ada.id)).to be(true)
    end

    %w[Ada Sam].each do |deleted|
      it "lets either of two managers be deleted, and not the one left alone: #{deleted} (AC-4.2)", :aggregate_failures do
        join_household(sam, of: ada)
        make_manager(sam)
        noor = join_household(create(:user, name: "Noor"), of: ada)
        manager, other = deleted == "Ada" ? [ ada, sam ] : [ sam, ada ]

        expect(Household::Roles.new(user: other).step_down!).to eq(:stepped_down)
        expect(described_class.find(manager.id).destroy).to be(false)
        expect(described_class.find(manager.id).members_stranded_by_delete).to contain_exactly(other, noor)

        make_manager(other)
        expect(described_class.find(manager.id).destroy).to be_destroyed
        expect_household_invariants!
      end
    end
  end

  describe "#members_stranded_by_delete (spec 120 decision 14)" do
    let(:ada) { create(:user, name: "Ada") }
    let(:sam) { create(:user, name: "Sam") }
    let(:noor) { create(:user, name: "Noor") }

    before do
      sam # made first, so that the order asked for is the memberships' and not the users' ids
      travel_to(Time.utc(2030, 1, 1)) { join_household(noor, of: ada) }
      travel_to(Time.utc(2030, 1, 2)) { join_household(sam, of: ada) }
    end

    it "gives the only manager's other members in membership order, and no one for a plain member", :aggregate_failures do
      expect(described_class.find(ada.id).members_stranded_by_delete).to eq([ noor, sam ])
      expect(described_class.find(sam.id).members_stranded_by_delete).to eq([])
      expect(create(:user).members_stranded_by_delete).to eq([])
    end

    it "is what refuses the manager's delete, which removes nothing", :aggregate_failures do
      manager = described_class.find(ada.id)

      expect { expect(manager.destroy).to be(false) }.not_to change { [ described_class.count, Account.count, Membership.count, Household.count ] }
      expect(manager.errors[:base]).to be_present
    end
  end
end
