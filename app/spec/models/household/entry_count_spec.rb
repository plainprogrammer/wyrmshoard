require "rails_helper"

# Spec 174 Terms and FR-1: a household's count of its different printings.
RSpec.describe Household::EntryCount, type: :model do
  def printing = create(:mtg_printing).entry

  def add(account, entry, **) = Lot.add!(account:, entry:, finish: "nonfoil", **)

  describe "the live count" do
    let(:members) { household_of_two }
    let(:owner) { members.first }
    let(:member) { members.last }
    let(:shared) { household_collection_of(owner) }
    let(:household_id) { owner.account.reload.household_id }

    it "counts distinct printings across every account of the household", :aggregate_failures do
      held, other, lent, wished, proxied = Array.new(5) { printing }
      add(owner.account, held, quantity: 7)
      add(owner.account, held, finish: "foil")
      add(member.account, held)
      add(shared, held)
      add(member.account, other)
      create(:wish, account: owner.account, entry: wished)
      create(:deck_proxy, account: member.account, zone: create(:deck, account: member.account).zone("main"), entry: proxied)
      expect(described_class.live(household_id)).to eq(2)

      lot = add(shared, lent, quantity: 2)
      zone = create(:deck, account: member.account, name: "Borrowing Deck").zone("main")
      expect(described_class.live(household_id)).to eq(3)

      Loan::Borrowing.new(household: shared, borrower: member, zone:, picks: [ [ lot, 1 ] ]).call!
      expect([ shared.lots.borrowed.count, described_class.live(household_id) ]).to eq([ 1, 3 ])
    end

    it "says whether a printing is held", :aggregate_failures do
      held, wished, proxied, strangers = Array.new(4) { printing }
      add(member.account, held)
      create(:wish, account: owner.account, entry: wished)
      create(:deck_proxy, account: member.account, zone: create(:deck, account: member.account).zone("main"), entry: proxied)
      add(create(:user).account, strangers)

      expect([ held, wished, proxied, strangers ].map { described_class.holds?(household_id, it.id) }).to eq([ true, false, false, false ])
    end
  end

  describe "the stored count", :hosted do
    let(:user) { create(:user) }
    let(:account) { user.account }
    let(:id) { account.household_id }

    def stored(household = id) = Household.where(id: household).pick(:entry_count)

    def keep(count, household = id) = Household.where(id: household).update_all(entry_count: count)

    def stamp = Household.where(id:).pick(:updated_at)

    it "counts and stores on first read, only while nothing is stored", :aggregate_failures do
      fill_printings(account, 3)

      expect { expect(described_class.standing(id)).to have_attributes(count: 3, plan_name: "Free") }.not_to change { stamp }
      expect([ stored, described_class.standing(id).limits.entries ]).to eq([ 3, 500 ])

      keep(9)
      expect(write_statements_to("households") { expect(described_class.standing(id).count).to eq(9) }).to be_empty
    end

    it "leaves a count stored between its read and its own store", :aggregate_failures do
      fill_printings(account, 3)
      meanwhile = lambda do |*, payload|
        keep(9) if payload[:sql].start_with?('SELECT "households"."plan_key", "households"."entry_count"')
      end

      standing = ActiveSupport::Notifications.subscribed(meanwhile, "sql.active_record") { described_class.standing(id) }

      expect([ standing.count, stored ]).to eq([ 9, 9 ])
    end

    it "gives no standing to a plan without a limit or a household that is gone, and writes nothing", :aggregate_failures do
      fill_printings(account, 3)
      Household.where(id:).update_all(plan_key: "family")

      expect(write_statements_to("households") { expect([ described_class.standing(id), described_class.standing(0) ]).to eq([ nil, nil ]) })
        .to be_empty
    end

    it "stores a changed count in one statement that counts and writes, and leaves updated_at", :aggregate_failures do
      fill_printings(account, 3)
      keep(9)

      statements = nil
      expect { statements = write_statements_to("households") { described_class.refresh!(id) } }.not_to change { stamp }
      expect([ statements.size, stored ]).to eq([ 1, 3 ])
      expect(statements.first).to include("COUNT(DISTINCT")
    end

    it "writes nothing when the count is unchanged", :aggregate_failures do
      fill_printings(account, 3)
      described_class.refresh!(id)

      expect(write_statements_to("households") { described_class.refresh!(id) }).to be_empty
      expect(stored).to eq(3)
    end

    it "forgets the count of an unlimited household after its write", :aggregate_failures do
      keep(5)
      %w[family no-such-plan].each do |key|
        keep(5)
        Household.where(id:).update_all(plan_key: key)
        described_class.refresh!(id)
        expect(stored).to be_nil, "kept on #{key}"
      end
      expect(write_statements_to("households") { described_class.refresh!(id) }).to be_empty
    end

    it "skips the store on a busy database, logs it and gives the live count", :aggregate_failures do
      fill_printings(account, 3)
      allow(described_class).to receive(:write).and_raise(ActiveRecord::StatementTimeout)
      allow(Rails.logger).to receive(:warn)

      expect(described_class.standing(id).count).to eq(3)
      expect { described_class.refresh!(id) }.not_to raise_error
      expect { described_class.forget!(id) }.not_to raise_error
      expect(Rails.logger).to have_received(:warn).at_least(:twice)
      expect(stored).to be_nil
    end
  end

  describe "who forgets it" do
    let(:owner) { create(:user) }
    let(:joiner) { create(:user, name: "Sam") }

    def stored(user) = Household.where(id: Account.where(id: user.account_id).select(:household_id)).pick(:entry_count)

    def keep_counts(*users)
      users.each { |user| Household.where(id: Account.where(id: user.account_id).select(:household_id)).update_all(entry_count: 7) }
    end

    # The updates of the stored count the block runs.
    def count_updates
      statements = []
      recorder = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\AUPDATE\b.*\bentry_count\b/) }
      ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { yield }
      statements
    end

    context "when hosted", :hosted do
      it "forgets the count of the household joined", :aggregate_failures do
        keep_counts(owner, joiner)
        join_household(joiner, of: owner)

        expect(stored(owner)).to be_nil
      end

      it "forgets the counts on a leave and on a removal", :aggregate_failures do
        join_household(joiner, of: owner)
        keep_counts(owner)
        expect(Household::Leaving.new(user: joiner).leave!).to eq(:left)
        expect([ stored(owner), stored(joiner) ]).to eq([ nil, nil ])

        join_household(joiner, of: owner)
        keep_counts(owner)
        Household::Leaving.new(user: owner).remove!(joiner.id)
        expect([ stored(owner), stored(joiner) ]).to eq([ nil, nil ])
      end

      it "forgets the count of a household a user is deleted from", :aggregate_failures do
        join_household(joiner, of: owner)
        keep_counts(owner)

        User.find(joiner.id).destroy!

        expect(stored(owner)).to be_nil
      end
    end

    it "is left alone with hosted mode off, on a join, a leave, a removal and a deletion", :aggregate_failures, hosted: false do
      statements = count_updates do
        join_household(joiner, of: owner)
        Household::Leaving.new(user: joiner).leave!
        join_household(joiner, of: owner)
        Household::Leaving.new(user: owner).remove!(joiner.id)
        join_household(joiner, of: owner)
        User.find(joiner.id).destroy!
        described_class.forget!(owner.account.household_id)
      end

      expect(statements).to be_empty
    end
  end
end
