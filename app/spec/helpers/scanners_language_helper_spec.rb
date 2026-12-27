require "rails_helper"

# Spec 163 decision 6: the sitting's language in the scanner's sentences.
RSpec.describe ScannersHelper, type: :helper do # rubocop:disable RSpec/SpecFilePathFormat -- the language's examples, kept apart from scanners_helper_spec.rb, which stays unchanged (AC-5.3)
  let(:conditions) { Catalog.collecting_for("mtg").conditions }
  let(:languages) { Scanner::Languages.of("mtg") }
  let(:place) { build_stubbed(:location, name: "Blue binder") }
  let(:japanese) { Scanner::Sitting.new(language: "ja", condition: "near_mint", location: place) }

  describe "#sitting_choices" do
    it "names the language between the condition and the place (AC-1.3)", :aggregate_failures do
      expect(helper.sitting_choices(japanese, conditions, languages)).to eq([ "Near mint", "Japanese", "in Blue binder" ])
      expect(helper.sitting_choices(Scanner::Sitting.new(language: "ja"), conditions, languages)).to eq([ "Japanese" ])
    end

    it "gives the code in capitals with no names to read" do
      expect(helper.sitting_choices(Scanner::Sitting.new(language: "ja"), conditions)).to eq([ "JA" ])
    end
  end

  describe "#sitting_title" do
    it "names the language after the condition (AC-1.3)" do
      expect(helper.sitting_title(japanese, [], conditions, languages)).to eq("This sitting: 0 cards, Near mint, Japanese, in Blue binder")
    end
  end

  describe "#scanner_added" do
    let(:printing) do
      entry = create(:catalog_entry, name: "Lightning Bolt", set: create(:catalog_set, code: "mom"), number: "123", language: "en")
      create(:mtg_printing, finishes: %w[nonfoil foil], entry:).entry
    end

    it "names no language for a printing in the sitting's, or with none set (AC-3.1, AC-5.1)", :aggregate_failures do
      expect(helper.scanner_added(printing, "foil", "en")).to eq("Added Lightning Bolt MOM · 123, foil")
      expect(helper.scanner_added(printing, "foil", nil)).to eq("Added Lightning Bolt MOM · 123, foil")
    end

    it "ends with the printing's language when it is not the sitting's (AC-3.2, AC-3.5)", :aggregate_failures do
      expect(helper.scanner_added(printing, "foil", "ja")).to eq("Added Lightning Bolt MOM · 123, foil, English")
      expect(helper.scanner_added(printing, nil, "ja")).to eq("Added Lightning Bolt MOM · 123, English")
    end
  end
end
