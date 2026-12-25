require "rails_helper"

# Spec 101 decision 1, FR-1, FR-2, AC-1.3, AC-3.6, AC-6.1 to AC-6.4, AC-6.7: the guards under the price display. The card page, the
# collection table and the Wishlist in each sort (spec 124 AC-3.2) read prices from the prices file in a bounded number of statements;
# no statement reaches across the primary and the prices files; a view runs no statement of the reader's; no network call is made; and
# nothing in the display reads who is asking beyond the currency a controller passes in. Every example fixes the clock.
RSpec.describe "The price display's guards", type: :request do
  def prices_only = %w[current_prices price_sources price_series price_refresh_runs price_changes]
  def primary_only = %w[catalog_entries catalog_sets lots locations accounts users catalog_identities wishes]

  let(:user) { create(:user) }
  let(:set) { create(:catalog_set, code: "mh3", name: "Modern Horizons 3") }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  before do
    sign_in_as(user)
    user.update!(collection_view: "table")
  end

  def printing(language: "en", number: "214")
    create(:mtg_printing, entry: create(:catalog_entry, identity:, name: identity.name, set:, number:, language:), finishes: %w[nonfoil foil]).entry
  end

  # A Japanese printing and its priced English twin, and an English printing with its own price, each held in a lot, and a lot of a
  # printing with no price, so the page needs the twin lookup, the price rows and the series.
  def stock
    english = printing
    [ "nonfoil", "foil" ].each { |finish| seed_market_price(english, finish == "foil" ? 310 : 142, finish:) }
    japanese = printing(language: "ja", number: "5")
    seed_market_price(printing(number: "5"), 300, finish: "foil")
    finish_price_run(on: Date.new(2026, 11, 12), languages: "en,ja")
    [ english, japanese ].each { |entry| create(:lot, account: user.account, entry:, finish: "foil") }
    create(:lot, account: user.account, entry: printing(number: "77"), finish: "nonfoil")
    japanese
  end

  def record
    recorder = StatementRecorder.new
    ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { yield }
    recorder.statements
  end

  # A wish for the Japanese printing (priced through its twin), one for an English printing with any finish and one for any
  # printing, so the Wishlist reads every kind of price.
  def wish_list(japanese)
    create(:wish, account: user.account, entry: japanese, finish: "foil", max_price_cents: 500)
    create(:wish, account: user.account, entry: identity.entries.where(language: "en", number: "214").sole)
    create(:wish, account: user.account, identity:)
  end

  # Every price page the display has: the card page (Japanese, priced through its twin), the table, the bulk table, the two
  # refusals that re-render them, and the Wishlist in each sort.
  def price_pages(japanese)
    wish_list(japanese)
    post collection_selection_path
    create(:lot, account: user.account, entry: japanese, quantity: 9_999)
    {
      "the card page" => -> { get catalog_entry_path(japanese) },
      "the table" => -> { get collection_path(view: "table") },
      "the bulk table" => -> { get collection_path(bulk: 1) },
      "the refused quick add" => -> { post catalog_entry_quick_add_path(japanese) },
      "the refused bulk action" => -> { patch collection_selection_path, params: { go: "remove", shown_ids: user.account.lots.ids, ticked_ids: [] } },
      "the wish list by name" => -> { get wishes_path(sort: "name") },
      "the wish list by market price" => -> { get wishes_path(sort: "market") },
      "the wish list, newest first" => -> { get wishes_path(sort: "newest") }
    }
  end

  def mentions?(sql, tables) = tables.any? { |table| sql.match?(/\b#{table}\b/) }

  describe "the two files" do
    it "never meet in one statement, and the prices file's statements are a handful (AC-6.1, FR-1, FR-2)", :aggregate_failures do
      price_pages(stock).each do |name, request|
        statements = record { request.call }
        prices, primary = statements.partition { |statement| statement.database == "prices" }

        expect(prices).not_to be_empty, "#{name}: no statement ran on the prices file, so the guard checks nothing"
        expect(prices.map(&:sql).select { |sql| mentions?(sql, primary_only) }).to be_empty, "#{name}: a prices statement names a primary table"
        expect(primary.map(&:sql).select { |sql| mentions?(sql, prices_only) }).to be_empty, "#{name}: a primary statement names a prices table"
        expect(statements.map(&:sql).grep(/\b(ATTACH|DETACH)\b/i)).to be_empty, "#{name}: a statement attaches a file"
        expect(prices.size).to be <= 4, "#{name}: #{prices.map(&:sql)}"
      end
    end

    it "runs the subquery over the refresh runs inside the prices file (AC-6.1)", :aggregate_failures do
      table = price_pages(stock).fetch("the table")
      statements = record { table.call }
      runs = statements.select { |statement| statement.sql.match?(/\bprice_refresh_runs\b/) }

      expect(runs.size).to eq(1)
      expect(runs.sole.sql).to match(/\(SELECT MAX\(/i)
      expect(runs.sole.database).to eq("prices")
    end

    it "makes no network call, and the pages render (AC-6.4)", :aggregate_failures do
      price_pages(stock).each_value do |request|
        request.call

        expect(response.status).to be_in([ 200, 422 ])
      end
      expect(WebMock).not_to have_requested(:any, /.*/)
    end
  end

  describe "the views" do
    it "run no statement on the prices file once rendering begins, and none at all in the price block and the note (FR-2, AC-6.2)", :aggregate_failures do
      price_pages(stock).each do |name, request|
        statements = record { request.call }

        expect(statements.select(&:rendering)).not_to be_empty, "#{name}: nothing ran during rendering, so the recorder saw no render"
        expect(statements.select { |statement| statement.rendering && statement.database == "prices" }.map(&:sql)).to be_empty, name
        expect(statements.select(&:in_price_view).map(&:sql)).to be_empty, name
      end
    end

    it "run no statement when the reader is read: its lookups are plain reads (FR-2)", :aggregate_failures do
      japanese = stock
      lot = user.account.lots.where(entry: japanese).first || create(:lot, account: user.account, entry: japanese, finish: "foil")
      lot.entry.association(:set).load_target
      reader = Prices::Reader.read([ [ lot.entry, "foil" ] ], currency: "USD")

      statements = record do
        reader.reading(lot.entry, "foil")
        reader.reading(lot.entry, "nonfoil")
        reader.offered?
        reader.loaded?
        reader.notes
      end

      expect(statements).to be_empty
      expect(reader.reading(lot.entry, "foil").twin).to be_present
    end

    it "have a reader that runs at most five statements, the twin lookup in the primary and the rest in the prices file (FR-1)", :aggregate_failures do
      japanese = stock

      statements = record { Prices::Reader.read([ [ japanese, "foil" ], [ japanese, "nonfoil" ] ], currency: "USD") }

      expect(statements.size).to be <= 5
      expect(statements.map(&:database).tally).to eq("primary" => 1, "prices" => 4)
    end

    it "add at most five statements to a page over what it runs when no source prices the kind (FR-1)", :aggregate_failures do
      pages = price_pages(stock).slice("the card page", "the table", "the refused quick add")
      with_source = pages.transform_values { |request| record { request.call }.size }
      unregister_price_source
      without_source = pages.transform_values { |request| record { request.call }.size }

      expect(with_source.merge(without_source) { |_, with, without| with - without }.values).to all(be_between(1, 5))
    end
  end

  describe "who is asking" do
    # Comments are left out: the reader's own say, correctly, that it never reads `Current.account`.
    def forbidden = /currency_unit|Current\.account|hosted_paid_allowed|admin\?|\.role\b/

    def files
      %w[app/models/prices/reader.rb app/models/prices/reading.rb app/helpers/market_price_helper.rb app/views/catalog/entries/_price.html.erb
         app/views/collections/_price_note.html.erb app/views/collections/_table.html.erb app/views/collections/_lot_cells.html.erb
         app/models/wish/market_prices.rb app/views/wishes/_prices.html.erb].map { Rails.root.join(it) }
    end

    def code_of(file) = file.read.gsub(/<%#.*?%>/m, "").lines.grep_v(/\A\s*#/).join

    it "names no currency unit, account, role or hosted setting in the reader, its caller for wishes, the helper and the price views (AC-1.3, AC-3.6)", :aggregate_failures do
      expect(files).to all(exist)
      expect(files.select { |file| code_of(file).match?(forbidden) }.map { it.relative_path_from(Rails.root).to_s }).to be_empty
    end

    it "has a pattern that flags each name and leaves an ARIA role alone, so the guard can fail" do
      flagged = [ "Current.account.currency", "number_to_currency(x, unit: currency_unit)", "hosted_paid_allowed?", "user.admin?", "membership.role" ]

      expect(flagged.reject { it.match?(forbidden) } + [ 'role="status"', "c-price__row" ].select { it.match?(forbidden) }).to be_empty
    end
  end
end
