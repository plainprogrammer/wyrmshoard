require "rails_helper"

# Spec 162 Story 2 and AC-3.4: what a household answers about its plan and limits, in each mode.
RSpec.describe "A household's plan and limits", type: :model do
  let(:household) { create(:household) }

  # A key no save would accept: written past the validation, as a later version or an edit of the database would leave it.
  def store(key) = household.update_column(:plan_key, key)

  it "answers the stored plan's limits when hosted", :aggregate_failures, :hosted do
    expect([ household.plan_key, household.limits.members, household.limits.entries ]).to eq([ "free", 1, 500 ])

    household.update!(plan_key: "family")

    expect([ household.plan.key, household.limits.members, household.limits.entries ]).to eq([ "family", 6, nil ])
  end

  it "is on no plan and unlimited when not hosted", :aggregate_failures, hosted: false do
    %w[free family gold].each do |key|
      store(key)

      expect([ household.plan, household.limits ]).to eq([ nil, Household::Plan::UNLIMITED ])
    end
  end

  it "treats an unknown key as no plan", :aggregate_failures, :hosted do
    store("gold")

    expect([ household.plan, household.limits ]).to eq([ nil, Household::Plan::UNLIMITED ])
  end

  it "lets a household with an unknown key be renamed", :aggregate_failures, :hosted do
    store("gold")

    expect(household.update(name: "New")).to be(true)
    expect(Household.find(household.id)).to have_attributes(name: "New", plan_key: "gold")
  end

  it "refuses a change to a key the registry lacks", :aggregate_failures do
    expect(household.update(plan_key: "gold")).to be(false)
    expect(household.update(plan_key: nil)).to be(false)
    expect(Household.find(household.id).plan_key).to eq("free")
  end

  it "reads plan and limits with no query and no request", :hosted do
    loaded = Household.find(household.id)

    expect(count_queries { [ loaded.plan, loaded.limits ] }).to eq(0) # WebMock fails the example on any request
  end

  it "keeps the stored key across a switch of the mode", :aggregate_failures do
    household.update!(plan_key: "family")
    family = Household::Plan.find("family").limits
    stored = Household.where(id: household.id).pick(:plan_key, :updated_at)

    [ [ true, family ], [ false, Household::Plan::UNLIMITED ], [ true, family ] ].each do |hosted, limits|
      allow(Hosted).to receive(:on?).and_return(hosted)

      expect(household.limits).to eq(limits)
    end
    expect(Household.where(id: household.id).pick(:plan_key, :updated_at)).to eq(stored)
  end
end
