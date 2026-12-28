require "rails_helper"

# Spec 173 FR-2: Magic's counted zone and targets for build mode.
RSpec.describe MTG::DeckBuild, type: :model do
  def targets(format_key, zone_counts = {}) = described_class.for(format_key, zone_counts).targets.map { [ it.zone_key, it.count, it.bound ] }

  describe ".for" do
    it "counts main against 99 with one commander" do
      expect(targets("commander", { "commander" => 1, "main" => 62 })).to eq([ [ "main", 99, :exact ], [ "commander", 1, :exact ] ])
    end

    it "gives 99 with none, and a commander line of 1" do
      expect(targets("commander")).to eq([ [ "main", 99, :exact ], [ "commander", 1, :exact ] ])
    end

    it "gives 98 and no commander target with two" do
      expect(targets("commander", { "commander" => 2 })).to eq([ [ "main", 98, :exact ], [ "commander", nil, :exact ] ])
    end

    it "stops main's target at 0 past 100 commanders" do
      expect(targets("commander", { "commander" => 101 }).first).to eq([ "main", 0, :exact ])
    end

    it "gives a minimum of 60 and a sideboard maximum of 15 for each constructed format", :aggregate_failures do
      %w[standard pioneer modern legacy vintage pauper].each do |key|
        expect(targets(key, { "main" => 64 })).to eq([ [ "main", 60, :min ], [ "sideboard", 15, :max ] ])
      end
    end

    it "gives no target for casual or an unknown key, and counts main whatever the format", :aggregate_failures do
      expect([ targets("casual"), targets("retired") ]).to eq([ [], [] ])
      expect(%w[commander modern casual retired].map { described_class.for(it, {}).counted }).to all(eq("main"))
    end
  end

  it "is what the core seam returns for a Magic deck" do
    expect(Catalog::DeckBuild.answer("mtg", "commander", { "commander" => 1 })).to eq(described_class.for("commander", { "commander" => 1 }))
  end
end
