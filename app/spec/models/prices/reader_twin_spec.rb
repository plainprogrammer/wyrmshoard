require "rails_helper"

# Spec 101 decision 5, AC-4.1 to AC-4.8 and AC-6.7: a printing of a language the source prices through another printing
# reads that printing's price (ruling 41). The rest of the reader is in `reader_spec.rb`.
RSpec.describe Prices::Reader, type: :model do
  let(:set) { create(:catalog_set) }
  let(:japanese) { create(:catalog_entry, set:, number: "5", language: "ja") }
  let(:english) { create(:catalog_entry, set:, number: "5", language: "en") }
  let(:nov12) { Date.new(2026, 11, 12) }

  def read(pairs, currency: "USD") = described_class.read(pairs, currency:)

  # The statements a block runs, as the SQL and the values bound to it, leaving out schema lookups and transactions.
  def statements_of
    found = []
    recorder = lambda do |*, payload|
      found << [ payload[:sql], payload[:type_casted_binds] ] unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])
    end
    ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { yield }
    found
  end

  def twin_statements(found) = found.select { |sql, _binds| sql.match?(/FROM "catalog_entries"/) }

  around { |example| travel_to(Time.utc(2026, 11, 20, 12)) { example.run } }

  before { finish_price_run(on: nov12, languages: "en,ja") }

  it "reads the twin's price for a non-English printing, and says whose it is", :aggregate_failures do
    seed_market_price(english, 300, finish: "foil")

    reading = read([ [ japanese, "foil" ] ]).reading(japanese, "foil")

    expect(reading.cents).to eq(300)
    expect(reading.twin).to eq(english)
    expect(reading.twin_name).to eq("English")
    expect(reading.as_of).to eq(nov12)
  end

  it "gives no price for a finish the twin has none for, whatever the printing's own row says", :aggregate_failures do
    seed_market_price(english, 150, finish: "nonfoil")
    seed_market_price(japanese, 400, finish: "foil")

    expect(read([ [ japanese, "foil" ] ]).reading(japanese, "foil")).to be_nil
    expect(read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil").cents).to eq(150)
  end

  it "counts a retired twin", :aggregate_failures do
    retired = create(:catalog_entry, :retired, set:, number: "5", language: "en")
    seed_market_price(retired, 210)

    reading = read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil")

    expect(reading.cents).to eq(210)
    expect(reading.twin).to eq(retired)
  end

  it "prefers an active twin to a retired one, and the lowest id among equals", :aggregate_failures do
    create(:catalog_entry, :retired, set:, number: "5", language: "en").tap { |retired| seed_market_price(retired, 111) }
    first_active = english.tap { |active| seed_market_price(active, 222) }
    create(:catalog_entry, set:, number: "5", language: "en").tap { |later| seed_market_price(later, 333) }

    reading = read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil")

    expect(reading.twin).to eq(first_active)
    expect(reading.cents).to eq(222)
  end

  it "reads the printing's own price, untagged, when it has no twin", :aggregate_failures do
    seed_market_price(japanese, 95)

    reading = read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil")

    expect(reading.cents).to eq(95)
    expect(reading.twin).to be_nil
    expect(reading.twin_name).to be_nil
  end

  it "reads an English printing as its own", :aggregate_failures do
    seed_market_price(english, 300)

    reading = read([ [ english, "nonfoil" ] ]).reading(english, "nonfoil")

    expect(reading.cents).to eq(300)
    expect(reading.twin).to be_nil
  end

  it "shows a copied EUR price once, as the twin's", :aggregate_failures do
    seed_market_price(english, 130, currency: "EUR")
    seed_market_price(japanese, 130, currency: "EUR")
    seed_market_price(english, 142, currency: "USD")
    reader = read([ [ japanese, "nonfoil" ] ], currency: "EUR")

    expect(reader.reading(japanese, "nonfoil")).to have_attributes(cents: 130, currency: "EUR", twin: english)
    expect(reader.notes.size).to eq(1)
  end

  it "checks the as-of run's languages on the twin's language", :aggregate_failures do
    finish_price_run(on: nov12, languages: "en")
    seed_market_price(english, 300)

    expect(read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil").cents).to eq(300)
  end

  it "looks no twin up for a source that has no reference language, and reads the printing's own price", :aggregate_failures do
    price_class = use_widget_sources
    finish_price_run(on: nov12, source: price_class, languages: "en,ja")
    widget_ja = widget_entry("w-ja", set:, number: "5", language: "ja")
    widget_en = widget_entry("w-en", set:, number: "5", language: "en")
    seed_market_price(widget_ja, 70, finish: "plain", source: price_class)
    seed_market_price(widget_en, 80, finish: "plain", source: price_class)
    reader = nil

    found = statements_of { reader = read([ [ widget_ja, "plain" ] ]) }

    expect(twin_statements(found)).to be_empty
    expect(reader.reading(widget_ja, "plain")).to have_attributes(cents: 70, twin: nil)
  end

  it "issues no twin statement for English entries only, and one for a page with a non-English entry", :aggregate_failures do
    seed_market_price(english, 300)
    japanese

    english_only = statements_of { read([ [ english, "nonfoil" ] ]) }
    with_japanese = statements_of { read([ [ english, "nonfoil" ], [ japanese, "nonfoil" ] ]) }

    expect(twin_statements(english_only)).to be_empty
    expect(twin_statements(with_japanese).size).to eq(1)
    expect(with_japanese.size).to eq(english_only.size + 1)
  end

  it "runs the twin statement on the composite index", :aggregate_failures do
    seed_market_price(english, 300)
    japanese
    found = statements_of { read([ [ japanese, "nonfoil" ] ]) }
    sql, binds = twin_statements(found).sole

    plan = Catalog::Entry.lease_connection.select_rows("EXPLAIN QUERY PLAN #{sql}", "EXPLAIN", binds || []).map(&:last).join(" ")

    expect(plan).to include("index_catalog_entries_on_set_number_language")
  end

  it "shares the entry's set with the twin, so reading it runs no statement", :aggregate_failures do
    seed_market_price(english, 300)
    loaded_set = japanese.set

    twin = read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil").twin

    expect(count_queries { twin.set }).to eq(0)
    expect(twin.set).to be(loaded_set)
  end

  it "does not load the entry's set itself", :aggregate_failures do
    seed_market_price(english, 300)
    unloaded = Catalog::Entry.find(japanese.id)

    expect(count_queries { read([ [ unloaded, "nonfoil" ] ]) }).to be <= 5
    expect(unloaded.association(:set)).not_to be_loaded
  end

  it "drops the cross product of the sets and numbers asked", :aggregate_failures do
    set_b = create(:catalog_set)
    ja_a5 = japanese
    ja_b7 = create(:catalog_entry, set: set_b, number: "7", language: "ja")
    en_a7 = create(:catalog_entry, set:, number: "7", language: "en")
    en_b5 = create(:catalog_entry, set: set_b, number: "5", language: "en")
    [ en_a7, en_b5 ].each { |twin| seed_market_price(twin, 500) }

    reader = read([ [ ja_a5, "nonfoil" ], [ ja_b7, "nonfoil" ] ])

    expect(reader.reading(ja_a5, "nonfoil")).to be_nil
    expect(reader.reading(ja_b7, "nonfoil")).to be_nil
  end

  it "does not take a printing of another kind for a twin" do
    token = create(:catalog_entry, set:, number: "5", language: "en", kind: "token")
    seed_market_price(token, 40)

    expect(read([ [ japanese, "nonfoil" ] ]).reading(japanese, "nonfoil")).to be_nil
  end
end
