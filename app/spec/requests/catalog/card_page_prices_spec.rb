require "rails_helper"

# Spec 101 Stories 1, 3, 4 and 5 on the card page (AC-1.1 to AC-1.8, AC-3.1 to AC-3.5, AC-4.1, AC-4.5, AC-5.3, AC-5.5, AC-5.8): the
# price block in the item's body. Every example fixes the clock, so "Nov 12" doesn't turn into "Nov 12, 2026".
RSpec.describe "Card page: market price", type: :request do
  let(:user) { create(:user) }
  let(:set) { create(:catalog_set, code: "mh3", name: "Modern Horizons 3") }
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, set:, number: "214"), finishes:).entry }

  # Plain methods, not `let`s: a context overrides them by redefining, and the group stays under the helper limit.
  def finishes = %w[nonfoil foil]
  def nov12 = Date.new(2026, 11, 12)
  def today = Time.utc(2026, 12, 23, 12)

  around { |example| travel_to(today) { example.run } }

  # `user` is made first either way: an instance with no user sends every visitor to first-run setup. A visitor is an example
  # tagged `:visitor`.
  before do
    user
    sign_in_as(user) unless RSpec.current_example.metadata[:visitor]
  end

  def html = Nokogiri::HTML5(response.body)

  # The block's text with its whitespace squeezed, or nil when the page has no block.
  def block_text = html.at_css("section.c-price")&.text&.squish

  def statements_during
    statements = []
    collect = ->(*, payload) { statements << payload[:sql] unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(collect, "sql.active_record") { yield }
    statements
  end

  def seed_usd
    seed_market_price(card, 142, finish: "nonfoil")
    seed_market_price(card, 310, finish: "foil")
    finish_price_run(on: nov12)
  end

  describe "a priced printing" do
    before { seed_usd }

    it "shows each finish's price, the source line and the date (AC-1.1)", :aggregate_failures do
      get catalog_entry_path(card)

      expect(response).to have_http_status(:ok)
      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil $1.42", "Foil $3.10" ])
      expect(block_text).to include("TCGplayer market price via Scryfall · as of Nov 12")
      expect(html.at_css("section.c-price .c-section__title").text).to eq("Market price")
      expect(block_text).not_to include("not converted")
    end

    it "puts the block after the details and before the collector's stats (decision 8)", :aggregate_failures do
      get catalog_entry_path(card)

      order = html.css(".c-item__body > *").map { it["class"].to_s.split.first }
      expect(order.index("c-price")).to be < order.index("c-stats")
      expect(order.index("c-price")).to be > order.index("c-item__head")
    end

    it "shows the attribution text once and links the source's name with rel noopener (AC-1.4)", :aggregate_failures do
      get catalog_entry_path(card)

      expect(response.body.scan(CGI.escapeHTML(MTG::Scryfall::PriceQuotes.attribution)).size).to eq(1)
      link = html.at_css("section.c-price .c-price__source a")
      expect(link.text).to eq("Scryfall")
      expect(link["href"]).to eq("https://scryfall.com")
      expect(link["rel"]).to eq("noopener")
    end

    it "shows the same to a free account and to an admin (AC-1.3)", :aggregate_failures do
      get catalog_entry_path(card)
      first = block_text
      delete session_path
      sign_in_as(create(:admin))
      get catalog_entry_path(card)

      expect(block_text).to eq(first)
      expect(first).to include("Nonfoil $1.42")
    end

    it "lists an etched price after foil (AC-1.6)", :aggregate_failures do
      etched = create(:mtg_printing, entry: create(:catalog_entry, set:, number: "215"), finishes: %w[etched foil nonfoil]).entry
      seed_market_price(etched, 900, finish: "etched")
      seed_market_price(etched, 310, finish: "foil")
      get catalog_entry_path(etched)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil No price", "Foil $3.10", "Etched $9.00" ])
    end

    it "reads No price for a finish with none and still shows the others (AC-1.5)", :aggregate_failures do
      other = create(:mtg_printing, entry: create(:catalog_entry, set:, number: "216"), finishes:).entry
      seed_market_price(other, 310, finish: "foil")
      get catalog_entry_path(other)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil No price", "Foil $3.10" ])
      expect(html.at_css("section.c-price .c-price__amount.is-muted").text).to eq("No price")
    end

    it "shows no price block to a printing priced in no finish (AC-5.5)", :aggregate_failures do
      bare = create(:mtg_printing, entry: create(:catalog_entry, set:, number: "217"), finishes:).entry
      get catalog_entry_path(bare)

      expect(block_text).to include("No market price for this printing.")
      expect(html.css("section.c-price .c-price__row")).to be_empty
    end

    context "when the printing lists no finish" do
      def finishes = []

      it "reads No market price for this printing (AC-5.5)", :aggregate_failures do
        get catalog_entry_path(card)

        expect(block_text).to include("No market price for this printing.")
        expect(block_text).not_to include("as of")
      end
    end

    it "reads the stored date of the latest finished run, not the day a price was written", :aggregate_failures do
      finish_price_run(on: Date.new(2026, 12, 1))
      get catalog_entry_path(card)

      expect(block_text).to include("as of Dec 1")
    end

    context "when the run is of another year than today's" do
      def today = Time.utc(2027, 1, 5, 9)

      it "writes the year" do
        get catalog_entry_path(card)

        expect(block_text).to include("as of Nov 12, 2026")
      end
    end

    it "gives a visitor of a catalog that isn't open the sign-in page (AC-1.7)", :aggregate_failures do
      delete session_path
      get catalog_entry_path(card)

      expect(response).to redirect_to(new_session_path)
    end

    it "gives no price in the currency asked when the source has none, never another's (AC-3.2)", :aggregate_failures do
      user.account.update!(currency: "EUR")
      get catalog_entry_path(card)

      expect(block_text).to include("No market price for this printing.")
      expect(block_text).not_to include("$1.42")
    end
  end

  describe "the currency" do
    before do
      seed_usd
      seed_market_price(card, 130, finish: "nonfoil", currency: "EUR")
    end

    it "shows an EUR account the EUR series, labelled for it and with no sentence (AC-3.1)", :aggregate_failures do
      user.account.update!(currency: "EUR")
      get catalog_entry_path(card)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil €1.30", "Foil No price" ])
      expect(block_text).to include("Cardmarket price via Scryfall · as of Nov 12")
      expect(block_text).not_to include("Shown in")
      expect(block_text).not_to include("$")
    end

    it "shows a GBP account the USD price with its code and the sentence (AC-3.3)", :aggregate_failures do
      user.account.update!(currency: "GBP")
      get catalog_entry_path(card)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil $1.42 USD", "Foil $3.10 USD" ])
      expect(block_text).to include("Shown in US dollars; not converted to GBP.")
      expect(block_text).not_to include("£")
    end

    it "shows an account in USD the USD series, whatever the instance's default" do
      get catalog_entry_path(card)

      expect(block_text).to include("Nonfoil $1.42")
    end

    context "when a visitor reads an open catalog", :public_catalog, :visitor do
        it "reads the instance default currency, and says so without the converted clause (AC-3.5)", :aggregate_failures do
        allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("GBP", setting: "spec"))
        get catalog_entry_path(card)

        expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil $1.42 USD", "Foil $3.10 USD" ])
        expect(block_text).to include("Shown in US dollars.")
        expect(block_text).not_to include("converted")
      end

      it "reads the EUR series when the instance defaults to euros" do
        allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR", setting: "spec"))
        get catalog_entry_path(card)

        expect(block_text).to include("Nonfoil €1.30")
      end
    end
  end

  describe "an open catalog's visitor", :public_catalog, :visitor do
    before { seed_usd }

    it "sees the same prices, source line and date, and no account data is read (AC-1.2)", :aggregate_failures do
      statements = statements_during { get catalog_entry_path(card) }

      expect(response).to have_http_status(:ok)
      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil $1.42", "Foil $3.10" ])
      expect(block_text).to include("TCGplayer market price via Scryfall · as of Nov 12")
      expect(statements.grep(/"(lots|locations|decks|deck_proxies|accounts)"/)).to be_empty
    end
  end

  describe "a printing priced through its twin" do
    let(:japanese) { create(:mtg_printing, entry: create(:catalog_entry, set:, number: "5", language: "ja"), finishes:).entry }
    let(:english) { create(:mtg_printing, entry: create(:catalog_entry, set:, number: "5", language: "en"), finishes:).entry }

    before do
      finish_price_run(on: nov12, languages: "en,ja")
      seed_market_price(english, 300, finish: "foil")
    end

    it "shows the twin's price with the English printing line (AC-4.1)", :aggregate_failures do
      get catalog_entry_path(japanese)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil No price", "Foil $3.00" ])
      expect(block_text).to include("Price of the English printing, MH3 · 5")
      expect(block_text.scan("Price of the English printing").size).to eq(1)
    end

    it "shows the twin's price once, tagged, for an EUR account with a copied EUR price (AC-4.5)", :aggregate_failures do
      seed_market_price(english, 250, finish: "foil", currency: "EUR")
      seed_market_price(japanese, 250, finish: "foil", currency: "EUR")
      user.account.update!(currency: "EUR")
      get catalog_entry_path(japanese)

      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil No price", "Foil €2.50" ])
      expect(block_text.scan("Price of the English printing").size).to eq(1)
    end

    it "runs no statement for the twin's set when the quick add's re-render came without its set", :aggregate_failures do
      create(:lot, account: user.account, entry: japanese, quantity: 9_999)
      create(:lot, account: user.account, entry: english, quantity: 9_999)
      set_statements = ->(entry) { statements_during { post catalog_entry_quick_add_path(entry) }.grep(/FROM "catalog_sets"/).size }

      with_twin = set_statements.(japanese)

      expect(block_text).to include("Price of the English printing, MH3 · 5")
      expect(with_twin).to eq(set_statements.(english))
    end
  end

  describe "when there is nothing to read" do
    it "says prices haven't been loaded when a registered source has no finished refresh (AC-5.3)", :aggregate_failures do
      seed_market_price(card, 142)
      get catalog_entry_path(card)

      expect(response).to have_http_status(:ok)
      expect(block_text).to include("Market prices haven't been loaded yet.")
      expect(html.css("section.c-price .c-price__row")).to be_empty
    end

    it "says prices haven't been loaded for a source registered and never synced, and raises nothing", :aggregate_failures do
      get catalog_entry_path(card)

      expect(response).to have_http_status(:ok)
      expect(block_text).to include("Market prices haven't been loaded yet.")
    end

    it "shows no block, no note and no error for a type with no registered source (AC-5.8)", :aggregate_failures do
      unregister_price_source
      get catalog_entry_path(card)

      expect(response).to have_http_status(:ok)
      expect(html.at_css("section.c-price")).to be_nil
      expect(response.body).not_to include("Market price")
    end
  end

  describe "the quick add's refused re-render (AC-1.8)" do
    it "shows the same block at 422", :aggregate_failures do
      seed_usd
      create(:lot, account: user.account, entry: card, quantity: 9_999)
      post catalog_entry_quick_add_path(card)

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.css("section.c-price .c-price__row").map { it.text.squish }).to eq([ "Nonfoil $1.42", "Foil $3.10" ])
      expect(block_text).to include("TCGplayer market price via Scryfall · as of Nov 12")
    end
  end
end
