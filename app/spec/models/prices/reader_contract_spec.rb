require "rails_helper"

# Spec 101 decision 1, FR-1: what `Prices::Reader` answers. The examples that read a stored price fail until the
# reader is built (Task T4); the stubs raise `NotImplementedError` until then.
RSpec.describe Prices::Reader, type: :model do
  let(:entry) { create(:catalog_entry) }
  let(:other_entry) { create(:catalog_entry) }

  it "answers nil for a pair it was not asked", :aggregate_failures do
    reader = described_class.read([ [ entry, "nonfoil" ] ], currency: "USD")

    expect(reader.reading(other_entry, "nonfoil")).to be_nil
    expect(reader.reading(entry, "foil")).to be_nil
  end

  it "costs no statement for an empty page", :aggregate_failures do
    reader = nil
    statements = count_queries { reader = described_class.read([], currency: "USD") }

    expect(statements).to eq(0)
    expect(reader.offered?).to be(false)
  end

  it "has an attribution on a Reading and on a Note, to be filled from the stored source row", :aggregate_failures do
    expect(Prices::Reading.members).to include(:attribution)
    expect(described_class::Note.members).to include(:attribution)
  end

  it "finds a price the spec helper seeded", :aggregate_failures do
    travel_to Time.utc(2026, 11, 20, 12) do
      seed_market_price(entry, 142, finish: "nonfoil", currency: "USD")
      finish_price_run(on: Date.new(2026, 11, 12))

      reading = described_class.read([ [ entry, "nonfoil" ] ], currency: "USD").reading(entry, "nonfoil")

      expect(reading.cents).to eq(142)
      expect(reading.as_of).to eq(Date.new(2026, 11, 12))
    end
  end
end
