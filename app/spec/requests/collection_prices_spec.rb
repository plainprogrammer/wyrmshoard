require "rails_helper"

# Spec 101 Story 2 and the table's parts of Stories 3 to 5 (AC-2.1 to AC-2.7, AC-3.1, AC-3.4, AC-4.2, AC-5.2, AC-5.3, AC-5.8, AC-5.11,
# AC-6.8): the Market column, the note under the table and the price in the phone line. Every example fixes the clock.
RSpec.describe "Collection table: market price", type: :request do
  let(:user) { create(:user) }
  let(:set) { create(:catalog_set, code: "mh3", name: "Modern Horizons 3") }
  let(:nov12) { Date.new(2026, 11, 12) }

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  before { sign_in_as(user) }

  def own(name = "Lightning Bolt", **options) = owned_printing(name, account: user.account, set:, number: "214", **options)
  def page_html = Nokogiri::HTML5(response.body)
  def rows = page_html.css("table.c-table tbody tr")
  def header_labels = page_html.css("table.c-table thead th").map { it.text.squish }

  # The Market cell of each row, found through the header so bulk mode's checkbox column doesn't move it.
  def market_cells
    index = header_labels.index("Market")
    rows.map { |row| row.css("td")[index] }
  end

  def market_texts = market_cells.map { it.text.squish }
  def notes = page_html.css("p.c-price__note").map { it.text.squish }

  def statements_during
    statements = []
    collect = ->(*, payload) { statements << payload[:sql] unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(collect, "sql.active_record") { yield }
    statements
  end

  def price(lot, cents, finish: lot.finish || "nonfoil", **options) = seed_market_price(lot.entry, cents, finish:, **options)

  describe "the column" do
    let(:nonfoil) { own(finish: "nonfoil", condition: "near_mint") }
    let(:foil) { create(:lot, account: user.account, entry: nonfoil.entry, finish: "foil", condition: "lightly_played") }

    before do
      price(nonfoil, 142)
      price(nonfoil, 310, finish: "foil")
      finish_price_run(on: nov12)
    end

    it "is headed Market, after Paid, and hides on a phone with the other optional columns (AC-2.3)", :aggregate_failures do
      nonfoil
      get collection_path(view: "table")

      expect(header_labels).to eq([ "Name", "Set", "Language", "Finish", "Condition", "Qty", "Paid", "Market", "Actions" ])
      header = page_html.css("table.c-table thead th").find { it.text.squish == "Market" }
      expect(header["class"].split).to contain_exactly("is-num", "is-opt", "c-table__market")
      expect(market_cells.map { it["class"].split }).to all(contain_exactly("is-num", "is-opt", "c-table__market"))
    end

    it "shows each row the price of its own finish, whatever its condition (AC-2.1)", :aggregate_failures do
      nonfoil
      foil
      get collection_path(view: "table", sort: "condition")

      expect(rows.map { |row| row.css("td")[3].text.squish }).to eq([ "Nonfoil", "Foil" ])
      expect(market_texts).to eq([ "$1.42", "$3.10" ])
    end

    it "shows one copy's price for a row of three (AC-2.6)", :aggregate_failures do
      nonfoil.update!(quantity: 3)
      get collection_path(view: "table")

      expect(market_texts).to eq([ "$1.42" ])
      expect(response.body).not_to include("$4.26")
    end

    it "reads a dash for a lot with no finish and for a finish with no price (AC-2.2)", :aggregate_failures do
      nonfoil
      create(:lot, account: user.account, entry: nonfoil.entry, finish: nil, condition: "damaged")
      create(:lot, account: user.account, entry: nonfoil.entry, finish: "etched", condition: "heavily_played")
      get collection_path(view: "table", sort: "condition")

      expect(market_texts.sort).to eq([ "$1.42", "—", "—" ])
      expect(market_cells.select { it.text.squish == "—" }.map { it["class"].split }).to all(include("is-muted"))
    end

    it "gives the source and date once in a note under the table (AC-2.3)", :aggregate_failures do
      nonfoil
      foil
      get collection_path(view: "table")

      expect(notes).to eq([ "TCGplayer market price via Scryfall · as of Nov 12" ])
      expect(page_html.at_css("table.c-table + p.c-price__note, .c-collection > p.c-price__note")).to be_present
      expect(page_html.at_css("p.c-price__note a")["rel"]).to eq("noopener")
    end

    it "puts the price in the phone line after the language and before the place, and adds nothing for a row with no price (AC-2.4)", :aggregate_failures do
      nonfoil.update!(location: create(:location, account: user.account, name: "Binder"))
      create(:lot, account: user.account, entry: nonfoil.entry, finish: "etched", condition: "heavily_played", location: nonfoil.location)
      get collection_path(view: "table", sort: "condition")

      lines = page_html.css(".c-table__sub").map { it.text.squish }
      expect(lines).to contain_exactly("MH3 · 214 · Nonfoil · NM · EN · $1.42 · Binder", "MH3 · 214 · Etched · HP · EN · Binder")
    end

    it "shows the same prices in bulk mode (AC-2.5)", :aggregate_failures do
      nonfoil
      foil
      get collection_path(bulk: 1, sort: "condition")

      expect(page_html.at_css("form#bulk")).to be_present
      expect(market_texts).to eq([ "$1.42", "$3.10" ])
      expect(notes).to eq([ "TCGplayer market price via Scryfall · as of Nov 12" ])
    end

    it "shows the prices again when a bulk action is refused for nothing selected (AC-2.5)", :aggregate_failures do
      lot = nonfoil
      post collection_selection_path
      patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ], ticked_ids: [], header_toggled: "0" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(market_texts).to eq([ "$1.42" ])
      expect(notes).to eq([ "TCGplayer market price via Scryfall · as of Nov 12" ])
    end

    it "shows the prices again when a used Undo is refused (AC-2.5)", :aggregate_failures do
      removed = foil
      nonfoil
      post collection_selection_path
      patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ removed.id ], ticked_ids: [ removed.id ], header_toggled: "0" }
      post collection_bulk_removals_path
      follow_redirect!
      action = page_html.at_css(".c-status form.c-status__action")["action"]
      post action, params: { return_to: collection_path(bulk: 1) }
      post action, params: { return_to: collection_path(bulk: 1) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(market_texts).to contain_exactly("$1.42", "$3.10")
    end

    it "shows no price in the grid and reads none (AC-2.7)", :aggregate_failures do
      nonfoil
      statements = statements_during { get collection_path(view: "grid") }

      expect(response).to have_http_status(:ok)
      expect(page_html.at_css("main").text).not_to include("$1.42")
      expect(page_html.css("p.c-price__note")).to be_empty
      expect(statements.grep(/"(current_prices|price_sources|price_series|price_refresh_runs)"/)).to be_empty
    end

    it "does not run a statement of the reader's while the table renders its rows, only the reader's own (AC-6.3)", :aggregate_failures do
      nonfoil
      foil
      statements = statements_during { get collection_path(view: "table") }

      expect(statements.grep(/FROM "current_prices"/).size).to eq(1)
      expect(statements.grep(/"(lots|catalog_entries|accounts)".*"(current_prices|price_sources)"|"(current_prices|price_sources)".*"(lots|catalog_entries|accounts)"/)).to be_empty
    end

    it "is a 404 for another account's lot, as before (AC-6.8)" do
      other = owned_printing(account: create(:user).account)
      get edit_lot_path(other)

      expect(response).to have_http_status(:not_found)
    end

    it "does not show a price of another account's lot or the others' rows" do
      other = owned_printing("Opt", account: create(:user).account)
      price(other, 999)
      nonfoil
      get collection_path(view: "table")

      expect(response.body).not_to include("$9.99")
    end
  end

  describe "the currency" do
    let(:lot) { own(finish: "nonfoil") }

    before do
      price(lot, 142)
      price(lot, 130, currency: "EUR")
      finish_price_run(on: nov12)
    end

    it "reads an EUR account's rows from the EUR series, with its label (AC-3.1)", :aggregate_failures do
      user.account.update!(currency: "EUR")
      get collection_path(view: "table")

      expect(market_texts).to eq([ "€1.30" ])
      expect(notes).to eq([ "Cardmarket price via Scryfall · as of Nov 12" ])
    end

    it "reads a GBP account's rows in US dollars with the code, and says so once (AC-3.4)", :aggregate_failures do
      user.account.update!(currency: "GBP")
      create(:lot, account: user.account, entry: lot.entry, finish: "nonfoil", condition: "damaged")
      get collection_path(view: "table")

      expect(market_texts).to eq([ "$1.42 USD", "$1.42 USD" ])
      expect(notes.join(" ").scan("Shown in US dollars; not converted to GBP.").size).to eq(1)
    end
  end

  describe "a printing priced through its twin" do
    it "shows a Japanese foil lot the English printing's price, tagged (AC-4.2)", :aggregate_failures do
      japanese = own("Lightning Bolt", language: "ja", finish: "foil", location: create(:location, account: user.account, name: "Binder"))
      english = create(:mtg_printing, entry: create(:catalog_entry, set:, number: "214", language: "en", identity: japanese.entry.identity)).entry
      seed_market_price(english, 300, finish: "foil")
      finish_price_run(on: nov12, languages: "en,ja")
      get collection_path(view: "table")

      expect(market_texts).to eq([ "$3.00 English printing" ])
      expect(market_cells.sole.at_css(".c-price__tag").text).to eq("English printing")
      expect(page_html.css(".c-table__sub").map { it.text.squish }).to eq([ "MH3 · 214 · Foil · JA · $3.00 English printing · Binder" ])
    end
  end

  describe "when there is nothing to show" do
    let(:lot) { own(finish: "nonfoil") }

    it "says prices haven't been loaded, and every cell reads a dash, with no finished run (AC-5.3)", :aggregate_failures do
      price(lot, 142)
      get collection_path(view: "table")

      expect(response).to have_http_status(:ok)
      expect(market_texts).to eq([ "—" ])
      expect(notes).to eq([ "Market prices haven't been loaded yet." ])
    end

    it "still shows the column and a note for lots that all have no finish (AC-5.11)", :aggregate_failures do
      finish_price_run(on: nov12)
      create(:lot, account: user.account, entry: lot.entry, finish: nil, condition: "damaged")
      lot.destroy!
      get collection_path(view: "table")

      expect(header_labels).to include("Market")
      expect(market_texts).to eq([ "—" ])
      expect(notes).not_to be_empty
    end

    it "shows no column and no note for a type with no registered source (AC-5.8)", :aggregate_failures do
      lot
      unregister_price_source
      get collection_path(view: "table")

      expect(response).to have_http_status(:ok)
      expect(header_labels).not_to include("Market")
      expect(page_html.css("p.c-price__note")).to be_empty
      expect(page_html.css(".c-table__sub").map { it.text.squish }).to eq([ "MH3 · 214 · Nonfoil · EN" ])
    end
  end
end
