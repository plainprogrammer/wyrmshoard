require "rails_helper"

# Spec 142 FR-2, AC-4.3, AC-4.4: a borrowed lot is closed. This is the one list of every write route on a collection's lots
# and every writer of many lots, with what each does with a borrowed lot. A new route fails here until it is listed, and a
# route that names a lot needs an example below.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its borrowed lot and the records the writes start from
RSpec.describe "A borrowed lot is closed", type: :request do
  include CollectionPagesHelpers

  # Every write route of a collection, with what it does with a borrowed lot of the household collection.
  def self.borrowed_lots_and = {
    # The routes that name a lot, each with an example below.
    "lots#update" => "404",
    "lots#destroy" => "404",
    "lots/moves#create" => "404",
    "lots/crossings#create" => "404",
    "lots/returns#create" => "returns it: the one route that changes it",
    "decks/returns#create" => "the borrower's return from their own deck: a 404 in the household collection",
    "decks/proxies/replacements#create" => "takes free lots only, so a borrowed one is refused",
    # The writers of many lots.
    "collections/selections#create" => "starts a selection, which holds no borrowed lot (BulkSelection#lots)",
    "collections/selections#update" => "records ticks; a borrowed lot has no checkbox and is never selected",
    "collections/condition_changes#create" => "leaves it out of the selection",
    "collections/moves#create" => "leaves it out of the selection (Lot::BulkMove)",
    "collections/crossings#create" => "leaves it out of the selection (Lot::BulkCrossing; bulk_crossings_spec.rb)",
    "collections/bulk_removals#create" => "leaves it out of the selection",
    "collections/bulk_removals/undos#create" => "restores only what was removed, so no borrowed lot",
    "collections/imports#create" => "refused in a household collection while anything is borrowed",
    "decks/formats#update" => "re-points a dropped zone's loans and leaves their lots (borrowed_deck_removal_spec.rb)",
    "decks#destroy" => "returns the copies borrowed for the deck (borrowed_deck_removal_spec.rb)",
    "decks/crossings#create" => "refuses a deck that holds borrowed copies (borrowed_deck_move_spec.rb)",
    # The routes that reach no existing lot of a loan: they add to a place, a zone or nowhere, or write no lot.
    "catalog/quick_adds#create" => "adds to no location, never a loan",
    "lots#create" => "adds to a place or a zone; a loan's id is a 404",
    "deck_additions#create" => "takes free lots only",
    "decks/proxies/borrowings#create" => "lends free lots only, so a borrowed one is refused",
    "decks/proxies/copies#create" => "adds a new copy to a zone",
    "decks/proxies#create" => "writes a proxy, no lot",
    "decks/proxies#update" => "writes a proxy, no lot",
    "decks/proxies#destroy" => "writes a proxy, no lot",
    "decks#create" => "writes no lot",
    "decks#update" => "writes no lot",
    "decks/builds#destroy" => "writes no lot",
    "decks/build/cuts_places#update" => "writes no lot",
    "decks/build/cuts#create" => "moves the lots in the deck's zone only, never a loan's",
    "decks/build/moves#create" => "moves the lots in the deck's zone only, never a loan's",
    "decks/build/copies#create" => "takes free lots only",
    "decks/build/copies#destroy" => "takes out of the lots in the deck's zone only, never a loan's",
    "decks/build/undos#create" => "moves back what an action moved between the deck's zones and places, never a loan's",
    "decks/selections#create" => "selects the lots in the deck's zones, never a loan's",
    "locations#create" => "writes no lot",
    "locations#update" => "places only: a loan's id is a 404",
    "locations#destroy" => "places only: a loan's id is a 404",
    "locations/selections#create" => "places only: a loan's id is a 404",
    "collections/number_entries/lines#create" => "adds to a place or a zone, never a loan",
    "collections/number_entries/lines/undos#create" => "takes back from the lot its line added to; no line points at a borrowed lot",
    "collections/number_entries/endings#create" => "clears the list, no lot",
    "collections/import_previews#create" => "reads only",
    "scanner/readings#create" => "writes nothing",
    "scanner/sittings#update" => "chooses a place, never a loan",
    "scanner/sittings/entries#create" => "adds to a place or a zone, never a loan",
    "scanner/sittings/entries/undos#create" => "takes back from the lot its entry added to; no entry points at a borrowed lot",
    "scanner/sittings/endings#create" => "clears the sitting, no lot",
    "wishes/acquisitions#create" => "adds to a place or a zone, never a loan",
    "wishes/acquisitions/undos#create" => "takes back from the lot it added; no record points at a borrowed lot",
    "wishes#update" => "writes no lot",
    "wishes#destroy" => "writes no lot",
    "wish_additions#create" => "writes no lot",
    "currencies#update" => "writes no lot"
  }

  it "lists every write route of a collection, and no other" do
    expect(self.class.borrowed_lots_and.keys).to match_array(write_routes)
  end

  describe "in the household collection" do
    let(:member) { household_of_two.last }
    let(:shared) { household_collection_of(member) }
    let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring")).entry }
    let(:shelf) { create(:location, account: shared, name: "Shelf") }
    let(:loan) { create(:loan, member:) }
    let(:borrowed) { create(:lot, account: shared, entry: card, location: loan.location, quantity: 2, finish: "nonfoil") }

    before do
      sign_in_as(member)
      use_household_collection(member)
      borrowed
    end

    def html = Nokogiri::HTML5(response.body)
    def state(lot) = Lot.find_by(id: lot.id)&.slice(:account_id, :location_id, :quantity, :condition, :finish)
    def alert = html.at_css(".c-status__message--alert")&.text&.squish

    def expect_untouched
      before = state(borrowed)
      yield
      expect(state(borrowed)).to eq(before)
    end

    def free(quantity = 1, location: nil, **attributes)
      create(:lot, account: shared, entry: card, location:, quantity:, **attributes)
    end

    def rows = html.css("table.c-table--collection tbody tr")
    def menu_items(row) = row.css(".c-menu__item").map { it.text.squish }

    describe "its row menus (AC-4.3)" do
      it "offers only Mark returned on the card page", :aggregate_failures do
        free(1, location: shelf)

        get catalog_entry_path(card, from: "collection")

        row = html.css("#copies tbody tr").find { it.text.include?("Borrowed by") }
        expect(menu_items(row)).to eq([ "Mark returned…" ])
        expect(row.at_css(".c-menu__item")["href"]).to eq(new_lot_marked_return_path(borrowed, from: "collection"))
        expect(row.at_css("summary")["aria-label"]).to end_with(", Borrowed by Sam")
        other = html.css("#copies tbody tr").find { it.text.include?("Shelf") }
        expect(menu_items(other)).to eq([ "Edit copy", "Move copies", "Move to my collection…", "Remove" ])
      end

      it "offers only Mark returned in the table" do
        get collection_path(view: "table")

        expect(menu_items(rows.sole)).to eq([ "Mark returned…" ])
      end
    end

    it "keeps the borrowed copies out of Add to deck's free count (AC-4.2)", :aggregate_failures do
      free(3)
      create(:deck, account: shared)

      get new_catalog_entry_deck_addition_path(card)

      expect(html.css(".c-check").map { it.text.squish }).to include("Household copies (3 free: 3 with no location)")
    end

    describe "by hand (AC-4.3)" do
      def expect_not_found
        expect_untouched do
          yield
          expect(response).to have_http_status(:not_found)
        end
      end

      it "is a 404 to edit, to update and to remove", :aggregate_failures do
        expect_not_found { get edit_lot_path(borrowed) }
        expect_not_found { patch lot_path(borrowed), params: { lot: { quantity: "1" }, **drawn_for_household } }
        expect_not_found { get new_lot_removal_path(borrowed) }
        expect_not_found { delete lot_path(borrowed), params: drawn_for_household }
      end

      it "is a 404 to move", :aggregate_failures do
        expect_not_found { get new_lot_move_path(borrowed) }
        expect_not_found do
          post lot_move_path(borrowed), params: { move: { copies: "1", location_id: shelf.id }, **drawn_for_household }
        end
      end

      it "is a 404 to move to the member's own collection", :aggregate_failures do
        expect_not_found { get new_lot_crossing_path(borrowed) }
        expect_not_found do
          post lot_crossing_path(borrowed), params: { direction: "personal", household_stamp: Household::Crossing.stamp(shared),
            move: { copies: "1", location_id: "" }, **drawn_for_household }
        end
      end

      it "is not found by the crossing itself", :aggregate_failures do
        crossing = Lot::Crossing.new(user: member, to: "personal", stamp: Household::Crossing.stamp(shared), lot_id: borrowed.id, copies: "1")

        expect_untouched { expect { crossing.call! }.to raise_error(ActiveRecord::RecordNotFound) }
        expect(member.account.lots).to be_empty
      end

      it "is refused as a household copy for a proxy", :aggregate_failures do
        deck = create(:deck, account: shared)
        proxy = create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card)

        expect_untouched do
          post deck_proxy_replacement_path(deck, proxy), params: { lots: { borrowed.id => "1" }, shown: { borrowed.id => "2" }, **drawn_for_household }
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(proxy.reload.quantity).to eq(1)
      end

      it "is refused as a household copy borrowed for the member's own proxy", :aggregate_failures do
        use_own_collection(member)
        deck = create(:deck, account: member.account)
        proxy = create(:deck_proxy, account: member.account, zone: deck.zone("main"), entry: card)

        expect_untouched do
          post deck_proxy_borrowing_path(deck, proxy), params: { lots: { borrowed.id => "1" }, shown: { borrowed.id => "2" },
            direction: "shared", household_stamp: Household::Crossing.stamp(shared), **drawn_for_own }
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(proxy.reload.quantity).to eq(1)
      end

      it "takes no loan's id as a location or a place", :aggregate_failures do
        lot = free
        [ -> { post catalog_entry_lots_path(card), params: { lot: { quantity: "1", location_id: loan.location_id }, **drawn_for_household } },
          -> { post lot_move_path(lot), params: { move: { copies: "1", location_id: loan.location_id }, **drawn_for_household } },
          -> { patch location_path(loan.location), params: { location: { name: "Mine" }, **drawn_for_household } },
          -> { delete location_path(loan.location), params: drawn_for_household },
          -> { post location_selection_path(loan.location), params: drawn_for_household } ].each do |write|
          instance_exec(&write)
          expect(response).to have_http_status(:not_found)
        end
        expect(loan.location.reload.name).to eq("Sam")
      end

      it "is a 404 to return from a deck in the household collection" do
        deck = create(:deck, account: member.account)

        expect_not_found do
          post deck_zone_returns_path(deck, "main"), params: { entry: card.external_key, lots: { borrowed.id => "1" },
            direction: "personal", household_stamp: Household::Crossing.stamp(shared), **drawn_for_household }
        end
      end

      it "refuses an import's apply while it is borrowed", :aggregate_failures do
        data = import_file_v5(member, [], profile: { "household_name" => "Number Nine" })
        upload = store_import!(account: shared, data:, user: member, forced: true)

        expect_untouched do
          post collection_import_path, params: { fingerprint: upload.fingerprint, confirm_removal: "1", **drawn_for_household }
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("2 copies are borrowed. Mark them returned before applying a file.")
      end

      it "stays borrowed when build mode's Cut or move is sent for a row of borrowed copies only", :aggregate_failures do
        use_own_collection(member)
        deck = create(:deck, account: member.account)
        loan.update!(zone: deck.zone("main"))
        shown = { owned: "0", borrowed: "2", proxy: "0", cuts: "" }

        [ deck_build_card_cut_path(deck, "main", card.id), deck_build_card_move_path(deck, "main", card.id) ].each do |path|
          expect_untouched { post path, params: { shown:, to: "considering", **drawn_for_own } }
          expect(response).to have_http_status(:unprocessable_content)
        end
        expect(loan.reload.zone).to eq(deck.zone("main"))
      end

      it "is left out of build mode's stepper, which takes free lots and the deck's own", :aggregate_failures do
        deck = create(:deck, account: shared)
        create(:lot, account: shared, entry: card, location: deck.zone("main"))
        path = deck_build_card_copy_path(deck, "main", card.id)

        expect_untouched do
          post path, params: { shown: { owned: "1", borrowed: "0", proxy: "0" }, **drawn_for_household }
          expect(response).to have_http_status(:unprocessable_content)
          delete path, params: { shown: { owned: "1", borrowed: "0", proxy: "0", cuts: "" }, **drawn_for_household }
          expect(response).to have_http_status(:see_other)
        end
      end

      it "is returned by Mark returned" do
        post lot_marked_return_path(borrowed), params: { return: { copies: "2" }, **drawn_for_household }

        expect(shared.lots.sole).to have_attributes(location_id: nil, quantity: 2)
      end
    end

    describe "bulk mode (AC-4.4)" do
      def select_all(query: "", location: "", go:)
        patch collection_selection_path, params: { go:, rendered_q: query, rendered_location: location, all: "1", all_rendered: "0",
          header_toggled: "1", **drawn_for_household }
      end

      def bar = html.at_css(".c-bulkbar")
      def count_text = bar.at_css(".c-bulkbar__count").text.squish
      def note = bar.at_css(".c-bulkbar__note")&.text&.squish

      it "draws no checkbox for a borrowed lot and counts the selectable copies", :aggregate_failures do
        free(3)

        get collection_path(bulk: 1)

        expect(rows.css("input[type=checkbox]").size).to eq(1)
        borrowed_row = rows.find { it.text.include?("Borrowed by") }
        expect(borrowed_row.css("input")).to be_empty
        expect(borrowed_row["aria-selected"]).to be_nil
        expect(count_text).to eq("0 of 3 selected")
        expect(html.at_css(".c-collection")["data-bulk-selection-matching-value"]).to eq("3")
        expect(note).to eq("2 borrowed copies can't be selected.")
      end

      it "says one borrowed copy in the singular" do
        borrowed.update_columns(quantity: 1)

        get collection_path(bulk: 1)

        expect(note).to eq("1 borrowed copy can't be selected.")
      end

      it "says nothing while nothing borrowed matches" do
        free

        get collection_path(bulk: 1, location: "none")

        expect(note).to be_nil
      end

      it "leaves it out of Select all", :aggregate_failures do
        free(3)

        select_all(go: collection_path(bulk: 1))
        follow_redirect!

        expect(count_text).to eq("All 3 items selected")
        expect(BulkSelection.sole.copies).to eq(3)
      end

      it "selects nothing under Borrowed", :aggregate_failures do
        free(3)

        expect_untouched do
          select_all(location: "borrowed", go: "remove")
        end
        expect(response).to have_http_status(:unprocessable_content)
        expect(alert).to eq("Select at least one item.")
      end

      # Selects everything, the borrowed lot among what matches, and sends one bulk action; answers its line.
      def act_on_everything(path, **params)
        select_everything(member, shared)
        post path, params: { **params, **drawn_for_household }
        flash[:notice]
      end

      it "leaves it out of Set condition and Move to…", :aggregate_failures do
        free(1, finish: "nonfoil", location: create(:location, account: shared, name: "Box"))

        expect_untouched do
          expect(act_on_everything(collection_condition_change_path, condition: "near_mint"))
            .to eq("Set the condition of 1 item to Near mint in the household collection.")
          expect(act_on_everything(collection_move_path, to: shelf.id)).to eq("Moved 1 item to Shelf in the household collection.")
        end
      end

      it "leaves it out of Remove and the Undo", :aggregate_failures do
        lot = free

        expect_untouched do
          expect(act_on_everything(collection_bulk_removals_path)).to eq("Removed 1 item from the household collection.")
          expect(Lot.where(id: lot.id)).to be_empty

          post collection_bulk_removal_undo_path(flash[:undo]), params: { return_to: collection_path, **drawn_for_household }
          expect(flash[:notice]).to eq("Restored 1 item to the household collection.")
        end
        expect(shared.lots.sum(:quantity)).to eq(3)
      end

      it "selects nothing under a loan's id sent by hand", :aggregate_failures do
        free(3)
        id = loan.location_id.to_s

        expect_untouched do
          post collection_selection_path, params: { location: id, **drawn_for_household }
          selection = BulkSelection.sole
          selection.restart!(query: "", sort: selection.sort, location: id, all: true)
          expect(selection.lots).to be_empty

          select_all(location: id, go: "remove")
          expect(alert).to eq("Select at least one item.")
          post collection_bulk_removals_path, params: drawn_for_household
        end
        expect(shared.lots.sum(:quantity)).to eq(5)
      end
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
