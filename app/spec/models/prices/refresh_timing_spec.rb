require "rails_helper"

# A day's file at realistic size (spec 089 AC-5.6): 110,000 cards, about 300,000 quotes, entries in the test database.
# A measurement, not a gate: it prints what each run recorded about itself (spec 111), and the lines are kept in
# verification.md.
RSpec.describe "the daily price refresh's time", :timing, price_history: :full, type: :model do
  let(:count) { 110_000 }
  let(:stamp) { "20261113100623" }

  def card_lines(shift)
    Array.new(count) do |index|
      scryfall_card("id" => "card-#{index}", "prices" => { "usd" => format("%.2f", 1 + index / 100.0 + shift.call(index)), "usd_foil" => (index.even? ? format("%.2f", 2 + index / 100.0) : nil), "eur" => format("%.2f", 1 + index / 120.0) })
    end
  end

  it "applies a first run and then a typical day", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one measured scenario
    set = create(:catalog_set, collectible_type: "mtg")
    identity = create(:catalog_identity, collectible_type: "mtg")
    now = Time.current
    Array.new(count) do |index|
      { collectible_type: "mtg", external_key: "card-#{index}", catalog_set_id: set.id, catalog_identity_id: identity.id, number: index.to_s, language: "en",
        name: "Card #{index}", kind: "card", content_digest: "d", created_at: now, updated_at: now }
    end.each_slice(1_000) { |rows| Catalog::Entry.insert_all(rows) } # one statement per 1,000: a single one would pass SQLite's statement size

    stub_scryfall(cards: card_lines(->(_) { 0 }), stamp: stamp)
    first = Prices::Refresh.new("scryfall").call

    next_stamp = "20261114100623"
    stub_scryfall(cards: card_lines(->(index) { (index % 6).zero? ? 0.5 : 0 }), stamp: next_stamp) # about 17 percent change
    second = Prices::Refresh.new("scryfall").call

    # rubocop:disable RSpec/Output -- the measurement is the point of this example
    { "first run" => first, "typical day" => second }.each do |name, run|
      puts "price refresh, #{name}: #{run.attributes.slice(*(PriceRefreshRun::COUNTS + PriceRefreshRun::MEASUREMENTS).map(&:to_s)).inspect}"
    end
    # rubocop:enable RSpec/Output
    expect(first.status).to eq("finished")
    expect(second).to have_attributes(status: "finished")
    expect(second.repriced).to be > 0
    expect([ first, second ].map(&:processing_seconds)).to all(be > 0)
  ensure
    FileUtils.rm_rf(Rails.configuration.x.catalog_download_dir)
  end
end
