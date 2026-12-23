require "rails_helper"

# Spec 101 decision 4: a page that shows a price in a currency the account doesn't use says which one, by name.
RSpec.describe WyrmsHoard::Currency do
  describe "::NAMES" do
    it "has a non-blank name for exactly the codes of SYMBOLS", :aggregate_failures do
      expect(described_class::NAMES.keys).to match_array(described_class::SYMBOLS.keys)
      expect(described_class::NAMES.values).to all(be_a(String).and(satisfy { |name| !name.strip.empty? }))
    end

    it "is frozen" do
      expect(described_class::NAMES).to be_frozen
    end

    it "names every currency a registered price source declares a series in", :aggregate_failures do
      declared = Prices.sources.keys.flat_map { |key| Prices.source_class(key).series.map(&:currency) }.uniq

      expect(declared).not_to be_empty
      expect(declared - described_class::NAMES.keys).to be_empty
    end

    it "names the codes a market price is shown in", :aggregate_failures do
      expect(described_class::NAMES.values_at("USD", "EUR", "GBP")).to eq([ "US dollars", "euros", "pounds sterling" ])
    end
  end
end
