require "rails_helper"

# Spec 101 decisions 3 and 5, AC-6.5: what this source says its series are, and the language it prices others through.
RSpec.describe MTG::Scryfall::PriceQuotes, type: :model do
  describe ".series_label" do
    it "labels each of the six declared series with a non-blank String", :aggregate_failures do
      expect(described_class.series.size).to eq(6)
      described_class.series.each do |series|
        label = described_class.series_label(series)

        expect(label).to be_a(String)
        expect(label.strip).not_to be_empty
      end
    end

    it "says TCGplayer's market price for a USD series and Cardmarket's price for a EUR one", :aggregate_failures do
      described_class.series.each do |series|
        expected = series.currency == "USD" ? "TCGplayer market price" : "Cardmarket price"

        expect(described_class.series_label(series)).to eq(expected)
      end
    end

    it "refuses a series it doesn't declare", :aggregate_failures do
      expect { described_class.series_label(Prices::Sources::Series.new(finish: "nonfoil", currency: "USD", kind: "low")) }.to raise_error(ArgumentError)
      expect { described_class.series_label(Prices::Sources::Series.new(finish: "nonfoil", currency: "GBP", kind: "market")) }.to raise_error(ArgumentError)
    end
  end

  describe ".reference_language" do
    it "is English" do
      expect(described_class.reference_language).to eq(Prices::Sources::Language.new(code: "en", name: "English"))
    end
  end

  it "still meets the contract" do
    expect(Prices::Sources.verify!(described_class)).to eq(described_class)
  end
end
