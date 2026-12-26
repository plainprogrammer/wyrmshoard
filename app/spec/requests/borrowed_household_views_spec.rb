require "rails_helper"

# Spec 142 Story 4: what the household collection shows of borrowed copies. It names the borrower ("Borrowed by <name>")
# wherever a place is written, and nothing of the borrower's deck or zone.
RSpec.describe "Borrowed copies in the household collection", type: :request do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:identity) { create(:catalog_identity, name: "Sol Ring") }
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, identity:, name: "Sol Ring")).entry }
  let(:deck) { create(:deck, account: member.account, name: "Secret Brew") }

  before do
    sign_in_as(member)
    use_household_collection(member)
  end

  def html = Nokogiri::HTML5(response.body)

  def place(name) = shared.locations.find_by(name:) || create(:location, account: shared, name:)

  def own(quantity, location = nil, entry: card) = create(:lot, account: shared, entry:, quantity:, location:)

  # Lends +count+ of +lot+ to the member, for a zone of their own deck, by the write that makes a loan.
  def borrow(lot, count, zone: "main")
    Loan::Borrowing.new(household: shared, borrower: member, zone: deck.zone(zone), picks: [ [ lot, count ] ]).call!
    shared.loans.order(:id).last
  end

  def table_places = html.css("table.c-table--collection tbody td.c-table__place").map { it.text.squish }
  def filter_options = html.css("select[name=location] option").map { it.text.squish }
  def main_text = html.at_css("main").text.squish

  describe "the table and the card page (AC-4.1)" do
    before do
      own(1, place("Attic"))
      own(1, place("Closet"))
      borrow(own(3, place("Binder")), 2)
    end

    it "reads Borrowed by <name> in the table and names no deck or zone", :aggregate_failures do
      get collection_path(view: "table")

      expect(table_places).to include("Borrowed by Sam")
      expect(html.css(".c-table__sub").map { it.text.squish }).to include(end_with("· Borrowed by Sam"))
      expect(response.body).not_to include("Secret Brew")
      expect(response.body).not_to include("›")
    end

    it "reads it on the card page, ordered as that text among places", :aggregate_failures do
      get catalog_entry_path(card)

      places = html.css("#copies tbody .c-table__place-name").map { it.text.squish }
      expect(places).to eq([ "Attic", "Binder", "Borrowed by Sam", "Closet" ])
      expect(response.body).not_to include("Secret Brew")
    end
  end

  describe "the card page's stats (AC-4.2)" do
    def strip = html.css("dl.c-stats .c-stat").to_h { [ it.at_css("dt").text, it.at_css("dd").text ] }
    def strip_classes = html.at_css("dl.c-stats")["class"].split

    it "adds up: Owned is In decks, Free to use and Borrowed", :aggregate_failures do
      create_lot_in_zone(create(:deck, account: shared), "main", entry: card, quantity: 1)
      borrow(own(5), 2)

      get catalog_entry_path(card)

      expect(strip).to eq("Owned" => "6", "In decks" => "1", "Free to use" => "3", "Borrowed" => "2")
      expect(strip_classes).to include("c-stats--four")
      expect(strip_classes).not_to include("c-stats--three")
    end

    it "has no Borrowed stat and the three columns at 0", :aggregate_failures do
      own(2)

      get catalog_entry_path(card)

      expect(strip).to eq("Owned" => "2", "In decks" => "0", "Free to use" => "2")
      expect(strip_classes).to include("c-stats--three")
      expect(strip_classes).not_to include("c-stats--four")
    end
  end

  describe "a household with no place and no deck (AC-4.7)" do
    before { borrow(own(2), 1) }

    it "shows the place column and the Borrowed filter", :aggregate_failures do
      get collection_path(view: "table")

      expect(table_places).to contain_exactly("No location", "Borrowed by Sam")
      expect(filter_options).to eq([ "All locations", "No location", "Borrowed" ])
    end

    it "shows both in bulk mode, with no Move to…", :aggregate_failures do
      get collection_path(bulk: 1)

      expect(table_places).to contain_exactly("No location", "Borrowed by Sam")
      expect(filter_options).to eq([ "All locations", "No location", "Borrowed" ])
      expect(main_text).not_to include("Move to…")
    end

    it "offers the filter on the grid too" do
      get collection_path(view: "grid")

      expect(filter_options).to eq([ "All locations", "No location", "Borrowed" ])
    end
  end

  describe "the Borrowed filter (AC-4.5)" do
    def other = @other ||= create(:mtg_printing, entry: create(:catalog_entry, name: "Arcane Signet")).entry

    before do
      borrow(own(2, place("Binder")), 1)
      own(1, entry: other)
    end

    it "shows exactly the borrowed lots, in the table and the grid", :aggregate_failures do
      get collection_path(view: "table", location: "borrowed")

      expect(table_places).to eq([ "Borrowed by Sam" ])
      expect(html.at_css("select[name=location] option[selected]").text).to eq("Borrowed")
      expect(html.at_css(".c-filterbar__count").text.squish).to eq("1 of 3 items")

      get collection_path(view: "grid", location: "borrowed")

      expect(html.css(".c-tile__name").map { it.text.squish }).to eq([ "Sol Ring" ])
    end

    it "reads its own empty sentence under a search that matches nothing", :aggregate_failures do
      [ collection_path(view: "table", location: "borrowed", q: "zzz"), collection_path(view: "grid", location: "borrowed", q: "zzz"),
        collection_path(bulk: 1, location: "borrowed", q: "zzz") ].each do |path|
        get path

        expect(response).to have_http_status(:ok)
        expect(html.at_css(".c-empty").text.squish).to eq('No borrowed cards in the household collection match "zzz".')
      end
    end

    it "is not offered, and narrows nothing, once nothing is borrowed", :aggregate_failures do
      Loan::Returning.all!(household: shared, loans: shared.loans)

      get collection_path(view: "table", location: "borrowed")

      expect(filter_options).not_to include("Borrowed")
      expect(table_places.size).to eq(2)
    end

    it "is not offered in an own collection", :aggregate_failures do
      create(:location, account: member.account)
      create(:lot, account: member.account, entry: other)
      use_own_collection(member)

      get collection_path(view: "table", location: "borrowed")

      expect(filter_options).not_to include("Borrowed")
      expect(table_places).to eq([ "No location" ])
    end

    it "takes no loan location's id as a choice" do
      get collection_path(view: "table", location: shared.loans.sole.location_id.to_s)

      expect(table_places).to contain_exactly("Binder", "Borrowed by Sam", "No location")
    end
  end

  it "keeps loan locations out of the Locations page and every picker (AC-4.5)", :aggregate_failures do
    free = own(3, place("Binder"))
    loan = borrow(free, 1)

    get locations_path
    expect(main_text).to include("Binder")
    expect(main_text).not_to include("Borrowed by")

    [ new_catalog_entry_lot_path(card), new_lot_move_path(free), new_lot_crossing_path(free), collection_number_entry_path(type: "mtg", set: card.set.code, language: "en"),
      scanner_path, collection_path ].each do |path|
      get path

      expect(response).to have_http_status(:ok)
      expect(html.css("select option").map { it["value"] }).not_to include(loan.location_id.to_s), path
      expect(html.css("select option").map { it.text.squish }.grep(/Borrowed by/)).to be_empty, path
    end
  end
end
