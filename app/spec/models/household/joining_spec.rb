require "rails_helper"

# Spec 120 decisions 7 to 10: the one write that moves a person into another household.
RSpec.describe Household::Joining, type: :model do
  let(:host) { create(:user) }
  let(:joiner) { create(:user) }

  # Every row of every table of the primary database, so that "nothing is written" reads them all.
  def rows
    connection = ActiveRecord::Base.connection
    connection.tables.grep_v(/\Acatalog_names_fts/).sort.to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY 1").to_a ]
    end
  end

  def joining(code, user: joiner) = described_class.new(user:, code:)

  # Both steps' answers for one code, neither of which may write.
  def expect_refusal(answer, code, user: joiner)
    before = rows
    attempt = joining(code, user:)
    expect([ attempt.check, attempt.join!, attempt.household ]).to eq([ answer, answer, nil ]), "#{code.inspect}, #{user.name}"
    expect(rows).to eq(before)
  end

  describe "#join!" do
    it "moves a person who is alone into the inviting household (AC-2.2)", :aggregate_failures do
      freeze_time
      old = joiner.membership.household
      attempt = joining(invitation_code_for(host))

      expect(attempt.join!).to eq(:joined)

      inviting = host.membership.household
      expect(attempt.household).to eq(inviting)
      expect(joiner.membership).to have_attributes(household: inviting, role: "member", created_at: Time.current)
      expect(joiner.account.household).to eq(inviting)
      expect(Account.find(joiner.account_id).household).to eq(inviting)
      expect(Household.exists?(old.id)).to be(false)
      expect(Household::Invitation.count).to eq(0)
      expect_household_invariants!
    end

    # A collection with a row of each kind a collector has: lots, places, a deck with a proxy, a wish, a scanner sitting,
    # a session and a currency of their own.
    def fill_collection(account)
      account.update!(currency: "EUR")
      entry = create(:mtg_printing).entry
      create(:lot, account:, entry:, location: create(:location, account:))
      deck = create(:deck, account:)
      create(:deck_proxy, account:, zone: deck.zone("main"), entry:)
      create(:wish, account:, entry:)
      Scanner::Sitting.add!(account:, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
      account.user.sessions.create!
    end

    def export_of(account, at:) = CollectionExport.new(account: Account.find(account.id), at:).to_h

    it "changes only the account's household and update time (spec 120 AC-2.3)", :aggregate_failures do
      account = joiner.account
      fill_collection(account)
      code = invitation_code_for(host)
      at = Time.current
      exported, before = export_of(account, at:), rows
      travel 1.hour

      expect(joining(code).join!).to eq(:joined)

      after = rows
      expect(after.keys.reject { before[it] == after[it] }).to contain_exactly("accounts", "household_invitations", "households", "memberships")
      # One account is new, the household collection (spec 123 decision 1); of the others only the joiner's changed.
      made = after["accounts"].reject { |now| before["accounts"].any? { it["id"] == now["id"] } }
      expect(made.map { it["kind"] }).to eq([ "shared" ])
      changed = before["accounts"].zip(after["accounts"] - made).reject { |was, now| was == now }
      expect(changed.map { |was, now| [ was["id"], was.keys.reject { was[it] == now[it] } ] }).to eq([ [ account.id, %w[updated_at household_id] ] ])
      expect(export_of(account, at:)).to eq(exported)
    end

    it "leaves everything as it was when a step fails (AC-2.9)", :aggregate_failures do
      code = invitation_code_for(host)
      old = joiner.membership.household

      # After the membership is replaced: the account can't be saved.
      joiner.account.update_column(:currency, "XXX")
      before = rows
      expect { joining(code).join! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(rows).to eq(before)
      expect(joiner.membership.household).to eq(old)

      # After the account is moved: the old household still holds an account, so it refuses to go.
      joiner.account.update_column(:currency, "USD")
      create(:account, household: old)
      before = rows
      expect { joining(code).join! }.to raise_error(ActiveRecord::RecordNotDestroyed)
      expect(rows).to eq(before)
    end

    it "lets one of two joiners use a code (AC-2.8)", :aggregate_failures do
      code = invitation_code_for(host)
      first, second = joining(code), joining(code, user: create(:user))
      expect([ first.check, second.check ]).to eq(%i[ready ready])

      expect([ first.join!, second.join! ]).to eq(%i[joined invalid])
      expect(host.membership.household.memberships.count).to eq(2)
      expect_household_invariants!
    end

    it "answers a mutual join as no longer alone (AC-2.8)", :aggregate_failures do
      first = joining(invitation_code_for(host))
      second = joining(invitation_code_for(joiner), user: host)
      expect([ first.check, second.check ]).to eq(%i[ready ready])

      expect(first.join!).to eq(:joined)
      before = rows
      expect(second.join!).to eq(:not_alone)
      expect(rows).to eq(before)
      expect(Household::Invitation.count).to eq(0) # the joiner's own went with their old household
      expect_household_invariants!
    end

    it "refuses a joiner who gained a member after the check (AC-2.7)", :aggregate_failures do
      attempt = joining(invitation_code_for(host))
      expect(attempt.check).to eq(:ready)
      join_household(create(:user), of: joiner)
      before = rows

      expect(attempt.join!).to eq(:not_alone)
      expect(attempt.household).to be_nil
      expect(rows).to eq(before)
    end

    # A request has the query cache on: a member added by another process after the first read must still be seen.
    it "reads past the query cache", :aggregate_failures, :backup, :committed do
      attempt = joining(invitation_code_for(host))
      other = create(:user)
      household_id = joiner.membership.household_id

      ActiveRecord::Base.cache do
        expect(attempt.check).to eq(:ready)
        sqlite(instance_database) do |database|
          database.execute("UPDATE memberships SET household_id = ?, role = 'member' WHERE user_id = ?", [ household_id, other.id ])
        end

        expect(attempt.join!).to eq(:not_alone)
      end
      expect(Membership.find_by!(user: joiner).household_id).to eq(household_id)
    end
  end

  describe "the household collection (spec 123)" do
    def shared_accounts_of(user) = Account.shared.where(household_id: Membership.find_by!(user:).household_id)

    # The household collection of a household back to one person: +user+'s, whose other member was deleted.
    def emptied_household_of(user)
      join_household(other = create(:user), of: user)
      other.destroy!
      household_collection_of(user)
    end

    # What a member can have open in a collection, whose stored file has to go with it.
    def working_state_in(account)
      entry = create(:mtg_printing).entry
      Scanner::Sitting.add!(account:, user: joiner, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
      NumberEntry.add!(account:, user: joiner, entry:, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
      Lot.where(account:).delete_all # the sitting's and the list's copies, gone, so the collection holds nothing
      ImportUpload.store!(account:, user: joiner, bytes: "{}", plan: ImportHelpers::FakePlan.new("fingerprint"))
    end

    it "makes one household collection, once (AC-1.1)", :aggregate_failures do
      allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR"))
      expect(Account.shared).to be_empty

      join_household(joiner, of: host)

      shared = shared_accounts_of(host).sole
      expect(shared).to have_attributes(user: nil, currency: "EUR")
      expect([ shared.lots, shared.locations, shared.decks, shared.wishes ]).to all(be_empty)

      join_household(create(:user), of: host)

      expect(shared_accounts_of(host).pluck(:id)).to eq([ shared.id ])
      expect(Account.shared.count).to eq(1)
      expect_household_invariants!
    end

    it "resets the choice of every member's sessions when it makes the collection (spec 123 decision 2)", :aggregate_failures do
      sessions = [ host, joiner ].map { it.sessions.create!(shared_collection: true) }

      join_household(joiner, of: host)

      expect(sessions.map { it.reload.shared_collection }).to eq([ false, false ])
    end

    it "resets a joiner when the inviting household already has a collection (AC-2.6)", :aggregate_failures do
      emptied_household_of(joiner)
      join_household(create(:user), of: host)
      session = joiner.sessions.create!(shared_collection: true)
      hosts = host.sessions.create!(shared_collection: true)

      join_household(joiner, of: host)

      expect(session.reload.shared_collection).to be(false)
      expect(hosts.reload.shared_collection).to be(true) # their choice still means the collection it was made for
    end

    it "reads the joining request's session and working collection again", :aggregate_failures do
      emptied_household_of(joiner)
      Current.session = joiner.sessions.create!(shared_collection: true)
      expect(Current.account).to be_shared

      join_household(joiner, of: host)

      expect(Current.session.shared_collection).to be(false)
      expect(Current.account).to eq(joiner.account)
    end

    it "lets an empty household collection go with the household a join removes (AC-6.3)", :aggregate_failures do
      shared = emptied_household_of(joiner)
      old = shared.household
      upload = working_state_in(shared)
      blob = upload.file.blob

      join_household(joiner, of: host)

      expect([ Account.exists?(shared.id), Household.exists?(old.id) ]).to eq([ false, false ])
      [ Scanner::Sitting, NumberEntry, ImportUpload ].each { expect(it.where(account_id: shared.id)).to be_empty, it.name }
      expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
      expect(blob.service.exist?(blob.key)).to be(false)
      expect_household_invariants!
    end

    it "refuses when the household collection holds something, before the code is read (AC-6.2)", :aggregate_failures do
      shared = emptied_household_of(joiner)
      create(:lot, account: shared, quantity: 312)
      live = invitation_code_for(host)

      [ live, "ZZZZZZZZ", "" ].each { expect_refusal(:not_empty, it) }
      expect(Household::Invitation.find_live(live)).to be_present

      read = []
      attempt = joining(live)
      ActiveSupport::Notifications.subscribed(->(*, payload) { read << payload[:sql] if payload[:sql].include?("invitation_code") }, "sql.active_record") do
        attempt.check
        attempt.join!
      end
      expect(read).to be_empty
      expect(attempt.holdings).to eq(copies: 312, decks: 0, places: 0, wishes: 0)
    end

    { "a place" => :location, "a deck" => :deck, "a wish" => :wish }.each do |holding, factory|
      it "refuses over #{holding} alone (AC-6.2)" do
        create(factory, account: emptied_household_of(joiner))

        expect_refusal(:not_empty, invitation_code_for(host))
      end
    end

    it "says a person with other members is not alone before it looks at the collection" do
      join_household(create(:user), of: joiner)
      create(:wish, account: household_collection_of(joiner))

      expect_refusal(:not_alone, invitation_code_for(host))
    end

    it "refuses inside the write what was added between the two steps (AC-6.2)", :aggregate_failures do
      shared = emptied_household_of(joiner)
      attempt = joining(invitation_code_for(host))
      expect(attempt.check).to eq(:ready)
      create(:lot, account: shared)
      before = rows

      expect(attempt.join!).to eq(:not_empty)
      expect(attempt.household).to be_nil
      expect(attempt.holdings).to include(copies: 1)
      expect(rows).to eq(before)
    end
  end

  describe "what both steps refuse" do
    it "refuses a joiner whose household has another member, whatever the code (AC-2.7)", :aggregate_failures do
      member = join_household(create(:user), of: joiner)
      live = invitation_code_for(host)
      own = invitation_code_for(joiner)

      [ joiner, member ].product([ live, "ZZZZZZZZ", own ]).each { |user, code| expect_refusal(:not_alone, code, user:) }
    end

    it "answers invalid for a code that is blank, unknown, expired, withdrawn or used (AC-2.5)", :aggregate_failures do
      expired = create(:household_invitation, expires_at: 1.second.ago).invitation_code
      withdrawn = invitation_code_for(host)
      Household::Invitation.find_live(withdrawn).destroy!
      used = invitation_code_for(host)
      expect(joining(used, user: create(:user)).join!).to eq(:joined)

      [ nil, "", "ZZZZZZZZ", expired, withdrawn, used ].each { expect_refusal(:invalid, it) }
    end

    it "answers own_household for the joiner's own code, which stays (AC-2.6)", :aggregate_failures do
      own = invitation_code_for(joiner)

      expect_refusal(:own_household, own)
      expect(Household::Invitation.find_live(own)).to be_present
    end
  end

  describe ".open_to?" do
    it "is true only for a person who is alone", :aggregate_failures do
      expect(described_class.open_to?(joiner)).to be(true)
      member = join_household(create(:user), of: joiner)
      expect([ described_class.open_to?(joiner), described_class.open_to?(member) ]).to eq([ false, false ])
    end
  end

  describe "the plan's member limit (spec 174 FR-4, which supersedes spec 120 AC-2.13 in hosted mode)" do
    def members = host.membership.household.memberships.count

    it "takes an eighth member with hosted mode off (AC-6.2)", :aggregate_failures, hosted: false do
      6.times { join_household(create(:user), of: host) }
      expect(members).to eq(7)

      join_household(create(:user), of: host)
      expect(members).to eq(8)
      expect_household_invariants!
    end

    it "refuses both steps into a household that has its plan's members (AC-4.2)", :aggregate_failures, :hosted do
      host.membership.household.update!(plan_key: "family")
      5.times { join_household(create(:user), of: host) }
      code = invitation_code_for(host)

      expect_refusal(:full, code)
      expect(members).to eq(6)
      expect(Household::Invitation.find_live(code)).to be_present
      expect_household_invariants!
    end

    it "takes the last member the plan allows", :aggregate_failures, :hosted do
      host.membership.household.update!(plan_key: "family")
      4.times { join_household(create(:user), of: host) }

      expect(joining(invitation_code_for(host)).join!).to eq(:joined)
      expect(members).to eq(6)
    end

    it "says a code is the joiner's own before it says full (decision 11)", :hosted do
      expect_refusal(:own_household, invitation_code_for(joiner))
    end

    # The plan is set smaller by another process after the check, with the query cache on as a request has it.
    it "judges a full household inside the write, past the query cache", :aggregate_failures, :backup, :committed, :hosted do
      household_id = host.membership.household_id
      Household.where(id: household_id).update_all(plan_key: "family")
      attempt = joining(invitation_code_for(host))

      ActiveRecord::Base.cache do
        expect(attempt.check).to eq(:ready)
        sqlite(instance_database) { it.execute("UPDATE households SET plan_key = 'free' WHERE id = ?", [ household_id ]) }

        expect(attempt.join!).to eq(:full)
      end
      expect(Membership.find_by!(user: joiner).household_id).not_to eq(household_id)
    end
  end
end
