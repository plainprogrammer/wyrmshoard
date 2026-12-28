require "rails_helper"

# Accounts nobody confirmed are deleted (spec 175 decision 10, AC-6.1 to AC-6.4).
RSpec.describe EmailConfirmation::Sweep, :hosted, :password_reset, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:now) { Time.zone.local(2026, 12, 27, 4, 40) }

  around { |example| travel_to(now) { example.run } }

  def waiting(made = 8.days.ago, factory: :user) = create(factory, :unconfirmed, unconfirmed_since: made)

  # What the user holds nothing of until one of these (spec 175 Terms).
  holdings = {
    "a copy" => ->(user) { create(:lot, account: user.account) },
    "a wish" => ->(user) { create(:wish, account: user.account) },
    "a place" => ->(user) { create(:location, account: user.account) },
    "a deck with no cards" => ->(user) { create(:deck, account: user.account) },
    "a deck being built" => lambda { |user|
      Deck::BuildSitting.start!(account: user.account, user:, deck: create(:deck, account: user.account))
    },
    "a deck proxy" => ->(user) { create(:deck_proxy, zone: create(:deck, account: user.account).zone("main")) },
    "a stored import upload" => lambda { |user|
      ImportUpload.store!(account: user.account, bytes: "{}", plan: ImportHelpers::FakePlan.new("fp"))
    },
    "a scanner sitting" => ->(user) { Scanner::Sitting.create!(account: user.account) },
    "a number-entry list" => ->(user) { NumberEntry.create!(account: user.account) },
    "something in the household collection" => ->(user) { create(:wish, account: user.membership.household.ensure_shared_account!) },
    "a stored import upload in the household collection" => lambda { |user|
      ImportUpload.store!(account: user.membership.household.ensure_shared_account!, user:, bytes: "{}",
        plan: ImportHelpers::FakePlan.new("fp"))
    }
  }

  describe ".call" do
    it "deletes a waiting account older than 7 days, and frees its address", :aggregate_failures do
      user = waiting
      account, household = user.account, user.membership.household

      expect(described_class.call).to eq(1)

      expect([ User.exists?(user.id), Account.exists?(account.id), Household.exists?(household.id) ]).to eq([ false, false, false ])
      expect(build(:user, email_address: user.email_address)).to be_valid
    end

    it "deletes one whose household was recounted, and the stored count with it", :aggregate_failures do
      household = waiting.membership.household
      Household::EntryCount.recount_all!

      expect { expect(described_class.call).to eq(1) }.to change { Household.where(id: household.id).pluck(:entry_count) }
        .from([ 0 ]).to([])
    end

    it "deletes one made exactly 7 days ago and keeps one a minute younger", :aggregate_failures do
      old = waiting(7.days.ago)
      young = waiting(7.days.ago + 1.minute)

      expect(described_class.call).to eq(1)
      expect(User.where(id: [ old.id, young.id ])).to contain_exactly(young)
    end

    it "keeps a confirmed user of any age" do
      user = create(:user, created_at: 1.year.ago)

      expect { described_class.call }.not_to change { User.exists?(user.id) }.from(true)
    end

    it "deletes a waiting account whose household collection holds nothing", :aggregate_failures do
      user = waiting
      shared = user.membership.household.ensure_shared_account!

      expect(described_class.call).to eq(1)
      expect(Account.exists?(shared.id)).to be(false)
    end

    it "deletes nothing with hosted mode off", :aggregate_failures, hosted: false do
      waiting

      expect { expect(described_class.call).to eq(0) }.not_to change(User, :count)
    end

    it "deletes nothing when hosted without mail", :aggregate_failures do
      waiting
      Rails.configuration.x.mail_delivery = false # the :password_reset tag restores it

      expect { expect(described_class.call).to eq(0) }.not_to change(User, :count)
    end

    holdings.each do |what, give|
      it "keeps an account that holds #{what}", :aggregate_failures do
        user = waiting
        instance_exec(user, &give)

        expect(described_class.call).to eq(0)
        expect(User.exists?(user.id)).to be(true)
      end
    end

    it "keeps an account that shares a household" do
      user = waiting
      join_household(create(:user), of: user)

      expect { described_class.call }.not_to change { User.exists?(user.id) }.from(true)
    end

    it "keeps an admin" do
      user = waiting(factory: :admin)

      expect { described_class.call }.not_to change { User.exists?(user.id) }.from(true)
    end

    {
      "confirmed" => ->(user) { user.confirm! },
      "given a wish" => ->(user) { create(:wish, account: user.account) }
    }.each do |what, change|
      it "keeps a user #{what} after it was listed", :aggregate_failures do
        user = waiting
        instance_exec(user, &change)
        allow(described_class).to receive(:listed).and_return(User.where(id: user.id))

        expect(described_class.call).to eq(0)
        expect(User.exists?(user.id)).to be(true)
      end
    end

    # The delete is stubbed on the object the sweep reads for itself, since no real row refuses one it has checked.
    def refuse_the_delete_of(user, &refusal)
      allow(User).to receive(:find_by).and_wrap_original do |find, *arguments|
        find.call(*arguments).tap { |found| refusal.call(allow(found).to(receive(:destroy))) if found&.id == user.id }
      end
    end

    {
      "raises a foreign key error" => [ ->(stub) { stub.and_raise(ActiveRecord::InvalidForeignKey, "refused") }, "ActiveRecord::InvalidForeignKey" ],
      "returns false" => [ ->(stub) { stub.and_return(false) }, "ActiveRecord::RecordNotDestroyed" ]
    }.each do |how, (refusal, error_class)|
      it "skips a delete that #{how}, logs it and goes on", :aggregate_failures do
        refused, other = waiting, waiting
        refuse_the_delete_of(refused, &refusal)
        allow(Rails.logger).to receive(:warn)

        expect(described_class.call).to eq(1)

        expect(User.where(id: [ refused.id, other.id ])).to contain_exactly(refused)
        expect(Rails.logger).to have_received(:warn).with("unconfirmed account not deleted: user #{refused.id}, #{error_class}")
      end
    end

    it "does nothing the second time", :aggregate_failures do
      waiting
      described_class.call

      expect { expect(described_class.call).to eq(0) }.not_to change(User, :count)
    end
  end
end
