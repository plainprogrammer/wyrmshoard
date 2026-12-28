require "rails_helper"

# Spec 127 FR-2, AC-2.3: the standing table of the writes of a collection and the line each answers with in the household
# collection. A write route that is in neither `writes` nor `not_a_result` fails the suite. `lines` holds each line's
# exact words, which pin where the collection is named (spec 127 decision 3), and the examples after the table hold the
# other lines a route can answer with and the refusals.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the records the table's writes start from
RSpec.describe "The household collection's result lines", type: :request do
  include CollectionPagesHelpers

  # What a line names the household collection with, or the one line that needs no more (spec 123 decision 14).
  def self.names_the_household = Regexp.union("household collection", "household wishlist", "the household wish for",
    /\AThe household now wants [\d,]+\.\z/)

  # What the line of +route+ must name. The deck crossing's row moves into the member's own collection, since the table
  # writes from inside the household's, so its line names that one and no household collection (spec 141, C4); the other
  # direction's line is pinned in spec/requests/deck_crossings_spec.rb.
  def self.names(route) = route == "decks/crossings#create" ? /to your collection\.\z/ : names_the_household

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
    "lots/crossings#create" => -> {
      post lot_crossing_path(owned), params: { direction: "personal", household_stamp: Household::Crossing.stamp(shared),
        move: { copies: "1", location_id: "" }, **drawn_for_household }
      flash[:notice]
    },
    "lots/returns#create" => -> {
      post lot_marked_return_path(borrowed), params: { return: { copies: "1" }, **drawn_for_household }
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
    "decks/crossings#create" => -> {
      post deck_crossing_path(deck), params: { direction: "personal", household_stamp: Household::Crossing.stamp(shared), **drawn_for_household }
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

  # Build mode's writes say their line on the page itself, where the last action stays, not in the flash (spec 173 AC-5.5).
  def self.build_writes = {
    "decks/build/cuts#create" => -> {
      zoned
      post deck_build_card_cut_path(deck, "main", card.id), params: row_as_drawn(cuts: "")
      last_action_line
    },
    "decks/build/moves#create" => -> {
      zoned
      post deck_build_card_move_path(deck, "main", card.id), params: { to: "considering", **row_as_drawn }
      last_action_line
    },
    "decks/build/copies#create" => -> {
      zoned
      owned
      post deck_build_card_copy_path(deck, "main", card.id), params: row_as_drawn
      last_action_line
    },
    "decks/build/copies#destroy" => -> {
      zoned
      delete deck_build_card_copy_path(deck, "main", card.id), params: row_as_drawn(cuts: "")
      last_action_line
    },
    "decks/build/undos#create" => -> {
      zoned
      post deck_build_card_cut_path(deck, "main", card.id), params: row_as_drawn(cuts: "")
      post deck_build_undo_path(deck), params: { mark: Deck::BuildSitting.sole.undo_mark, view: "main", **drawn_for_household }
      last_action_line
    }
  }

  # The write routes of a collection that answer with no result line that names the household collection, each with why.
  def self.not_a_result = {
    "collections/crossings#create" => "a move made in the household collection goes to the reader's own, so its line names that one; pinned below",
    "collections/selections#create" => "Edit many opens bulk mode and says nothing",
    "collections/selections#update" => "bulk mode's ticks: it goes where the pressed control says and says no result",
    "locations/selections#create" => "opens bulk mode and says nothing",
    "decks/selections#create" => "opens bulk mode and says nothing",
    "collections/import_previews#create" => "draws the preview, which writes nothing to the collection",
    "collections/number_entries/endings#create" => "Done clears the list and says no line",
    "scanner/readings#create" => "shows what was read and writes nothing",
    "scanner/sittings#update" => "a running line of the scanner, which stays (spec 127 decision 5)",
    "scanner/sittings/entries#create" => "a running line of the scanner, which stays (spec 127 decision 5)",
    "decks/proxies/borrowings#create" => "a borrow from the member's own collection: 404 in the household collection (spec 142)",
    "decks/returns#create" => "a return from the member's own deck: 404 in the household collection (spec 142)",
    "decks/builds#destroy" => "Done ends the sitting and opens the deck page, with no line",
    "decks/build/cuts_places#update" => "the build page's cuts line shows the place chosen, with no line of its own"
  }

  # The line each of `writes` answers with.
  def self.lines = {
    "catalog/quick_adds#create" => -> { "Added 1 × #{shown} to the household collection." },
    "lots#create" => -> { "Added 1 × #{shown} to the household collection." },
    "lots#update" => -> { "Saved in the household collection." },
    "lots#destroy" => -> { "Removed 2 × #{shown} from the household collection." },
    "lots/moves#create" => -> { "Moved 1 × #{shown} to Binder in the household collection." },
    "lots/crossings#create" => -> { "Moved 1 × #{shown} to your collection, and 1 is still in the household collection." },
    "lots/returns#create" => -> { "Returned 1 × #{shown} to the household collection." },
    "collections/condition_changes#create" => -> { "Cleared the condition of 2 items in the household collection." },
    "collections/moves#create" => -> { "Moved 2 items to Binder in the household collection." },
    "collections/bulk_removals#create" => -> { "Removed 2 items from the household collection." },
    "collections/bulk_removals/undos#create" => -> { "Restored 2 items to the household collection." },
    "collections/imports#create" => -> { "Imported into the household collection: 1 lot added, 0 changed, 0 removed" },
    "collections/number_entries/lines#create" => -> { "Added 1 × #{shown_in("Nonfoil")} to the household collection." },
    "collections/number_entries/lines/undos#create" => -> { "Undid 1 × House Card in the household collection." },
    "currencies#update" => -> { "Prices in the household collection are now shown in EUR." },
    "locations#create" => -> { "Added “Shelf” in the household collection." },
    "locations#update" => -> { "Renamed “Binder” to “Box” in the household collection." },
    "locations#destroy" => -> { "Removed “Binder” in the household collection." },
    "decks#create" => -> { "Added “Burn” in the household collection." },
    "decks#update" => -> { "Renamed “Izzet Tempo” to “Burn” in the household collection." },
    "decks#destroy" => -> { "Removed “Izzet Tempo” in the household collection." },
    "decks/crossings#create" => -> { "Moved Izzet Tempo to your collection." },
    "decks/formats#update" => -> { "Changed “Izzet Tempo” to Standard in the household collection." },
    "decks/proxies#create" => -> { "Added 1 proxy of #{shown_in("Nonfoil")} to Izzet Tempo › Main in the household collection." },
    "decks/proxies#update" => -> { "Changed the proxies of #{shown_in("Nonfoil")} in Izzet Tempo › Main to 2 in the household collection." },
    "decks/proxies#destroy" => -> { "Removed the proxies of #{shown_in("Nonfoil")} from Izzet Tempo › Main in the household collection." },
    "decks/proxies/replacements#create" => -> {
      "Replaced 1 proxy of #{shown_in("Nonfoil")} in Izzet Tempo › Main with copies the household collection holds."
    },
    "decks/proxies/copies#create" => -> { "Added 1 × #{shown} to Izzet Tempo › Main in the household collection, replacing 1 proxy." },
    "deck_additions#create" => -> { "Moved 1 copy of House Card to Izzet Tempo › Main in the household collection." },
    "wish_additions#create" => -> { "Added #{card.identity.name} to the household wishlist." },
    "wishes#update" => -> { "Saved the household wish for #{card.identity.name}." },
    "wishes#destroy" => -> { "Removed House Card from the household wishlist." },
    "wishes/acquisitions#create" => -> { "Added 1 × #{shown} to the household collection, and the household still wants 1." },
    "wishes/acquisitions/undos#create" => -> { "Undid 1 × #{shown} in the household collection, and the household now wants 2." },
    "scanner/sittings/entries/undos#create" => -> { "Removed 1 × #{shown_in("Nonfoil")} from the household collection." },
    "scanner/sittings/endings#create" => -> { "Added 1 card to the household collection in this sitting." },
    "decks/build/cuts#create" => -> { "Cut 2 House Card to no location in the household collection." },
    "decks/build/moves#create" => -> { "Moved 2 House Card to Considering in the household collection." },
    "decks/build/copies#create" => -> { "Added 1 House Card from no location in the household collection." },
    "decks/build/copies#destroy" => -> { "Took 1 House Card out to no location in the household collection." },
    "decks/build/undos#create" => -> { "Undone: House Card is back as it was in the household collection." }
  }

  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:card) { printing("House Card") }
  let(:owned) { create(:lot, account: shared, entry: card, quantity: 2, finish: "nonfoil") }
  let(:place) { create(:location, account: shared, name: "Binder") }
  let(:deck) { create(:deck, account: shared) }
  let(:proxy) { create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card) }
  let(:wish) { create(:wish, account: shared, entry: card, finish: "foil", quantity: 2) }

  # The card as a line writes it, with its set and number, and with its finish.
  def shown = "House Card (#{card.set.code.upcase} · #{card.number})"
  def shown_in(finish) = "House Card (#{card.set.code.upcase} · #{card.number}, #{finish})"

  def work_in_the_household_collection
    sign_in_as(member)
    use_household_collection(member)
  end

  # A lot of the card lent to the member.
  def borrowed
    loan = create(:loan, member:)
    create(:lot, account: loan.account, entry: card, location: loan.location, quantity: 2, finish: "nonfoil")
  end

  def select_owned
    owned
    select_everything(member, shared)
  end

  # Two copies of the card in the deck's Main, and what a build row of them sends.
  def zoned = create(:lot, account: shared, entry: card, location: deck.zone("main"), quantity: 2, finish: "nonfoil")

  def row_as_drawn(**more) = { shown: { owned: "2", borrowed: "0", proxy: "0", **more }, view: "main", **drawn_for_household }

  def last_action_line
    follow_redirect!
    Nokogiri::HTML5(response.body).at_css(".c-lastaction__text").text.squish
  end

  def scanned = { printing: card.external_key, finish: "nonfoil", reading_key: SecureRandom.hex(16) }

  def got_it(wish)
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "foil" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
  end

  describe "names the household collection on every result line (AC-2.3)" do
    writes.merge(build_writes).each do |route, write|
      it "of #{route}", :aggregate_failures do
        work_in_the_household_collection

        line = instance_exec(&write)

        expect(flash[:alert]).to be_nil
        expect(line).to match(self.class.names(route))
        expect(line).to eq(instance_exec(&self.class.lines.fetch(route)))
      end
    end
  end

  it "has every write route of a collection in the table or the list", :aggregate_failures do
    table = self.class.writes.keys + self.class.build_writes.keys

    missing = write_routes - table - self.class.not_a_result.keys
    expect(missing).to be_empty, "no result line or reason for #{missing.join(", ")}"
    expect((table + self.class.not_a_result.keys) - write_routes).to be_empty
    expect(self.class.lines.keys).to match_array(table)
  end

  describe "names the household on a route's other lines (AC-2.1)" do
    before { work_in_the_household_collection }

    def post_lot(**lot) = post(catalog_entry_lots_path(card), params: { lot: { quantity: "1", **lot }, **drawn_for_household })

    it "for a lot added to a location or moved to none", :aggregate_failures do
      post_lot(location_id: place.id)
      expect(flash[:notice]).to eq("Added 1 × #{shown} to Binder in the household collection.")

      post lot_move_path(shared.lots.sole), params: { move: { copies: "1", location_id: "" }, **drawn_for_household }
      expect(flash[:notice]).to eq("Moved 1 × #{shown} to no location in the household collection.")
    end

    # The one line here that names no household collection: a crossing names the collection the copies went to (spec 113).
    it "for a whole lot moved to the member's own collection (spec 139 AC-2.4)" do
      post lot_crossing_path(owned), params: { direction: "personal", household_stamp: Household::Crossing.stamp(shared),
        move: { copies: "2", location_id: "" }, **drawn_for_household }

      expect(flash[:notice]).to eq("Moved 2 × #{shown} to your collection.")
    end

    it "for a selection moved to the member's own collection (spec 140 AC-6.3)", :aggregate_failures do
      binder = create(:location, account: member.account, name: "Binder")
      select_owned
      get new_collection_crossing_path
      counted = Nokogiri::HTML5(response.body).at_css("input[name=counted]")["value"]

      post collection_crossing_path, params: { direction: "personal", household_stamp: Household::Crossing.stamp(shared), counted:,
        move: { location_id: binder.id }, **drawn_for_household }

      expect(flash[:alert]).to be_nil
      expect(flash[:notice]).to eq("Moved 2 items to your collection, Binder.")
    end

    it "for a condition set and a move that leaves some where they are", :aggregate_failures do
      create(:lot, account: shared, entry: card, location: place, finish: "foil")
      select_owned
      post collection_condition_change_path, params: { condition: "near_mint", **drawn_for_household }
      expect(flash[:notice]).to eq("Set the condition of 3 items to Near mint in the household collection.")

      select_everything(member, shared)
      post collection_move_path, params: { to: place.id, **drawn_for_household }
      expect(flash[:notice]).to eq("Moved 2 items to Binder in the household collection. 1 item was already there.")
    end

    it "for a restore that brings a lot back without its location" do
      owned.update!(location: place)
      select_owned
      post collection_bulk_removals_path, params: drawn_for_household
      undo = flash[:undo]
      place.destroy!

      post collection_bulk_removal_undo_path(undo), params: { return_to: collection_path, **drawn_for_household }

      expect(flash[:notice]).to eq("Restored 2 items to the household collection. 1 lot came back without a location.")
    end

    it "for a change of format that moves cards" do
      create(:lot, account: shared, entry: card, location: deck.zone("sideboard"), quantity: 5)

      patch deck_format_path(deck), params: { deck: { format: "mtg/commander" }, **drawn_for_household }

      expect(flash[:notice]).to eq("Changed “Izzet Tempo” to Commander in the household collection. 5 cards moved to Considering.")
    end

    it "leaves “already Commander” as it is" do
      commander = create(:deck, account: shared, name: "Elves", format: "commander")

      patch deck_format_path(commander), params: { deck: { format: "mtg/commander" }, **drawn_for_household }

      expect(flash[:notice]).to eq("“Elves” is already Commander.")
    end

    it "for a wish merged by an add or by an edit", :aggregate_failures do
      wish
      post catalog_entry_wish_additions_path(card), params: { wish: { printing: "this", finish: "foil", quantity: "1" }, **drawn_for_household }
      expect(flash[:notice]).to eq("The household now wants 3.")

      other = create(:wish, account: shared, entry: card, finish: "nonfoil", quantity: 1)
      patch wish_path(other), params: { wish: { printing: "this", finish: "foil", quantity: "1" }, **drawn_for_household }
      expect(flash[:notice]).to eq("The household now wants 4.")
    end

    it "for a proxy added from Add to deck" do
      post catalog_entry_deck_additions_path(card), params: { zone_id: deck.zone("main").id, quantity: "1", use: "proxy:nonfoil", **drawn_for_household }

      expect(flash[:notice]).to eq("Added 1 proxy of #{shown_in("Nonfoil")} to Izzet Tempo › Main in the household collection.")
    end

    it "for a Got it that places its copy or finishes the wish, and its changed Undo", :aggregate_failures do
      post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "foil", location_id: place.id },
        shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
      expect(flash[:notice]).to eq("Added 1 × #{shown} to Binder in the household collection, and the household still wants 1.")

      got_it(wish.reload)
      expect(flash[:notice]).to eq("Added 1 × #{shown} to the household collection, and the wish is done.")

      acquisition = flash[:got_it]
      shared.lots.destroy_all
      post wish_acquisition_undo_path(acquisition), params: { return_to: wishes_path, **drawn_for_household }
      expect(flash[:alert]).to eq("Those copies have changed in the household collection, so this can't be undone.")
    end
  end

  describe "raises each refusal in the household's words (AC-2.2)" do
    before { work_in_the_household_collection }

    def html = Nokogiri::HTML5(response.body)
    def text(selector) = html.css(selector).map { it.text.squish }
    def stream = { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    def streamed(target) = html.at_css("turbo-stream[target=#{target}] template").text.squish

    it "for a full lot, from the card search and the scanner", :aggregate_failures do
      full = "The household collection already holds the most copies one lot can hold (9,999)."
      create(:lot, account: shared, entry: card, quantity: Lot::MAX_QUANTITY)

      post catalog_entry_quick_add_path(card), params: drawn_for_household
      expect(response).to have_http_status(:unprocessable_content)
      expect(text(".c-status__message--alert")).to include(full)

      post catalog_entry_quick_add_path(card), params: drawn_for_household, headers: stream
      expect(streamed("status")).to eq(full)

      create(:lot, account: shared, entry: card, quantity: Lot::MAX_QUANTITY, finish: "nonfoil")
      post scanner_sitting_entries_path, params: { entry: scanned, **drawn_for_household }, headers: stream
      expect(streamed("status")).to eq(full)
    end

    it "for a selection with nothing left", :aggregate_failures do
      gone = "None of the selected items are in the household collection any more."
      select_owned
      owned.destroy!

      [ collection_bulk_removals_path, collection_move_path, collection_condition_change_path ].each do |path|
        place
        post path, params: { to: place.id, condition: "", **drawn_for_household }

        expect(text(".c-status__message--alert")).to eq([ gone ])
      end

      patch collection_selection_path, params: { go: "remove", all: "1", all_rendered: "1", **drawn_for_household }
      expect(text(".c-status__message--alert")).to eq([ gone ])
    end

    it "for a name that is taken, a place's and a deck's", :aggregate_failures do
      taken = "The household collection already has a location called “Binder”."
      place

      post locations_path, params: { location: { name: "Binder" }, **drawn_for_household }
      expect(text(".c-field__error")).to include(taken)

      patch deck_path(deck), params: { location: { name: "Binder" }, **drawn_for_household }
      expect(text(".c-field__error")).to include(taken)
    end

    it "for the 500 places and decks", :aggregate_failures do
      full = "The household collection can have at most 500 places and decks together."
      now = Time.current
      Location.insert_all!(Array.new(Location::MAX_PER_ACCOUNT) do
        { account_id: shared.id, kind: "place", name: "Box #{it}", name_key: "box #{it}", created_at: now, updated_at: now }
      end)

      post locations_path, params: { location: { name: "One more" }, **drawn_for_household }
      expect(text(".c-field__error")).to include(full)

      post decks_path, params: { deck: { name: "Burn", format: "mtg/modern" }, **drawn_for_household }
      expect(text(".c-field__error")).to include(full)
    end

    it "for a wish that would pass 9,999" do
      create(:wish, account: shared, entry: card, finish: "foil", quantity: Wish::MAX_QUANTITY)

      post catalog_entry_wish_additions_path(card), params: { wish: { printing: "this", finish: "foil", quantity: "1" }, **drawn_for_household }

      expect(text(".c-field__error")).to eq([ "A wish can hold at most 9,999. The household already wants 9,999." ])
    end

    # The two ways a Got it's Undo fails in its write: the wish would pass 9,999, or the lot no longer saves.
    it "for a Got it's Undo that would take the wish past 9,999" do
      got_it(wish)
      acquisition = flash[:got_it]
      wish.reload.update!(quantity: Wish::MAX_QUANTITY)

      post wish_acquisition_undo_path(acquisition), params: { return_to: wishes_path, **drawn_for_household }

      expect(flash[:alert]).to eq("A wish can hold at most 9,999. The household already wants 9,999.")
    end

    it "for a Got it's Undo of a lot a catalog refresh left with a finish its printing no longer has", :aggregate_failures do
      create(:lot, account: shared, entry: card, quantity: 1, finish: "foil") # stays, so the Undo saves it
      got_it(wish)
      acquisition = flash[:got_it]
      MTG::Printing.find_by!(entry: card).update!(finishes: %w[nonfoil])

      post wish_acquisition_undo_path(acquisition), params: { return_to: wishes_path, **drawn_for_household }

      expect(flash[:alert]).to eq("Those copies have changed in the household collection, so this can't be undone.")
      expect(shared.lots.sole.quantity).to eq(2)
    end
  end

  # Spec 174 decision 14: what a plan refuses in the household collection speaks of the household.
  describe "raises a plan's refusals in the household's words (spec 174 AC-2.1 to AC-2.10, AC-3.8)", :hosted do
    before { work_in_the_household_collection }

    def html = Nokogiri::HTML5(response.body)
    def text(selector) = html.css(selector).map { it.text.squish }
    def stream = { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    def streamed(target) = html.at_css("turbo-stream[target=#{target}] template").text.squish

    def refused
      "Nothing was added. The household has 550 different printings, and the Free plan takes no new one past 550. " \
        "Remove some, or ask whoever runs this site for a larger plan."
    end

    it "for an add from the card search, the scanner, the add form and number entry", :aggregate_failures do
      fill_printings(shared, 550)

      post catalog_entry_quick_add_path(card), params: drawn_for_household, headers: stream
      expect(streamed("status")).to eq(refused)
      post scanner_sitting_entries_path, params: { entry: scanned, **drawn_for_household }, headers: stream
      expect(streamed("status")).to eq(refused)
      post catalog_entry_lots_path(card), params: { lot: { quantity: "1" }, **drawn_for_household }
      expect(text("#lot_quantity-error")).to eq([ refused ])
      number_line({ account: shared, set: card.set }, number: card.number)
      expect(text("#status .c-status__message--alert")).to eq([ refused ])
    end

    it "for a Got it and a proxy's new copy", :aggregate_failures do
      fill_printings(shared, 550)

      got_it(wish)
      expect(text("#lot_quantity-error")).to eq([ refused ])
      post deck_proxy_copy_path(deck, proxy), params: { shown_quantity: "1", lot: { quantity: "1", finish: "nonfoil" }, **drawn_for_household }
      expect(text("#lot_quantity-error")).to eq([ refused ])
    end

    it "for an import" do
      fill_printings(member.account, 550) # the file replaces the household's collection, and the member's own stays
      file = import_upload_file(import_file(member, [ import_row(card) ]))

      post collection_import_preview_path, params: { export_file: file, **drawn_for_household }

      expect(text(".c-status__message--alert")).to include("This file can't be applied: the household would have 551 " \
        "different printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan.")
    end

    it "for the Undo of a bulk removal" do
      select_owned
      post collection_bulk_removals_path, params: drawn_for_household
      undo = flash[:undo]
      fill_printings(shared, 1100)

      post collection_bulk_removal_undo_path(undo), params: { return_to: collection_path, **drawn_for_household }

      expect(text("#status .c-status__message--alert")).to eq(
        [ "Nothing restored. The household would have 1,101 different printings, and the Free plan takes no new one past 550." ])
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
