require "rails_helper"

# Spec 163: the scanner's language names, and the one table of the codes printed on a collector line.
RSpec.describe MTG::Collecting, type: :model do
  describe ".languages" do
    it "names every code its catalog source accepts, English first", :aggregate_failures do
      expect(described_class.languages.keys).to eq(MTG::Scryfall::Source::LANGUAGES)
      expect(described_class.languages.values_at("ja", "zhs", "ph")).to eq([ [ "Japanese", "ja" ], [ "Simplified Chinese", "zh-Hans" ], [ "Phyrexian", nil ] ])
    end
  end

  it "maps each code printed on a collector line to the catalog's, in the one table the parser reads", :aggregate_failures do
    expect(described_class::PRINTED_LANGUAGES).to eq("EN" => "en", "JP" => "ja", "DE" => "de", "FR" => "fr", "IT" => "it",
      "ES" => "es", "PT" => "pt", "RU" => "ru", "KO" => "ko", "CS" => "zhs", "CT" => "zht")
    expect(MTG::CollectorLine::LANGUAGES).to equal(described_class::PRINTED_LANGUAGES)
  end
end
