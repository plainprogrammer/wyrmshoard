require "rails_helper"

# Spec 173 FR-2: what build mode asks a collectible's vocabulary for, and the core's nil answer without it.
RSpec.describe Catalog::DeckBuild, type: :model do
  def register(type, vocabulary)
    stub_const("BuildVocabulary#{type.capitalize}", vocabulary)
    Catalog.collecting[type] = "BuildVocabulary#{type.capitalize}"
  end

  after { %w[answering silent].each { Catalog.collecting.delete(it) } }

  describe ".answer" do
    it "answers nil for an unregistered type" do
      expect(described_class.answer("none", "x", {})).to be_nil
    end

    it "gives the vocabulary's answer, handing it the format key and the zone counts", :aggregate_failures do
      given = nil
      answer = described_class::Answer.new(counted: "a", targets: [ described_class::Target.new(zone_key: "a", count: 3, bound: :exact) ])
      register("answering", Module.new { define_singleton_method(:deck_build) { |*args| given = args; answer } })

      expect(described_class.answer("answering", "x", { "a" => 1 })).to eq(answer)
      expect(given).to eq([ "x", { "a" => 1 } ])
    end

    it "answers nil for a vocabulary without deck_build" do
      register("silent", Module.new)

      expect(described_class.answer("silent", "x", {})).to be_nil
    end
  end
end
