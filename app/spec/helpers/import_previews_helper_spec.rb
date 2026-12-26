require "rails_helper"

# Spec 038 decision 8: the preview writes each price in the currency its caller names.
RSpec.describe ImportPreviewsHelper, type: :helper do
  describe "#import_lot_line" do
    def line(price_paid, currency) = helper.import_lot_line(set_code: "dmr", collector_number: "27", language: "en", finish: "foil", condition: nil, price_paid:, currency:)

    it "writes a price in the format's form with the given currency's symbol (AC-6.8)", :aggregate_failures do
      expect(line("12.50", WyrmsHoard::Currency.fetch!("EUR"))).to eq("DMR · 27 · EN · Foil · €12.50")
      expect(line("12.50", WyrmsHoard::Currency.fetch!("GBP"))).to end_with("£12.50")
    end

    it "writes a price in another form as the file gives it" do
      expect(line("12,5", WyrmsHoard::Currency.fetch!("EUR"))).to end_with("· 12,5")
    end
  end

  # Spec 147 AC-1.7: these write with `humanize`, `presence` and a price pattern, whose regexps have a timeout to fit in.
  describe "long values of a row" do
    let(:long) { "x" * 5_000 }

    it "writes a lot's line from no more than 1,000 characters of each value", :aggregate_failures do
      line = helper.import_lot_line(set_code: long, collector_number: long, language: long, finish: long, condition: long,
        price_paid: "#{"9" * 5_000}.00", currency: WyrmsHoard::Currency.fetch!("EUR"), location: long, borrowed: long)

      parts = line.split(" · ")
      expect(parts.size).to eq(8)
      expect(parts.map(&:length).max).to be <= 1_003 # "in " before a location
    end

    it "writes a proxy's and a wish's line the same way", :aggregate_failures do
      proxy = helper.import_proxy_line(set_code: long, collector_number: long, language: long, finish: long, place: long)
      wish = helper.import_wish_line(set_code: long, collector_number: long, language: long, finish: long, any_finish: false, any_printing: false)

      expect(proxy.split(" · ").map(&:length).max).to be <= 1_003
      expect(wish.split(" · ").map(&:length).max).to eq(1_000)
    end
  end
end
