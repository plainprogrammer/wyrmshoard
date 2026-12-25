require "rails_helper"

# Spec 124 decisions 1 to 4, 6 and 8: which market price each wish shows, and what the note under the list is built from.
RSpec.describe Wish::MarketPrices, type: :model do
  let(:account) { create(:user).account }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:set) { create(:catalog_set) }
  let(:nov12) { Date.new(2026, 11, 12) }

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  def printing(number: "1", language: "en", finishes: %w[nonfoil foil], **attributes)
    create(:mtg_printing, finishes:, entry: create(:catalog_entry, identity:, set:, number:, language:, **attributes)).entry
  end

  def wish(entry: nil, finish: nil, **attributes) = create(:wish, account:, identity:, entry:, finish:, **attributes)

  def read(wishes, currency: "USD") = described_class.read(account.wishes.where(id: wishes.map(&:id)).preload(:identity, :entry).to_a, currency:)

  def shown(one, currency: "USD") = read([ one ], currency:).for(one)

  it "reads a named printing's named finish, tagged at or under the price", :aggregate_failures do
    entry = printing
    seed_market_price(entry, 310, finish: "foil")
    finish_price_run(on: nov12)

    market = shown(wish(entry:, finish: "foil", max_price_cents: 400))

    expect(market.reading.cents).to eq(310)
    expect(market).not_to be_from
    expect(market).to be_at_or_under
  end

  it "reads the lowest over the card's printings, marked from", :aggregate_failures do
    seed_market_price(printing(number: "1"), 200)
    seed_market_price(printing(number: "2"), 142)
    finish_price_run(on: nov12)

    market = shown(wish)

    expect(market.reading.cents).to eq(142)
    expect(market).to be_from
  end

  it "answers nil for a type with no price source", :aggregate_failures do
    one = wish(entry: printing)
    unregister_price_source
    prices = read([ one ])

    expect(prices.for(one)).to be_nil
    expect(prices.summary([ one ])).to be_nil
  end

  it "tags an equal price and not a dearer one (AC-1.1, AC-1.2)" do
    wishes = [ 310, 200, nil ].map.with_index do |limit, index|
      entry = printing(number: index.to_s)
      seed_market_price(entry, 310, finish: "foil")
      wish(entry:, finish: "foil", max_price_cents: limit)
    end
    finish_price_run(on: nov12)
    prices = read(wishes)

    expect(wishes.map { prices.for(it).at_or_under? }).to eq([ true, false, false ])
  end

  it "leaves retired printings and tokens out of an any-printing wish (AC-1.3)" do
    seed_market_price(printing(number: "1"), 200)
    both = printing(number: "2")
    seed_market_price(both, 142)
    seed_market_price(both, 500, finish: "foil")
    seed_market_price(printing(number: "3", retired_at: 1.day.ago), 10)
    seed_market_price(printing(number: "4", kind: "token"), 5)
    finish_price_run(on: nov12)

    expect(shown(wish).reading.cents).to eq(142)
  end

  it "reads an any-printing finish wish from printings that list the finish (AC-1.4)" do
    seed_market_price(printing(number: "1"), 300, finish: "foil")
    seed_market_price(printing(number: "2"), 400, finish: "foil")
    unlisted = printing(number: "3", finishes: %w[nonfoil])
    seed_market_price(unlisted, 50, finish: "foil")
    seed_market_price(unlisted, 100)
    finish_price_run(on: nov12)

    expect(shown(wish(finish: "foil")).reading.cents).to eq(300)
  end

  it "reads the lowest finish of a printing with any finish (AC-1.5)", :aggregate_failures do
    both = printing(number: "1")
    seed_market_price(both, 50)
    seed_market_price(both, 200, finish: "foil")
    foil_priced = printing(number: "2")
    seed_market_price(foil_priced, 200, finish: "foil")
    finish_price_run(on: nov12)

    lowest = shown(wish(entry: both))

    expect(lowest.reading.cents).to eq(50)
    expect(lowest).to be_from
    expect(shown(wish(entry: foil_priced)).reading.cents).to eq(200)
  end

  it "reads no price for no price, a price of 0 or a card with no searchable printing (AC-1.6)", :aggregate_failures do
    unpriced = printing(number: "1")
    free = printing(number: "2")
    seed_market_price(free, 0)
    gone = create(:catalog_identity)
    seed_market_price(create(:mtg_printing, entry: create(:catalog_entry, :retired, identity: gone, set:)).entry, 10)
    finish_price_run(on: nov12)
    wishes = [ wish(entry: unpriced, max_price_cents: 400), wish(entry: free, max_price_cents: 400), create(:wish, account:, identity: gone, max_price_cents: 400) ]
    prices = read(wishes)

    wishes.each do |one|
      expect(prices.for(one)).to be_a(described_class::Shown)
      expect(prices.for(one).reading).to be_nil
      expect(prices.for(one)).not_to be_at_or_under
    end
  end

  describe "a twin's price (AC-1.7)" do
    def price_runs = finish_price_run(on: nov12, languages: "en,ja")

    it "is read for a printing of another language, and says so", :aggregate_failures do
      japanese = printing(number: "5", language: "ja")
      seed_market_price(printing(number: "5"), 300)
      price_runs

      reading = shown(wish(entry: japanese)).reading

      expect(reading.cents).to eq(300)
      expect(reading.twin).to be_present
    end

    # The retired twin keeps the Japanese printing among those asked, so both printings give the same amount.
    %w[before after].each do |order|
      it "loses a tie to a printing's own price, the English printing created #{order} the Japanese one", :aggregate_failures do
        own = -> { seed_market_price(printing(number: "1"), 300) }
        own.call if order == "before"
        printing(number: "2", language: "ja")
        seed_market_price(printing(number: "2", retired_at: 1.day.ago), 300)
        own.call if order == "after"
        price_runs

        reading = shown(wish).reading

        expect(reading.cents).to eq(300)
        expect(reading.twin).to be_nil
      end
    end

    it "is shown for an any-printing wish whose other-language printing has a retired twin", :aggregate_failures do
      printing(number: "2", language: "ja")
      seed_market_price(printing(number: "2", retired_at: 1.day.ago), 210)
      price_runs

      reading = shown(wish).reading

      expect(reading.cents).to eq(210)
      expect(reading.twin).to be_present
    end
  end

  describe "the currency (AC-1.8)" do
    it "never tags a price in another currency", :aggregate_failures do
      entry = printing
      seed_market_price(entry, 142)
      finish_price_run(on: nov12)

      market = shown(wish(entry:, finish: "nonfoil", max_price_cents: 300), currency: "GBP")

      expect(market.reading).to be_fallback
      expect(market).not_to be_at_or_under
    end

    it "tags a price in the currency asked for", :aggregate_failures do
      entry = printing
      seed_market_price(entry, 130, currency: "EUR")
      finish_price_run(on: nov12)

      market = shown(wish(entry:, finish: "nonfoil", max_price_cents: 200), currency: "EUR")

      expect(market.reading.cents).to eq(130)
      expect(market).to be_at_or_under
    end
  end

  it "reads a retired printing wish and a finish no longer listed (AC-1.15, AC-1.16)", :aggregate_failures do
    retired = printing(number: "1", retired_at: 1.day.ago)
    seed_market_price(retired, 120)
    dropped = printing(number: "2", finishes: %w[nonfoil])
    seed_market_price(dropped, 340, finish: "foil")
    finish_price_run(on: nov12)

    expect(shown(wish(entry: retired)).reading.cents).to eq(120)
    expect(shown(wish(entry: dropped, finish: "foil")).reading.cents).to eq(340)
  end

  describe "prices in two currencies (AC-1.17)" do
    # A second source of the same collectible, after the registered one in key order, that quotes euros only, so two printings of
    # one card can be priced in two currencies.
    let(:second) do
      FakePriceSource.with(key: "zzz_second", collectible_type: "mtg",
        series: [ Prices::Sources::Series.new(finish: "nonfoil", currency: "EUR", kind: "market") ])
    end

    before do
      stub_const("SecondCardPrices", second)
      Prices.sources["zzz_second"] = "SecondCardPrices"
    end

    after { Prices.sources.delete("zzz_second") }

    def priced_twice(dollars:, euros:)
      seed_market_price(printing(number: "1"), dollars)
      seed_market_price(printing(number: "2"), euros, currency: "EUR", source: second)
      finish_price_run(on: nov12)
      finish_price_run(on: nov12, source: second)
      wish
    end

    it "takes the currency asked for over a smaller amount in another", :aggregate_failures do
      reading = shown(priced_twice(dollars: 500, euros: 100)).reading

      expect([ reading.currency, reading.cents ]).to eq([ "USD", 500 ])
    end

    it "takes the currency whose code sorts first between two others" do
      reading = shown(priced_twice(dollars: 100, euros: 900), currency: "GBP").reading

      expect([ reading.currency, reading.cents ]).to eq([ "EUR", 900 ])
    end
  end

  it "leaves no printing out when the type's first source declares no reference language (spec 124 decision 2)", :aggregate_failures do
    stub_const("FirstCardPrices", FakePriceSource.with(key: "aaa_first", collectible_type: "mtg"))
    Prices.sources["aaa_first"] = "FirstCardPrices"
    seed_market_price(printing(number: "9"), 500)
    seed_market_price(printing(number: "9", language: "ja"), 100)
    finish_price_run(on: nov12, languages: "en,ja")

    reading = shown(wish).reading

    expect(reading.cents).to eq(100)
    expect(reading.twin).to be_nil
  ensure
    Prices.sources.delete("aaa_first")
  end

  it "keeps each type's finishes when the wishes are of two collectibles (spec 124 decision 8)", :aggregate_failures, :other_collecting do
    stub_const("OtherCardPrices", FakePriceSource.with(key: "zzz_other", collectible_type: "other"))
    Prices.sources["zzz_other"] = "OtherCardPrices"
    entry = printing
    seed_market_price(entry, 142)
    finish_price_run(on: nov12)
    theirs = create(:catalog_entry, collectible_type: "other", identity: create(:catalog_identity, collectible_type: "other"),
      set: create(:catalog_set, collectible_type: "other"))
    wishes = [ wish(entry:), create(:wish, account:, identity: theirs.identity, entry: theirs) ]
    prices = read(wishes)

    expect(wishes.map { prices.for(it).reading&.cents }).to eq([ 142, nil ])
  ensure
    Prices.sources.delete("zzz_other")
  end

  it "asks the reference printing for the left-out printing's finishes (AC-3.6)", :aggregate_failures do
    english = printing(number: "9", finishes: %w[nonfoil])
    printing(number: "9", language: "ja", finishes: %w[foil])
    seed_market_price(english, 250, finish: "foil")
    finish_price_run(on: nov12, languages: "en,ja")
    wishes = [ wish, wish(finish: "foil") ]
    statements = []
    recorder = ->(*, payload) { statements << payload[:sql] }

    prices = ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { read(wishes) }

    expect(wishes.map { prices.for(it).reading&.cents }).to eq([ 250, 250 ])
    expect(statements.grep(/FROM "catalog_entries"/)).not_to be_empty
    expect(statements.grep(/WHERE .*"catalog_entries"\."number"/)).to be_empty
  end

  describe "#summary (spec 124 decision 6)" do
    def priced_wish(number:, cents:) = wish(entry: printing(number:).tap { seed_market_price(it, cents) })

    it "builds from the rows given", :aggregate_failures do
      priced = [ priced_wish(number: "1", cents: 142), priced_wish(number: "2", cents: 500) ]
      unpriced = wish(entry: printing(number: "3"))
      finish_price_run(on: nov12)
      prices = read([ *priced, unpriced ])

      expect(prices.summary([ unpriced ]).notes).to be_empty
      expect(prices.summary([ unpriced ])).to be_loaded
      expect(prices.summary([ *priced, unpriced ]).notes.map(&:as_of)).to eq([ nov12 ])
    end

    it "says the prices aren't loaded with no finished run", :aggregate_failures do
      priced = priced_wish(number: "1", cents: 142)

      summary = read([ priced ]).summary([ priced ])

      expect(summary.notes).to be_empty
      expect(summary).not_to be_loaded
    end

    it "is nil for no row" do
      expect(read([ priced_wish(number: "1", cents: 142) ]).summary([])).to be_nil
    end
  end

  it "reads no statement for no wish" do
    expect(count_queries { described_class.read([], currency: "USD") }).to eq(0)
  end
end
