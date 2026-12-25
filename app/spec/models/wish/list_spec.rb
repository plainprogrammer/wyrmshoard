require "rails_helper"

RSpec.describe Wish::List, type: :model do
  let(:account) { create(:user).account }

  def card(name) = create(:catalog_identity, name:)

  def set(code) = Catalog::Set.find_by(code:) || create(:catalog_set, code:)

  def printing(identity, code: "lea", number: "1", language: "en", **attributes)
    create(:mtg_printing, entry: create(:catalog_entry, identity:, set: set(code), number:, language:, **attributes),
      finishes: %w[nonfoil foil]).entry
  end

  def wish(identity = nil, entry: nil, finish: nil, **attributes)
    create(:wish, account:, identity: entry&.identity || identity, entry:, finish:, **attributes)
  end

  def list(currency: "USD", **options) = described_class.new(account:, currency:, **options)

  def ids(**options) = list(**options).rows.map { it.wish.id }

  describe "the name order (spec 110 decision 11)" do
    # One pair of rows differing at each step of the order, in the order they should show.
    def a_pair_for_each_step
      same_time = 4.days.ago
      tied = Array.new(2) { wish(card("Aardvark"), created_at: same_time) } # the id
      shock = card("Beta Shock")
      printed = printing(shock, code: "bbb", number: "10")
      [ *tied,
        wish(card("alpha bolt")),                                              # the name, ignoring case
        wish(shock, finish: "nonfoil"),                                        # any printing before a printing
        wish(entry: printing(shock, code: "aaa", number: "99")),               # the set code
        wish(entry: printing(shock, code: "bbb", number: "2")),                # the number, by value
        wish(entry: printed),                                                  # "Any finish" first
        wish(entry: printed, finish: "foil"),                                  # then by the finish's key
        wish(entry: printed, finish: "nonfoil"),
        wish(entry: printing(shock, code: "bbb", number: "10", language: "ja")), # the language
        *twins ]
    end

    # Three wishes for cards of one name, oldest first, made out of that order.
    def twins
      middle, newest, oldest = [ 2, 1, 3 ].map { |days| wish(card("Twin"), created_at: days.days.ago) }
      [ oldest, middle, newest ]
    end

    it "sorts by card name, any before printing, set, number, language, finish, age" do
      expected = a_pair_for_each_step

      expect(ids(sort: "name")).to eq(expected.map(&:id))
    end

    it "sorts newest first, equal times by id latest first" do
      time = 1.day.ago
      first = wish(card("Alpha"), created_at: time)
      second = wish(card("Beta"), created_at: time)
      older = wish(card("Aaa"), created_at: 2.days.ago)
      latest = wish(card("Zulu"), created_at: 1.hour.ago)

      expect(ids(sort: "newest")).to eq([ latest, second, first, older ].map(&:id))
    end

    it "reads an unknown sort as name", :aggregate_failures do
      zulu = wish(card("Zulu"))
      alpha = wish(card("Alpha"))

      [ nil, "", "price", "MARKET", "NEWEST" ].each do |sort|
        expect([ list(sort:).sort, ids(sort:) ]).to eq([ "name", [ alpha.id, zulu.id ] ]), sort.inspect
      end
      expect(list(sort: "newest").sort).to eq("newest")
    end
  end

  describe "the name filter" do
    it "filters by card name, printing name and localized name", :aggregate_failures do
      any = wish(card("Lightning Bolt"))
      renamed = wish(entry: printing(card("Shock"), number: "2", name: "Zap"))
      localized = wish(entry: printing(card("Counterspell"), number: "3", language: "de", localized_name: "Gegenzauber"))

      expect(ids(query: "  BOLT ")).to eq([ any.id ])
      expect(ids(query: "shock")).to eq([ renamed.id ])
      expect(ids(query: "zap")).to eq([ renamed.id ])
      expect(ids(query: "genzaub")).to eq([ localized.id ])
      expect(ids(query: "counterspell")).to eq([ localized.id ])
      expect(ids(query: "zzz")).to eq([])
    end

    it "takes % and _ literally, and cuts the query as the collection does", :aggregate_failures do
      percent = wish(card("100% Sure"))
      underscore = wish(card("Snake_Case"))
      wish(card("Plain"))

      expect(ids(query: "%")).to eq([ percent.id ])
      expect(ids(query: "_")).to eq([ underscore.id ])
      expect(list(query: "a" * 500).query).to eq(CollectionFilter.normalize("a" * 500))
      expect([ list.query, list.filtered?, list(query: " x ").filtered? ]).to eq([ "", false, true ])
    end
  end

  describe "the rows" do
    it "gives each wish its shown printing, its card name and what the account owns", :aggregate_failures do
      bolt = card("Lightning Bolt")
      shown = printing(bolt, number: "7")
      any = wish(bolt)
      bare = wish(card("Nothing Printed"))
      retired = printing(card("Old Card"), number: "8", retired_at: 1.day.ago)
      named = wish(entry: retired)
      Lot.add!(account:, entry: shown, quantity: 3)

      rows = list.rows.index_by { it.wish.id }

      expect(rows.fetch(any.id).to_h.values_at(:printing, :name, :owned)).to eq([ shown, "Lightning Bolt", 3 ])
      expect(rows.fetch(bare.id).to_h.values_at(:printing, :name, :owned)).to eq([ nil, "Nothing Printed", 0 ])
      expect(rows.fetch(named.id).to_h.values_at(:printing, :name, :owned)).to eq([ retired, "Old Card", 0 ])
      expect(rows.values.filter_map(&:printing).map { it.association(:set).loaded? }).to all(be(true))
    end

    it "names a non-English printing wish by its localized name, and sorts by it" do
      angel = card("Serra Angel")
      german = wish(entry: printing(angel, language: "de", localized_name: "Ärger Engel", number: "4"))
      middle = wish(card("Sol Ring"))

      expect(list.rows.map { [ it.wish.id, it.name ] }).to eq([ [ middle.id, "Sol Ring" ], [ german.id, "Ärger Engel" ] ])
    end

    it "lists only the account's wishes", :aggregate_failures do
      mine = wish(card("Mine"))
      create(:wish, identity: card("Theirs"))

      expect(ids).to eq([ mine.id ])
      expect([ list.total_count, list.matching_count ]).to eq([ 1, 1 ])
      expect(ids(query: "Theirs")).to eq([])
    end
  end

  describe "pages" do
    it "pages at 120", :aggregate_failures do # AC-3.5
      121.times { |n| wish(card(format("Card %03d", n))) }

      first = list
      second = list(page: "2")

      expect([ first.rows.size, first.pagination.total_pages, first.total_count ]).to eq([ 120, 2, 121 ])
      expect(second.rows.map(&:name)).to eq([ "Card 120" ])
      expect([ list(query: "Card 00").total_count, list(query: "Card 00").matching_count ]).to eq([ 121, 10 ])
      expect(list(query: "Card 00", page: "2").pagination.page).to eq(1)
    end
  end

  describe "market prices (spec 124)" do
    around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

    def statements_on(database)
      recorder = StatementRecorder.new
      ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { yield }
      recorder.statements.select { it.database == database }.map(&:sql)
    end

    def priced_and_unpriced
      entry = printing(card("Alpha"))
      seed_market_price(entry, 310, finish: "foil")
      finish_price_run(on: Date.new(2026, 11, 12))
      [ wish(entry:, finish: "foil"), wish(card("Beta")) ]
    end

    it "carries each row's market price", :aggregate_failures do # AC-1.1, AC-1.6
      priced_and_unpriced

      markets = list.rows.map(&:market)

      expect(markets.map { it.reading&.cents }).to eq([ 310, nil ])
      expect(markets).to all(be_a(Wish::MarketPrices::Shown))
    end

    it "reads in the currency it is given" do # FR-1
      priced_and_unpriced

      expect(list(currency: "GBP").rows.first.market.reading.asked_currency).to eq("GBP")
    end

    it "summarises the rows shown", :aggregate_failures do # AC-1.9
      priced_and_unpriced

      expect(list.price_summary.notes.size).to eq(1)
      expect(list.price_summary).to be_loaded
    end

    it "reads the rows and their prices on load, leaving nothing to read for the page", :aggregate_failures do # FR-2
      priced_and_unpriced
      loaded = list

      expect(statements_on("prices") { expect(loaded.load).to be(loaded) }).not_to be_empty
      expect(statements_on("prices") { [ loaded.rows.map(&:market), loaded.price_summary ] }).to be_empty
    end

    it "reads no price for a filter that matches nothing", :aggregate_failures do # AC-1.12
      priced_and_unpriced
      none = list(query: "zzz")

      expect(statements_on("prices") { none.load }).to be_empty
    end
  end

  describe "the market price order (spec 124 decision 7)" do
    around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

    def finished = finish_price_run(on: Date.new(2026, 11, 12))

    def priced(name, cents, language: "en", number: "1", currency: "USD")
      entry = printing(card(name), number:, language:)
      seed_market_price(entry, cents, currency:)
      wish(entry:, finish: "nonfoil")
    end

    def by_price(**options) = list(sort: "market", **options)

    def names(**options) = by_price(**options).rows.map(&:name)

    it "orders cheapest first with unpriced last", :aggregate_failures do # AC-2.1
      priced("Alpha", 500)
      wish(card("Beta"))
      priced("Gamma", 100)
      finished

      expect(by_price.sort).to eq("market")
      expect(names).to eq(%w[Gamma Alpha Beta])
      expect(by_price.rows.map { it.market.reading&.cents }).to eq([ 100, 500, nil ])
    end

    it "keeps the name order among equal and unpriced wishes", :aggregate_failures do # AC-2.2
      wish(card("Delta"))
      priced("Gamma", 100)
      wish(card("Beta"))
      priced("Alpha", 100)
      expect(names).to eq(%w[Alpha Beta Delta Gamma]) # no finished run, so none has a price

      finished
      expect(names).to eq(%w[Alpha Gamma Beta Delta])
    end

    it "puts a price in another currency after those in the account's, before the unpriced" do # decision 3
      second = FakePriceSource.with(key: "zzz_second", collectible_type: "mtg",
        series: [ Prices::Sources::Series.new(finish: "nonfoil", currency: "EUR", kind: "market") ])
      stub_const("SecondCardPrices", second)
      Prices.sources["zzz_second"] = "SecondCardPrices"
      seed_market_price(printing(card("Alpha")).tap { wish(entry: it, finish: "nonfoil") }, 100, currency: "EUR", source: second)
      priced("Beta", 500)
      wish(card("Aaa"))
      finished
      finish_price_run(on: Date.new(2026, 11, 12), source: second)

      expect(names).to eq(%w[Beta Alpha Aaa])
    ensure
      Prices.sources.delete("zzz_second")
    end

    it "leaves a twin's price in the name order among equal amounts" do # AC-2.2
      twin = card("Alpha")
      seed_market_price(printing(twin, number: "7"), 100)
      wish(entry: printing(twin, number: "7", language: "ja"), finish: "nonfoil")
      priced("Beta", 100, number: "8")
      finished

      expect(by_price.rows.map { [ it.name, it.market.reading.twin.present? ] }).to eq([ [ "Alpha", true ], [ "Beta", false ] ])
    end

    it "orders all the kept wishes before it takes the page, and filters first", :aggregate_failures do # AC-2.3
      stub_const("Wish::List::PER_PAGE", 2)
      priced("Card A", 500)
      priced("Card B", 300)
      priced("Card C", 100)
      priced("Other", 1)
      finished

      expect(names(query: "card")).to eq([ "Card C", "Card B" ])
      expect(names(query: "card", page: "2")).to eq([ "Card A" ])
      expect(names(query: "card", page: "9")).to eq([ "Card A" ])
      expect(names(query: "zzz")).to eq([])
    end

    it "gives the page's rows their printing and the copies owned" do
      shown = printing(card("Alpha"), number: "7")
      wish(shown.identity)
      Lot.add!(account:, entry: shown, quantity: 3)

      expect(by_price.rows.map { [ it.name, it.printing, it.owned ] }).to eq([ [ "Alpha", shown, 3 ] ])
    end

    it "keeps the name order over the limit and still prices each row", :aggregate_failures do # AC-2.6
      expect(described_class::PRICE_SORT_LIMIT).to eq(1_200)
      stub_const("Wish::List::PRICE_SORT_LIMIT", 2)
      priced("Card A", 500)
      priced("Card B", 300)
      priced("Other", 100)
      finished

      expect(by_price).to be_over_price_sort_limit
      expect(names).to eq([ "Card A", "Card B", "Other" ])
      expect(by_price.rows.map { it.market.reading.cents }).to eq([ 500, 300, 100 ])
      expect(by_price(query: "card")).not_to be_over_price_sort_limit
      expect(names(query: "card")).to eq([ "Card B", "Card A" ])
      expect(list(sort: "name")).not_to be_over_price_sort_limit
    end
  end

  describe "queries" do
    # One wish of each kind: any printing and a printing, each with and without a finish, on cards of their own.
    def one_of_each
      wish(card("Any").tap { printing(it, number: next_number) })
      wish(card("Any foil").tap { printing(it, number: next_number) }, finish: "foil")
      wish(entry: printing(card("Named"), number: next_number))
      Lot.add!(account:, entry: wish(entry: printing(card("Named foil"), number: next_number), finish: "foil").entry)
    end

    let(:numbers) { (1..).each }

    def next_number = numbers.next.to_s

    def render(page) = [ page.total_count, page.matching_count, page.pagination, page.rows.map { [ it.name, it.owned, it.printing&.set&.code ] } ]

    it "runs the same number of queries with one and ten of each kind" do # AC-3.6
      one_of_each
      few = count_queries { render(list) }
      9.times { one_of_each }

      expect(count_queries { render(list) }).to eq(few)
    end
  end
end
