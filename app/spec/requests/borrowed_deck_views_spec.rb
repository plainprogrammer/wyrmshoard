require "rails_helper"

# Spec 142 Story 3: a deck with borrowed cards, on the deck page, the Decks page, Check deck, the card page, and nowhere in
# the borrower's own collection. Story 8's reading side: nobody else sees them in a deck.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, both its people, the deck and the card every example starts from
RSpec.describe "Borrowed copies in the borrower's deck", type: :request do
  let(:members) { household_of_two }
  let(:owner) { members.first }
  let(:member) { members.last }
  let(:account) { member.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }
  let(:bolt) { printing("Lightning Bolt") }

  def html = Nokogiri::HTML5(response.body)

  def printing(name, **attributes)
    entry = create(:catalog_entry, name:, **attributes)
    create(:mtg_printing, entry:, faces: [ { "name" => name, "type_line" => "Instant", "mana_cost" => "{R}", "image_uris" => {} } ])
    create(:mtg_card, identity: entry.identity, mana_value: 1.0)
    entry
  end

  def lend(zone = "main", entry: bolt, quantity: 2, in_deck: deck) = lend_to_zone(member, in_deck, zone, entry:, quantity:)
  def own(quantity = 1, zone: "main", entry: bolt) = create_lot_in_zone(deck, zone, entry:, quantity:)
  def proxy(quantity = 1, zone: "main", entry: bolt) = create(:deck_proxy, zone: deck.zone(zone), account:, entry:, quantity:)

  def zone_section(name) = html.css("section.c-zone").find { it.at_css("h2").text == name }
  def heads(table) = table.css("thead th").map { it.text.squish }
  def cells(row) = row.css("td").map { it.text.squish }
  def check_lines = html.css(".c-deckcheck__row").map { it.css("span").map { |span| span.text.squish } }

  before { sign_in_as(member) }

  describe "the deck page (AC-3.1, AC-3.3)" do
    before do
      own(1)
      lend(quantity: 2)
      proxy(1)
    end

    it "shows the three counts apart, with the zone's and the deck's totals", :aggregate_failures do
      get deck_path(deck)
      main = zone_section("Main")

      expect(html.at_css(".c-item__type").text).to eq("Modern · 4 cards · 1 owned · 2 borrowed · 1 proxy")
      expect(main.at_css(".c-section__count").text).to eq("4 cards · 1 owned · 2 borrowed · 1 proxy")
      expect(heads(main.at_css("table"))).to eq([ "Card", "Cost", "Owned", "Borrowed", "Proxy", "Total", "Actions" ])
      row = main.css("tbody tr:not(.c-zone__group)").sole
      expect(cells(row).values_at(2, 3, 4, 5)).to eq([ "1", "Borrowed 2", "Proxy 1", "4" ])
      expect(row.at_css(".c-table__sub .c-borrowed").text).to eq("Borrowed 2")
      expect(main.at_css(".c-zone__groupcount").text).to eq("4")
      expect(main.at_css(".c-zone__group th")["colspan"]).to eq("7")
      expect(main.at_css("table")["class"].split).to include("c-table--borrowed")
    end

    it "draws the Borrowed column in every zone that has a table, a dash for none, and no count of none in a zone's head", :aggregate_failures do
      own(1, zone: "sideboard", entry: printing("Opt"))

      get deck_path(deck)
      side = zone_section("Sideboard")

      expect(heads(side.at_css("table"))).to include("Borrowed")
      expect(cells(side.css("tbody tr:not(.c-zone__group)").sole)[3]).to eq("–")
      expect(side.at_css(".c-section__count").text).to eq("1 card · 1 owned · 0 proxy")
    end

    it "says \"borrowed\" beside \"owned\" and \"proxy\" in the shape panel", :aggregate_failures do
      get deck_path(deck)
      panel = html.at_css(".c-deck__shape")

      expect(panel.css(".c-curve__legend li").map { it.text.squish }).to eq([ "Owned 1", "Borrowed 2", "Proxy 1" ])
      expect(panel.at_css(".c-curve__borrowed")["style"]).to eq("--borrowed:2;--max:4")
      expect(panel.at_css(".c-curve [role=img]")["aria-label"]).to include("(1 owned, 2 borrowed, 1 proxy)")
      expect(panel.css(".c-types__proxy span").map(&:text)).to eq([ "2 borrowed", "1 proxy" ])
    end

    it "has no Borrowed column, count, tag or legend entry in a deck with none (AC-3.3)", :aggregate_failures do
      other = create(:deck, account:, name: "Plain")
      create_lot_in_zone(other, "main", entry: bolt, quantity: 1)
      create(:deck_proxy, zone: other.zone("main"), account:, entry: bolt)

      get deck_path(other)

      expect(response.body).not_to match(/borrowed/i)
      expect(heads(zone_section("Main").at_css("table"))).to eq([ "Card", "Cost", "Owned", "Proxy", "Total", "Actions" ])
      expect(zone_section("Main").at_css(".c-zone__group th")["colspan"]).to eq("6")
    end
  end

  describe "the Decks page (AC-3.2)" do
    it "counts borrowed copies in Cards and apart from Owned", :aggregate_failures do
      own(1)
      lend(quantity: 2)
      create(:deck, account:, name: "Plain")

      get decks_path

      expect(html.at_css(".c-pagehead__stats").text.squish).to eq("2 decks · 3 cards")
      expect(heads(html.at_css(".c-decks table"))).to eq([ "Deck", "Format", "Cards", "Owned", "Borrowed", "Actions" ].insert(5, "Proxy"))
      rows = html.css(".c-decks tbody tr")
      expect(cells(rows.first).values_at(2, 3, 4)).to eq(%w[3 1] + [ "Borrowed 2" ])
      expect(cells(rows.last)[4]).to eq("–")
      expect(rows.first.at_css(".c-table__sub").text.squish).to eq("Modern · 1 owned Borrowed 2")
    end

    it "has no Borrowed column with none" do
      own(1)

      get decks_path

      expect(heads(html.at_css(".c-decks table"))).to eq([ "Deck", "Format", "Cards", "Owned", "Proxy", "Actions" ])
    end
  end

  describe "Check deck (AC-3.4)" do
    it "names borrowed and proxy copies of one zone", :aggregate_failures do
      lend(quantity: 2)
      proxy(1)

      get deck_check_path(deck)

      expect(check_lines).to include([ "Copies and proxy", "Lightning Bolt in Main: 2 borrowed, 1 proxy." ])

      own(1)
      get deck_check_path(deck)

      expect(check_lines).to include([ "Copies and proxy", "Lightning Bolt in Main: 1 owned, 2 borrowed, 1 proxy." ])
    end

    it "words the pass line for copies in a deck with borrowed ones" do
      lend(quantity: 2)

      get deck_check_path(deck)

      expect(check_lines.last).to eq([ "Pass", "No card has both copies and proxies in one zone." ])
    end
  end

  describe "the own card page (AC-3.5)" do
    def stats = html.css(".c-stats .c-stat").map { [ it.at_css("dt").text, it.at_css("dd").text ] }
    def in_decks = html.at_css("#in-decks")

    it "counts no borrowed copy in Owned, In decks or Free to use, and lists its deck and zone with a Borrowed column", :aggregate_failures do
      own(1)
      create(:lot, account:, entry: bolt, quantity: 3)
      lend("sideboard", quantity: 2)

      get catalog_entry_path(bolt)

      expect(stats).to eq([ [ "Owned", "4" ], [ "In decks", "1" ], [ "Free to use", "3" ] ])
      expect(heads(in_decks.at_css("table"))).to eq([ "Deck", "Zone", "Owned", "Borrowed", "Proxy" ])
      expect(in_decks.css("tbody tr").map { cells(it).values_at(1, 2, 3, 4) }).to eq([ [ "Main", "1", "—", "—" ], [ "Sideboard", "0", "2", "—" ] ])
      expect(in_decks.at_css(".c-section__count").text).to eq("1 copy in 1 deck")
    end

    it "lists a deck that holds only borrowed copies of the card", :aggregate_failures do
      lend(quantity: 2)

      get catalog_entry_path(bolt)

      expect(stats.map(&:last)).to eq(%w[0 0 0])
      expect(in_decks.css("tbody tr").map { cells(it).values_at(2, 3) }).to eq([ [ "0", "2" ] ])
      expect(in_decks.at_css(".c-empty")).to be_nil
    end

    it "has no Borrowed column with none" do
      own(1)

      get catalog_entry_path(bolt)

      expect(heads(in_decks.at_css("table"))).to eq([ "Deck", "Zone", "Owned", "Proxy" ])
    end
  end

  describe "the borrower's own collection (AC-3.6)" do
    before do
      create(:lot, account:, entry: printing("Opt"), quantity: 1)
      lend(quantity: 2)
    end

    it "holds no borrowed copy in the table, the grid or bulk mode, and counts none", :aggregate_failures do
      post collection_selection_path
      [ collection_path(view: "table"), collection_path(view: "grid"), collection_path(bulk: 1) ].each do |path|
        get path

        expect(response).to have_http_status(:ok), path
        expect(html.at_css("main").text).to include("Opt"), path
        expect(html.at_css("main").text).not_to include("Lightning Bolt"), path
        expect(html.at_css(".c-pagehead__stats").text.squish).to start_with("1 "), path
      end
    end

    it "holds none in the collection's export", :aggregate_failures do
      get collection_export_path, params: drawn_for_own

      expect(JSON.parse(response.body)["lots"].map { it["quantity"] }).to eq([ 1 ])
      expect(response.body).to include("Opt")
      expect(response.body).not_to include("Lightning Bolt")
    end
  end

  describe "another member (FR-3, AC-8.4)" do
    it "sees no borrowed copy of mine in any deck", :aggregate_failures do
      lend(quantity: 2)
      theirs = create(:deck, account: owner.account, name: "Theirs")
      delete session_path
      sign_in_as(owner)

      get deck_path(deck)
      expect(response).to have_http_status(:not_found)

      [ decks_path, deck_path(theirs), catalog_entry_path(bolt) ].each do |path|
        get path

        expect(html.at_css(".c-borrowed")).to be_nil, path
        expect(response.body).not_to include("Izzet Tempo"), path
      end
    end
  end

  describe "loans read in a fixed number of statements" do
    def paths = [ deck_path(deck), decks_path, catalog_entry_path(bolt), deck_check_path(deck) ]

    def queries
      paths.map do |path|
        get path # warm
        count_queries { get path }.tap { expect(response).to have_http_status(:ok) }
      end
    end

    it "runs the same statements for one loan as for many, on the deck page, the Decks page, the card page and the check" do
      create(:deck_proxy, zone: deck.zone("main"), account:, entry: printing("Spell Pierce"))
      lend(quantity: 1)
      one = queries

      %w[main sideboard considering].each { |zone| lend(zone, entry: printing("Card in #{zone}"), quantity: 1) }
      lend("sideboard", quantity: 1)
      lend(quantity: 1, in_deck: create(:deck, account:, name: "Other"))

      expect(queries).to eq(one)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
