require "rails_helper"

# Spec 127 FR-2, AC-2.3: the standing table of the writes of a collection and the line each answers with in the household
# collection. A write route that is in neither `writes` nor `not_a_result` fails the suite.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the records the table's writes start from
RSpec.describe "The household collection's result lines", type: :request do
  include CollectionPagesHelpers

  # What a line names the household collection with, or the one line that needs no more (spec 123 decision 14).
  def self.names_the_household = Regexp.union("household collection", "household wishlist", "the household wish for",
    /\AThe household now wants [\d,]+\.\z/)

  # The writes, each performing one in the household collection and returning the line it answers with.
  def self.writes = {
    "catalog/quick_adds#create" => -> {
      post catalog_entry_quick_add_path(card), params: drawn_for_household
      flash[:notice]
    },
    "lots#create" => -> {
      post catalog_entry_lots_path(card), params: { lot: { quantity: "1" }, **drawn_for_household }
      flash[:notice]
    },
    "lots#update" => -> {
      patch lot_path(owned), params: { lot: { quantity: "2" }, **drawn_for_household }
      flash[:notice]
    },
    "lots#destroy" => -> {
      delete lot_path(owned), params: drawn_for_household
      flash[:notice]
    },
    "lots/moves#create" => -> {
      post lot_move_path(owned), params: { move: { copies: "1", location_id: place.id }, **drawn_for_household }
      flash[:notice]
    },
    "collections/condition_changes#create" => -> {
      select_owned
      post collection_condition_change_path, params: { condition: "", **drawn_for_household }
      flash[:notice]
    },
    "collections/moves#create" => -> {
      to = place.id
      select_owned
      post collection_move_path, params: { to:, **drawn_for_household }
      flash[:notice]
    },
    "collections/bulk_removals#create" => -> {
      select_owned
      post collection_bulk_removals_path, params: drawn_for_household
      flash[:notice]
    },
    "collections/bulk_removals/undos#create" => -> {
      select_owned
      post collection_bulk_removals_path, params: drawn_for_household
      post collection_bulk_removal_undo_path(flash[:undo]), params: { return_to: collection_path, **drawn_for_household }
      flash[:notice]
    },
    "collections/imports#create" => -> {
      upload = store_import!(account: shared, user: member, data: import_file(member, [ import_row(card) ]))
      post collection_import_path, params: { fingerprint: upload.fingerprint, confirm_removal: "1", **drawn_for_household }
      flash[:notice]
    },
    "collections/number_entries/lines#create" => -> {
      number_line({ account: shared, set: card.set }, number: card.number)
      flash[:notice]
    },
    "collections/number_entries/lines/undos#create" => -> {
      number_line({ account: shared, set: card.set }, number: card.number)
      line = shared.number_entry(member).lines.sole
      post collection_number_entry_line_undo_path(line), params: { type: "mtg", set: card.set.code, language: "en", **drawn_for_household }
      flash[:notice]
    },
    "currencies#update" => -> {
      patch currency_path, params: { account: { currency: "EUR" }, **drawn_for_household }
      flash[:notice]
    },
    "locations#create" => -> {
      post locations_path, params: { location: { name: "Shelf" }, **drawn_for_household }
      flash[:notice]
    },
    "locations#update" => -> {
      patch location_path(place), params: { location: { name: "Box" }, **drawn_for_household }
      flash[:notice]
    },
    "locations#destroy" => -> {
      delete location_path(place), params: drawn_for_household
      flash[:notice]
    },
    "decks#create" => -> {
      post decks_path, params: { deck: { name: "Burn", format: "mtg/modern" }, **drawn_for_household }
      flash[:notice]
    },
    "decks#update" => -> {
      patch deck_path(deck), params: { location: { name: "Burn" }, **drawn_for_household }
      flash[:notice]
    },
    "decks#destroy" => -> {
      delete deck_path(deck), params: drawn_for_household
      flash[:notice]
    },
    "decks/formats#update" => -> {
      patch deck_format_path(deck), params: { deck: { format: "mtg/standard" }, **drawn_for_household }
      flash[:notice]
    },
    "decks/proxies#create" => -> {
      post deck_zone_proxies_path(deck, "main"), params: { proxy: { entry: card.external_key, finish: "nonfoil", quantity: "1" }, **drawn_for_household }
      flash[:notice]
    },
    "decks/proxies#update" => -> {
      patch deck_proxy_path(deck, proxy), params: { proxy: { quantity: "2" }, **drawn_for_household }
      flash[:notice]
    },
    "decks/proxies#destroy" => -> {
      delete deck_proxy_path(deck, proxy), params: drawn_for_household
      flash[:notice]
    },
    "decks/proxies/replacements#create" => -> {
      lot = owned
      post deck_proxy_replacement_path(deck, proxy), params: { lots: { lot.id => "1" }, shown: { lot.id => lot.quantity }, **drawn_for_household }
      flash[:notice]
    },
    "decks/proxies/copies#create" => -> {
      post deck_proxy_copy_path(deck, proxy), params: { shown_quantity: "1", lot: { quantity: "1", finish: "nonfoil" }, **drawn_for_household }
      flash[:notice]
    },
    "deck_additions#create" => -> {
      owned
      post catalog_entry_deck_additions_path(card), params: { zone_id: deck.zone("main").id, quantity: "1", use: "copies", **drawn_for_household }
      flash[:notice]
    },
    "wish_additions#create" => -> {
      post catalog_entry_wish_additions_path(card), params: { wish: { printing: card.external_key, quantity: "1" }, **drawn_for_household }
      flash[:notice]
    },
    "wishes#update" => -> {
      patch wish_path(wish), params: { wish: { printing: card.external_key, finish: "foil", quantity: "3" }, **drawn_for_household }
      flash[:notice]
    },
    "wishes#destroy" => -> {
      delete wish_path(wish), params: drawn_for_household
      flash[:notice]
    },
    "wishes/acquisitions#create" => -> {
      got_it(wish)
      flash[:notice]
    },
    "wishes/acquisitions/undos#create" => -> {
      got_it(wish)
      post wish_acquisition_undo_path(flash[:got_it]), params: { return_to: wishes_path, **drawn_for_household }
      flash[:notice]
    },
    "scanner/sittings/entries/undos#create" => -> {
      post scanner_sitting_entries_path, params: { entry: scanned, **drawn_for_household }, as: :turbo_stream
      post scanner_sitting_entry_undo_path(shared.scanner_sitting(member).entries.sole), params: drawn_for_household, as: :turbo_stream
      Nokogiri::HTML5.fragment(response.body).at_css("turbo-stream[target=scanner_list_status] template").text.squish
    },
    "scanner/sittings/endings#create" => -> {
      post scanner_sitting_entries_path, params: { entry: scanned, **drawn_for_household }, as: :turbo_stream
      post scanner_sitting_ending_path, params: drawn_for_household
      follow_redirect!
      Nokogiri::HTML5(response.body).at_css("#scanner_added_text").text.squish
    }
  }

  # The write routes of a collection that answer with no result line, each with why.
  def self.not_a_result = {
    "collections/selections#create" => "Edit many opens bulk mode and says nothing",
    "collections/selections#update" => "bulk mode's ticks: it goes where the pressed control says and says no result",
    "locations/selections#create" => "opens bulk mode and says nothing",
    "decks/selections#create" => "opens bulk mode and says nothing",
    "collections/import_previews#create" => "draws the preview, which writes nothing to the collection",
    "collections/number_entries/endings#create" => "Done clears the list and says no line",
    "scanner/readings#create" => "shows what was read and writes nothing",
    "scanner/sittings#update" => "a running line of the scanner, which stays (spec 127 decision 5)",
    "scanner/sittings/entries#create" => "a running line of the scanner, which stays (spec 127 decision 5)"
  }

  # Routes whose line a later task of the plan words, by that task.
  def self.not_yet = {
    "catalog/quick_adds#create" => "T5",
    "lots#create" => "T5",
    "lots#update" => "T5",
    "lots#destroy" => "T5",
    "lots/moves#create" => "T5",
    "collections/condition_changes#create" => "T5",
    "collections/moves#create" => "T5",
    "collections/bulk_removals#create" => "T5",
    "collections/bulk_removals/undos#create" => "T5",
    "collections/imports#create" => "T4",
    "collections/number_entries/lines#create" => "T3",
    "collections/number_entries/lines/undos#create" => "T3",
    "currencies#update" => "T4",
    "locations#create" => "T5",
    "locations#update" => "T5",
    "locations#destroy" => "T5",
    "decks#create" => "T5",
    "decks#update" => "T5",
    "decks#destroy" => "T5",
    "decks/formats#update" => "T5",
    "decks/proxies#create" => "T5",
    "decks/proxies#update" => "T5",
    "decks/proxies#destroy" => "T5",
    "decks/proxies/replacements#create" => "T5",
    "decks/proxies/copies#create" => "T5",
    "deck_additions#create" => "T5",
    "wish_additions#create" => "T5",
    "wishes#update" => "T5",
    "wishes#destroy" => "T5",
    "wishes/acquisitions#create" => "T5",
    "wishes/acquisitions/undos#create" => "T5",
    "scanner/sittings/entries/undos#create" => "T3",
    "scanner/sittings/endings#create" => "T3"
  }

  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:card) { printing("House Card") }
  let(:owned) { create(:lot, account: shared, entry: card, quantity: 2, finish: "nonfoil") }
  let(:place) { create(:location, account: shared, name: "Binder") }
  let(:deck) { create(:deck, account: shared) }
  let(:proxy) { create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card) }
  let(:wish) { create(:wish, account: shared, entry: card, finish: "foil", quantity: 2) }

  def select_owned
    owned
    select_everything(member, shared)
  end

  def scanned = { printing: card.external_key, finish: "nonfoil", reading_key: SecureRandom.hex(16) }

  def got_it(wish)
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "foil" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
  end

  describe "names the household collection on every result line (AC-2.3)" do
    writes.each do |route, write|
      it "of #{route}", :aggregate_failures do
        sign_in_as(member)
        use_household_collection(member)

        line = instance_exec(&write)

        expect(line).to be_present
        expect(flash[:alert]).to be_nil
        if self.class.not_yet.key?(route)
          expect(line).not_to match(self.class.names_the_household), "take #{route} out of not_yet: #{line}"
        else
          expect(line).to match(self.class.names_the_household)
        end
      end
    end
  end

  it "has every write route of a collection in the table or the list", :aggregate_failures do
    table = self.class.writes.keys

    missing = write_routes - table - self.class.not_a_result.keys
    expect(missing).to be_empty, "no result line or reason for #{missing.join(", ")}"
    expect((table + self.class.not_a_result.keys) - write_routes).to be_empty
    expect(self.class.not_yet.keys - table).to be_empty
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
