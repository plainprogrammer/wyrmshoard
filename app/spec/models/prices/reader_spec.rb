require "rails_helper"

# Spec 101 decisions 1, 2, 4, 6 and 7, FR-1: what `Prices::Reader` answers for the printings it is asked about (the twin
# rule, decision 5, is in `reader_twin_spec.rb`). Every example that names a day fixes the clock.
RSpec.describe Prices::Reader, type: :model do
  let(:entry) { create(:catalog_entry) }
  let(:other_entry) { create(:catalog_entry) }
  let(:nov12) { Date.new(2026, 11, 12) }

  def read(pairs, currency: "USD") = described_class.read(pairs, currency:)

  # The statements a block runs, as SQL, leaving out schema lookups and transaction statements.
  def statements_of
    sqls = []
    recorder = ->(*, payload) { sqls << payload[:sql] unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { yield }
    sqls
  end

  around { |example| travel_to(Time.utc(2026, 11, 20, 12)) { example.run } }

  it "answers nil for a pair it was not asked", :aggregate_failures do
    reader = read([ [ entry, "nonfoil" ] ])

    expect(reader.reading(other_entry, "nonfoil")).to be_nil
    expect(reader.reading(entry, "foil")).to be_nil
  end

  it "costs no statement for an empty page", :aggregate_failures do
    reader = nil
    statements = count_queries { reader = read([]) }

    expect(statements).to eq(0)
    expect(reader.offered?).to be(false)
  end

  it "has an attribution on a Reading and on a Note, to be filled from the stored source row", :aggregate_failures do
    expect(Prices::Reading.members).to include(:attribution)
    expect(described_class::Note.members).to include(:attribution)
  end

  it "gives a reading's source line as a note (spec 124 decision 6)", :aggregate_failures do
    line = { label: "Market price", source_name: "A source", source_url: "https://prices.example.test", attribution: "As reported.",
             as_of: nov12, currency: "USD", asked_currency: "GBP" }
    reading = Prices::Reading.new(cents: 142, twin: nil, twin_name: nil, **line)

    expect(reading.note).to be_a(described_class::Note)
    expect(reading.note.to_h).to eq(line)
  end

  it "finds a price the spec helper seeded", :aggregate_failures do
    seed_market_price(entry, 142, finish: "nonfoil", currency: "USD")
    finish_price_run(on: nov12)

    reading = read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil")

    expect(reading.cents).to eq(142)
    expect(reading.as_of).to eq(nov12)
  end

  describe "the date" do
    it "is the latest finished run's day, not the day the row was written", :aggregate_failures do
      seed_market_price(entry, 142, on: Date.new(2026, 11, 5))
      finish_price_run(on: nov12)

      reading = read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil")

      expect(reading.as_of).to eq(nov12)
    end

    it "is not moved by a failed run" do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      finish_price_run(on: Date.new(2026, 11, 13), status: "failed")

      expect(read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil").as_of).to eq(nov12)
    end

    it "is not moved by a skipped run" do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      finish_price_run(on: Date.new(2026, 11, 13), status: "skipped")

      expect(read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil").as_of).to eq(nov12)
    end
  end

  describe "the languages the latest finished run read" do
    let(:japanese) { create(:catalog_entry, language: "ja") }

    before { seed_market_price(japanese, 90) }

    it "are decided by the later of two same-day finished runs: a language it read has a reading", :aggregate_failures do
      finish_price_run(on: nov12, languages: "en")
      finish_price_run(on: nov12, languages: "en,ja")

      expect(read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil").cents).to eq(90)
    end

    it "are decided by the later of two same-day finished runs: a language it dropped has none" do
      finish_price_run(on: nov12, languages: "en,ja")
      finish_price_run(on: nov12, languages: "en")

      expect(read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil")).to be_nil
    end
  end

  describe "what is no reading" do
    it "is a source with no finished run, and the page is not loaded though it is offered", :aggregate_failures do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12, status: "failed")
      reader = read([ [ entry, "nonfoil" ] ])

      expect(reader.reading(entry, "nonfoil")).to be_nil
      expect(reader.offered?).to be(true)
      expect(reader.loaded?).to be(false)
    end

    it "is a price of 0 cents" do
      seed_market_price(entry, 0)
      finish_price_run(on: nov12)

      expect(read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil")).to be_nil
    end

    it "is a series the source no longer declares", :aggregate_failures do
      seed_market_price(entry, 150, kind: "retail")
      finish_price_run(on: nov12)

      expect(read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil")).to be_nil
    end

    it "is a price of a source no build registers, and raises nothing", :aggregate_failures do
      seed_market_price(entry, 150, source: FakePriceSource, finish: "plain")
      finish_price_run(on: nov12)

      expect { read([ [ entry, "plain" ] ]) }.not_to raise_error
      expect(read([ [ entry, "plain" ] ]).reading(entry, "plain")).to be_nil
    end

    it "is a price row of a printing the catalog lacks, for every entry asked", :aggregate_failures do
      seed_market_price(build_stubbed(:catalog_entry, id: 999_999), 150)
      finish_price_run(on: nov12)
      reader = nil

      expect { reader = read([ [ entry, "nonfoil" ] ]) }.not_to raise_error
      expect(reader.reading(entry, "nonfoil")).to be_nil
    end

    it "is a finish the printing has no series for" do
      seed_market_price(entry, 150)
      finish_price_run(on: nov12)

      expect(read([ [ entry, "etched" ] ]).reading(entry, "etched")).to be_nil
    end
  end

  describe "the currency" do
    before do
      seed_market_price(entry, 142, currency: "USD")
      finish_price_run(on: nov12)
    end

    it "is the asked one when a series has it", :aggregate_failures do
      seed_market_price(entry, 130, currency: "EUR")

      reading = read([ [ entry, "nonfoil" ] ], currency: "EUR").reading(entry, "nonfoil")

      expect(reading.cents).to eq(130)
      expect(reading.currency).to eq("EUR")
      expect(reading.fallback?).to be(false)
    end

    it "falls back to the source's first declared currency when no series has the asked one", :aggregate_failures do
      reading = read([ [ entry, "nonfoil" ] ], currency: "GBP").reading(entry, "nonfoil")

      expect(reading.cents).to eq(142)
      expect(reading.currency).to eq("USD")
      expect(reading.asked_currency).to eq("GBP")
      expect(reading.fallback?).to be(true)
    end

    it "does not substitute USD for EUR when the printing has no EUR price" do
      expect(read([ [ entry, "nonfoil" ] ], currency: "EUR").reading(entry, "nonfoil")).to be_nil
    end
  end

  describe "the source" do
    it "is offered but not loaded when its row doesn't exist yet, and raises nothing", :aggregate_failures do
      reader = nil

      expect { reader = read([ [ entry, "nonfoil" ] ]) }.not_to raise_error
      expect(reader.offered?).to be(true)
      expect(reader.loaded?).to be(false)
      expect(reader.reading(entry, "nonfoil")).to be_nil
    end

    it "is told by the stored row: a reading and a note both carry its name, address and attribution", :aggregate_failures do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      PriceSource.find_by!(key: "scryfall").update!(name: "Corrected name", attribution: "Corrected attribution.", attribution_url: "https://corrected.example.test")
      reader = read([ [ entry, "nonfoil" ] ])
      reading = reader.reading(entry, "nonfoil")
      note = reader.notes.sole

      expect([ reading.source_name, reading.source_url, reading.attribution ])
        .to eq([ "Corrected name", "https://corrected.example.test", "Corrected attribution." ])
      expect([ note.source_name, note.source_url, note.attribution ]).to eq([ reading.source_name, reading.source_url, reading.attribution ])
    end

    it "gets its label from the registered class" do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)

      expect(read([ [ entry, "nonfoil" ] ]).reading(entry, "nonfoil").label).to eq("TCGplayer market price")
    end

    it "gives no address that isn't an https one", :aggregate_failures do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      PriceSource.find_by!(key: "scryfall").update!(attribution_url: "javascript:alert(1)")
      reader = read([ [ entry, "nonfoil" ] ])

      expect(reader.reading(entry, "nonfoil").source_url).to be_nil
      expect(reader.notes.sole.source_url).to be_nil
    end

    it "is not offered for a type with no source", :aggregate_failures do
      unregister_price_source("scryfall")
      reader = read([ [ entry, "nonfoil" ] ])

      expect(reader.offered?).to be(false)
      expect(reader.reading(entry, "nonfoil")).to be_nil
    end

    it "counts a lot with no finish as offered, loaded when run, and with no reading", :aggregate_failures do
      finish_price_run(on: nov12)
      reader = read([ [ entry, nil ], [ other_entry, nil ] ])

      expect(reader.offered?).to be(true)
      expect(reader.loaded?).to be(true)
      expect(reader.reading(entry, nil)).to be_nil
    end
  end

  describe "#notes" do
    it "are distinct and in the order asked", :aggregate_failures do
      seed_market_price(entry, 142, finish: "nonfoil")
      seed_market_price(other_entry, 150, finish: "nonfoil")
      seed_market_price(entry, 300, finish: "foil")
      finish_price_run(on: nov12)

      notes = read([ [ entry, "foil" ], [ entry, "nonfoil" ], [ other_entry, "nonfoil" ] ]).notes

      expect(notes.size).to eq(1)
      expect(notes.first).to have_attributes(label: "TCGplayer market price", source_name: "Scryfall", as_of: nov12, currency: "USD", asked_currency: "USD")
    end

    it "are empty when nothing has a reading" do
      expect(read([ [ entry, "nonfoil" ] ]).notes).to be_empty
    end
  end

  describe "the load" do
    it "issues at most the stated statements, and none on the prices file names a primary table", :aggregate_failures do
      entries = create_list(:catalog_entry, 3)
      entries.each { |each_entry| seed_market_price(each_entry, 100) }
      finish_price_run(on: nov12)
      pairs = entries.flat_map { |each_entry| [ [ each_entry, "nonfoil" ], [ each_entry, "foil" ] ] }

      sqls = statements_of { read(pairs) }
      price_sqls = sqls.grep(/current_prices|price_sources|price_series|price_refresh_runs/)

      expect(sqls.size).to be <= 5
      expect(price_sqls.size).to eq(sqls.size)
      expect(price_sqls.grep(/catalog_entries|catalog_sets/)).to be_empty
    end

    it "issues the same statements for one printing and for many", :aggregate_failures do
      many = create_list(:catalog_entry, 8)
      many.each { |each_entry| seed_market_price(each_entry, 100) }
      finish_price_run(on: nov12)

      few_count = count_queries { read([ [ many.first, "nonfoil" ] ]) }
      many_count = count_queries { read(many.map { |each_entry| [ each_entry, "nonfoil" ] }) }

      expect(many_count).to eq(few_count)
    end

    it "runs no statement when a reading is looked up", :aggregate_failures do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      reader = read([ [ entry, "nonfoil" ] ])

      expect(count_queries { reader.reading(entry, "nonfoil") && reader.offered? && reader.loaded? && reader.notes }).to eq(0)
    end
  end

  describe "a page of two types, one of which has no finished refresh" do
    it "is not loaded, and still reads the loaded type's price with its source line", :aggregate_failures do
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)
      use_widget_sources
      widget = widget_entry("w-1")
      reader = read([ [ entry, "nonfoil" ], [ widget, "plain" ] ])

      expect(reader.offered?).to be(true)
      expect(reader.loaded?).to be(false)
      expect(reader.reading(entry, "nonfoil").cents).to eq(142)
      expect(reader.notes.map(&:as_of)).to eq([ nov12 ])
    end
  end

  describe "two sources of one type" do
    let(:widget) { widget_entry("w-1") }
    let(:widget_sources) do
      first = use_widget_sources
      [ first, Class.new(first) { def self.key = "zzz_second" } ]
    end

    before do
      stub_const("SecondWidgetPrices", widget_sources.last)
      Prices.sources["zzz_second"] = "SecondWidgetPrices"
      widget_sources.each { |source| finish_price_run(on: nov12, source:) }
    end

    after { Prices.sources.delete("zzz_second") }

    it "reads the first in key order that has a price and never blends", :aggregate_failures do
      widget_sources.each_with_index { |source, index| seed_market_price(widget, 111 * (index + 1), finish: "plain", source:) }

      reading = read([ [ widget, "plain" ] ]).reading(widget, "plain")

      expect(reading.cents).to eq(111)
      expect(reading.source_name).to eq("Fake Source")
    end

    it "goes on to the next when the first has none" do
      seed_market_price(widget, 222, finish: "plain", source: widget_sources.last)

      expect(read([ [ widget, "plain" ] ]).reading(widget, "plain").cents).to eq(222)
    end
  end
end
