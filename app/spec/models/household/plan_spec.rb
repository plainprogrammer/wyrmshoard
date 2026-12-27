require "rails_helper"

# Spec 162 decision 1: the registry. The figures, keys and names are the maintainer's ruling, so they are written here as
# literals and never read back from the registry.
RSpec.describe Household::Plan, type: :model do
  it "lists the five plans in order with their limits", :aggregate_failures do
    listed = described_class::ALL.map { [ it.key, it.name, it.limits.members, it.limits.entries, it.limits.ai_quota ] }

    expect(listed).to eq([
      [ "free", "Free", 1, 500, 0 ],
      [ "collector", "Collector", 1, nil, 0 ],
      [ "family", "Family", 6, nil, 0 ],
      [ "collector_plus", "Collector Plus", 1, nil, nil ],
      [ "family_plus", "Family Plus", 6, nil, nil ]
    ])
    expect(described_class::ALL).to be_frozen
    expect(described_class::UNLIMITED.to_h).to eq(members: nil, entries: nil, ai_quota: nil)
  end

  it "finds a plan by its exact key", :aggregate_failures do
    expect(described_class.find("family").key).to eq("family")
    [ "Family", " family", "", nil, [ "family" ] ].each { expect(described_class.find(it)).to be_nil, "found a plan for #{it.inspect}" }
  end
end
