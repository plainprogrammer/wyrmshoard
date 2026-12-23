require "rails_helper"

# Spec 101 decisions 3, 4 and 7: how a reading and a note are written. A helper builds text from prepared values and
# runs no statement, so these examples build the values by hand.
RSpec.describe MarketPriceHelper, type: :helper do
  def reading(**overrides)
    Prices::Reading.new(cents: 142, currency: "USD", asked_currency: "USD", label: "Series label", source_name: "A source", source_url: "https://prices.example/about",
                        attribution: "Prices by a source.", as_of: Date.new(2026, 11, 12), twin: nil, twin_name: nil, **overrides)
  end

  def note(**overrides)
    Prices::Reader::Note.new(label: "Series label", source_name: "A source", source_url: "https://prices.example/about", attribution: "Prices by a source.",
                             as_of: Date.new(2026, 11, 12), currency: "USD", asked_currency: "USD", **overrides)
  end

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  describe "#market_price" do
    it "writes the symbol and no code in the asked currency", :aggregate_failures do
      expect(helper.market_price(reading)).to eq("$1.42")
      expect(helper.market_price(reading(cents: 130, currency: "EUR", asked_currency: "EUR"))).to eq("€1.30")
    end

    it "adds the code for a fallback reading, and never the asked currency's symbol", :aggregate_failures do
      expect(helper.market_price(reading(asked_currency: "GBP"))).to eq("$1.42 USD")
      expect(helper.market_price(reading(asked_currency: "EUR"))).not_to include("€")
    end

    it "keeps the exact cents and the thousands delimiter", :aggregate_failures do
      expect(helper.market_price(reading(cents: 5))).to eq("$0.05")
      expect(helper.market_price(reading(cents: 123_456))).to eq("$1,234.56")
    end
  end

  describe "#market_price_source_line" do
    it "names the series, the source and the day, with the source a link that opens safely for an https address", :aggregate_failures do
      line = Nokogiri::HTML5.fragment(helper.market_price_source_line(note))

      expect(line.text).to eq("Series label via A source · as of Nov 12")
      expect(line.at_css("a")["href"]).to eq("https://prices.example/about")
      expect(line.at_css("a")["rel"]).to eq("noopener")
      expect(line.at_css("a").text).to eq("A source")
    end

    it "links only an https address", :aggregate_failures do
      [ nil, "http://prices.example/about", "javascript:alert(1)" ].each do |address|
        line = Nokogiri::HTML5.fragment(helper.market_price_source_line(note(source_url: address)))

        expect(line.css("a")).to be_empty
        expect(line.text).to eq("Series label via A source · as of Nov 12")
      end
    end

    it "escapes the names" do
      expect(helper.market_price_source_line(note(source_name: "<b>x</b>", source_url: nil))).to include("&lt;b&gt;x&lt;/b&gt;")
    end

    it "drops the year in the current year only", :aggregate_failures do
      expect(helper.market_price_date(Date.new(2026, 11, 2))).to eq("Nov 2")
      expect(helper.market_price_date(Date.new(2025, 11, 12))).to eq("Nov 12, 2025")
      expect(Nokogiri::HTML5.fragment(helper.market_price_source_line(note(as_of: Date.new(2025, 11, 12)))).text).to end_with("as of Nov 12, 2025")
    end
  end

  describe "#market_price_currency_sentence" do
    it "is nil when the price is in the asked currency" do
      expect(helper.market_price_currency_sentence(note)).to be_nil
    end

    it "says the account's own currency is not converted, for a collector", :aggregate_failures do
      allow(helper).to receive(:collector?).and_return(true)

      expect(helper.market_price_currency_sentence(note(asked_currency: "GBP"))).to eq("Shown in US dollars; not converted to GBP.")
      expect(helper.market_price_currency_sentence(note(currency: "EUR", asked_currency: "USD"))).to eq("Shown in euros; not converted to USD.")
    end

    it "leaves the converted clause out for a visitor, who has no account currency", :aggregate_failures do
      allow(helper).to receive(:collector?).and_return(false)

      expect(helper.market_price_currency_sentence(note(asked_currency: "GBP"))).to eq("Shown in US dollars.")
    end
  end

  describe "#market_price_twin_tag" do
    it "is nil for a printing's own price" do
      expect(helper.market_price_twin_tag(reading)).to be_nil
    end

    it "names the reference language's printing", :aggregate_failures do
      twin = build_stubbed(:catalog_entry)

      expect(helper.market_price_twin_tag(reading(twin:, twin_name: "English"))).to eq("English printing")
    end
  end
end
