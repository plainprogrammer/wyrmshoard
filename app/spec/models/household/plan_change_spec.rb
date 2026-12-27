require "rails_helper"

# Spec 162 AC-1.6 and AC-1.7: the one write of a household's plan reads the household from the named user inside its own
# transaction, and lands only on the household its page was drawn for.
RSpec.describe "Setting a household's plan by a user", type: :model do
  let(:ada) { create(:user, name: "Ada") }

  def household = Membership.find_by!(user_id: ada.id).household

  def stored = Household.order(:id).pluck(:plan_key, :updated_at)

  it "stamps a household with 64 hex digits that are its own", :aggregate_failures do
    other = create(:user).membership.household

    expect(household.plan_stamp).to match(/\A\h{64}\z/)
    expect(Household.find(household.id).plan_stamp).to eq(household.plan_stamp)
    expect(household.plan_stamp).not_to eq(other.plan_stamp)
  end

  it "sets the plan of the household the user is in", :aggregate_failures do
    changed = Household.set_plan_of(ada, plan_key: "family", stamp: household.plan_stamp)

    expect([ changed, changed.errors.to_a, household.plan_key ]).to eq([ household, [], "family" ])
  end

  it "returns nil for a stale stamp", :aggregate_failures do
    stamp = create(:user).membership.household.plan_stamp
    ada

    before = stored
    expect(Household.set_plan_of(ada, plan_key: "family", stamp:)).to be_nil
    expect(stored).to eq(before)
  end

  it "returns nil for a user with no membership", :aggregate_failures do
    stamp = household.plan_stamp
    Membership.where(user_id: ada.id).delete_all

    expect(Household.set_plan_of(ada, plan_key: "family", stamp:)).to be_nil
    expect(Household.pluck(:plan_key)).to eq([ "free" ])
  end

  it "refuses a key the registry lacks, the stored one included", :aggregate_failures do
    household.update_column(:plan_key, "gold")
    before = stored

    changed = Household.set_plan_of(ada, plan_key: "gold", stamp: household.plan_stamp)

    expect(changed.errors[:plan_key]).to eq([ "Choose a plan." ])
    expect(stored).to eq(before)
  end

  # A request has the query cache on, and may have read the membership before the write does (spec 162 AC-1.7). The move
  # is written past Active Record, whose own write would clear the cache and prove nothing.
  it "sets nothing for a user moved since the membership was read", :aggregate_failures, :backup, :committed do
    olga = create(:user, name: "Olga")
    theirs = Membership.find_by!(user_id: olga.id).household_id
    stamp = household.plan_stamp

    ActiveRecord::Base.cache do
      expect(Membership.find_by(user_id: ada.id)).to be_present
      sqlite(instance_database) { it.execute("UPDATE memberships SET household_id = ? WHERE user_id = ?", [ theirs, ada.id ]) }

      expect(Household.set_plan_of(ada, plan_key: "family", stamp:)).to be_nil
    end
    expect(Household.pluck(:plan_key)).to eq([ "free", "free" ])
  end
end
