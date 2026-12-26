require "rails_helper"

# Spec 123 Stories 3 and 4 (decision 8, FR-1): what a session does in the household collection is the household's and any
# member's to change, a member's own collection stays theirs alone, and the household's stays its members'.
#
# Every request that names a record is sent with the kind the requester's own page would carry, so that the drawn-for rule
# lets it through and the answer is the lookup's. What a departure removes is spec/requests/household_departures_spec.rb's.
RSpec.describe "A household's privacy", type: :request do
  # One of everything a collection holds, the records a session or a member holds in it included.
  before do
    stub_const("Furnished", Data.define(:account, :mark, :card, :number, :place, :deck, :zone, :lot, :proxy, :wish, :line, :entry, :removal, :acquisition, :upload))
  end

  let(:ada) { create(:user, name: "Ada", admin: true) }
  let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
  let!(:set) { create(:catalog_set, code: "prv", name: "Privacy") }

  def shared = @shared ||= household_collection_of(ada)
  def stream = { "Accept" => "text/vnd.turbo-stream.html, text/html" }
  def kind_of(household) = household ? drawn_for_household : drawn_for_own

  # Signs in as +user+ on a browser of their own, working in the household collection when +household+. The one before is
  # not signed out: that would end their session, and with it their Got it record and bulk removal.
  def as(user, household:)
    reset!
    sign_in_as(user)
    use_household_collection(user) if household
  end

  def number_line(number, kind:, **line)
    post collection_number_entry_lines_path, params: { type: "mtg", set: set.code, language: "en",
      line: { number:, quantity: "1", finish: "foil", line_key: SecureRandom.hex(16) }.merge(line), **kind }
  end

  def scan(card, kind:)
    post scanner_sitting_entries_path, params: { entry: { printing: card.external_key, finish: "nonfoil", reading_key: SecureRandom.hex(16) }, **kind }, headers: stream
  end

  def got_it(wish, kind:, location_id: "")
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "nonfoil", condition: "", price_paid: "", location_id: },
      shown: Wish::GotIt.shown_for(wish.reload), **kind }
  end

  def select_and(action, lot, kind:)
    post collection_selection_path, params: kind
    patch collection_selection_path, params: { shown_ids: [ lot.id ], ticked_ids: [ lot.id ], go: action, **kind }
  end

  def preview(user, card, kind:)
    post collection_import_preview_path, params: { export_file: import_upload_file(import_file_v5(user, [ import_row(card, quantity: 9, location: nil) ])), **kind }
  end

  # Fills a collection as +user+, the session-held and member's own records through the pages that make them.
  def furnish(user, mark, number:, household: false)
    as(user, household:)
    account = household ? shared : user.account
    kind = kind_of(household)
    card = import_printing(name: "#{mark} Dragon", set:, number:, language: "en")
    place = create(:location, account:, name: "#{mark} binder")
    deck = create(:deck, account:, name: "#{mark} deck")
    lot = create(:lot, account:, entry: card, location: place, quantity: 3, finish: "nonfoil")
    proxy = create(:deck_proxy, account:, zone: deck.zone("main"), entry: card, quantity: 2)
    wish = create(:wish, account:, entry: card, quantity: 4, note: "#{mark} note")
    number_line(number, kind:)
    scan(card, kind:)
    select_and("remove", create(:lot, account:, entry: card, finish: "foil", condition: "damaged"), kind:)
    post collection_bulk_removals_path, params: kind
    got_it(wish, kind:)
    preview(user, card, kind:)

    Furnished.new(account:, mark:, card:, number:, place:, deck:, zone: deck.zone("main"), lot:, proxy:, wish:,
      line: account.number_entry(user).lines.sole, entry: account.scanner_sitting(user).entries.sole,
      removal: account.bulk_removals.sole, acquisition: account.wish_acquisitions.sole, upload: account.import_upload(user))
  end

  # Every row of one collection, so that "nothing changed" is read from the database.
  def snapshot(account)
    [ Account.where(id: account.id), account.lots, account.locations, account.decks, account.deck_proxies, account.wishes,
      account.wish_acquisitions, account.number_entries, NumberEntry::Line.where(account:), account.scanner_sittings,
      Scanner::SittingEntry.where(account:), account.import_uploads, account.bulk_removals, account.bulk_selections ]
      .map { |relation| relation.reorder(:id).map(&:attributes) }
  end

  # Who is asking: {#as} starts a new session each time, so the newest is the browser's.
  def signed_in = Session.order(:id).last.user

  # What a move to the other collection sends beside its own fields, as the signed-in user's page would carry it: the
  # direction away from the collection of +kind+ and the stamp of their own household collection (spec 139), so that the
  # answer is the lookup's. A user with no household collection has no stamp to send; households don't show for them.
  def crossing_fields(kind)
    collection = signed_in.household_collection
    { direction: kind[:kind] == "shared" ? "personal" : "shared",
      household_stamp: collection ? Household::Crossing.stamp(collection) : "0" * 64 }
  end

  # Every request that names one of +theirs+' records by its id or key in the path.
  def requests_naming(theirs, kind:)
    lot, place, deck, proxy, wish = theirs.lot, theirs.place, theirs.deck, theirs.proxy, theirs.wish
    [
      [ :get, edit_lot_path(lot) ], [ :patch, lot_path(lot), { lot: { quantity: "1" } } ], [ :delete, lot_path(lot) ],
      [ :get, new_lot_removal_path(lot) ], [ :get, new_lot_move_path(lot) ], [ :post, lot_move_path(lot), { move: { copies: "1", location_id: "" } } ],
      [ :get, new_lot_crossing_path(lot) ], [ :post, lot_crossing_path(lot), { move: { copies: "1", location_id: "" }, **crossing_fields(kind) } ],
      [ :get, edit_location_path(place) ], [ :patch, location_path(place), { location: { name: "Taken" } } ], [ :delete, location_path(place) ],
      [ :get, new_location_removal_path(place) ], [ :post, location_selection_path(place) ],
      [ :get, deck_path(deck) ], [ :get, edit_deck_path(deck) ], [ :patch, deck_path(deck), { location: { name: "Taken" } } ], [ :delete, deck_path(deck) ],
      [ :get, new_deck_removal_path(deck) ], [ :get, edit_deck_format_path(deck) ], [ :patch, deck_format_path(deck), { deck: { format: "mtg/commander" } } ],
      [ :post, deck_selection_path(deck) ], [ :get, deck_check_path(deck) ],
      [ :get, new_deck_crossing_path(deck) ], [ :post, deck_crossing_path(deck), crossing_fields(kind) ],
      [ :get, new_deck_zone_proxy_path(deck, "main") ],
      [ :post, deck_zone_proxies_path(deck, "main"), { proxy: { entry: theirs.card.external_key, finish: "nonfoil", quantity: "1" } } ],
      [ :get, edit_deck_proxy_path(deck, proxy) ], [ :patch, deck_proxy_path(deck, proxy), { proxy: { quantity: "5" } } ], [ :delete, deck_proxy_path(deck, proxy) ],
      [ :get, new_deck_proxy_removal_path(deck, proxy) ], [ :get, new_deck_proxy_replacement_path(deck, proxy) ],
      [ :post, deck_proxy_replacement_path(deck, proxy), { lots: { lot.id => "1" }, shown: { lot.id => "3" } } ],
      [ :get, new_deck_proxy_copy_path(deck, proxy) ],
      [ :post, deck_proxy_copy_path(deck, proxy), { lot: { quantity: "1", finish: "nonfoil", condition: "", price_paid: "" }, shown_quantity: "2" } ],
      [ :get, edit_wish_path(wish) ], [ :patch, wish_path(wish), { wish: { quantity: "1" } } ], [ :delete, wish_path(wish) ],
      [ :get, new_wish_removal_path(wish) ], [ :get, new_wish_acquisition_path(wish) ],
      [ :post, wish_acquisition_path(wish), { lot: { quantity: "1", finish: "nonfoil" }, shown: Wish::GotIt.shown_for(wish) } ],
      [ :post, wish_acquisition_undo_path(theirs.acquisition) ], [ :post, collection_bulk_removal_undo_path(theirs.removal) ],
      [ :post, collection_number_entry_line_undo_path(theirs.line) ], [ :post, scanner_sitting_entry_undo_path(theirs.entry) ]
    ]
  end

  # The requests of {requests_naming} that were answered with anything but a 404.
  def answered(theirs, kind:)
    requests_naming(theirs, kind:).filter_map do |verb, path, params|
      public_send(verb, path, params: (params || {}).merge(kind))
      "#{verb.upcase} #{path} => #{response.status}" unless response.status == 404
    end
  end

  # What of +theirs+ any page of the requester's shows, an export included. A card is catalog data, so its own pages name it;
  # its name is looked for on the pages that list a collection.
  def shown_of(theirs, kind:)
    listing = [ collection_path(view: "grid"), collection_path(view: "table"), collection_path(bulk: 1),
      collection_path(view: "table", location: theirs.place.id), locations_path, decks_path, wishes_path,
      collection_number_entry_path(type: "mtg", set: set.code, language: "en"), scanner_path, household_path, more_path,
      edit_currency_path, new_collection_import_preview_path, collection_export_path(kind) ]
    card_pages = [ catalog_entry_path(theirs.card), new_catalog_entry_lot_path(theirs.card), new_catalog_entry_deck_addition_path(theirs.card),
      new_catalog_entry_wish_addition_path(theirs.card), new_scanner_sitting_ending_path ]
    marks = %w[binder deck note].map { "#{theirs.mark} #{it}" }

    (listing.product([ marks + [ "#{theirs.mark} Dragon" ] ]) + card_pages.product([ marks ])).flat_map do |path, looked_for|
      get path
      # A page that didn't answer would show nothing whatever it was allowed to read.
      expect(response).to have_http_status(:ok), path if listing.include?(path)
      looked_for.filter_map { "#{path} shows #{it}" if response.body.include?(it) }
    end
  end

  def blob_paths(upload)
    blob = upload.file.blob
    token = ActiveStorage.verifier.generate({ key: blob.key, content_type: blob.content_type, disposition: "attachment",
      service_name: blob.service_name }, expires_in: 5.minutes, purpose: :blob_key)
    [ rails_blob_path(blob), rails_disk_service_path(token, filename: blob.filename) ]
  end

  def blob_answers(paths)
    paths.map do |path|
      get path
      response.status
    end
  end

  describe "what a session does in the household collection (AC-3.1, AC-3.2)" do
    let!(:card) { import_printing(name: "Shared Dragon", set:, number: "1", language: "en") }
    let!(:second) { import_printing(name: "Shared Wurm", set:, number: "2", language: "en") }

    # Sam, working in the household collection, makes one of each kind of record through its own page.
    def sam_files_everything
      as(sam, household: true)
      kind = drawn_for_household
      post catalog_entry_lots_path(card), params: { lot: { quantity: "2", finish: "nonfoil" }, **kind }
      post locations_path, params: { location: { name: "Shared binder" }, **kind }
      post decks_path, params: { deck: { name: "Shared deck", format: "mtg/casual" }, **kind }
      deck = shared.decks.sole
      post deck_zone_proxies_path(deck, "main"), params: { proxy: { entry: card.external_key, finish: "nonfoil", quantity: "1" }, **kind }
      post catalog_entry_wish_additions_path(card), params: { wish: { printing: "this", finish: "", quantity: "3", note: "Shared note", price: "" }, **kind }
      got_it(shared.wishes.sole, kind:)
      number_line("2", kind:)
      scan(second, kind:)
    end

    # What the household collection holds after sam_files_everything, one of each.
    def filed = [ shared.lots.find_by!(catalog_entry_id: card.id), shared.locations.places.sole, shared.decks.sole, shared.deck_proxies.sole, shared.wishes.sole ]

    # The other member, switched to the household collection by the switch itself.
    def ada_switches
      as(ada, household: false)
      post working_collection_path, params: { kind: "shared", return_to: collection_path }
    end

    it "files every one of its writes in the household's account and none in the member's own", :aggregate_failures do
      sam_files_everything

      expect(shared.lots.sum(:quantity)).to eq(5) # 2 added, 1 got, 1 by number, 1 scanned
      expect(shared.locations.places.pluck(:name)).to eq([ "Shared binder" ])
      expect([ shared.decks.count, shared.deck_proxies.count, shared.wishes.count, shared.wish_acquisitions.count ]).to eq([ 1, 1, 1, 1 ])
      expect(shared.number_entry(sam).lines.count).to eq(1)
      expect(shared.scanner_sitting(sam).entries.count).to eq(1)
      expect(snapshot(sam.account).drop(1)).to all(be_empty)
      expect(snapshot(ada.account).drop(1)).to all(be_empty)
    end

    it "lets the other member see them", :aggregate_failures do
      sam_files_everything
      deck = shared.decks.sole
      ada_switches

      { collection_path(view: "table") => [ "Shared Dragon", "Shared Wurm" ], locations_path => [ "Shared binder" ], decks_path => [ "Shared deck" ],
        deck_path(deck) => [ "Shared Dragon" ], wishes_path => [ "Shared Dragon" ], catalog_entry_path(card) => [ "Shared deck" ] }.each do |path, names|
        get path
        expect(response.body).to include(*names), path
      end
    end

    it "lets the other member change them", :aggregate_failures do
      sam_files_everything
      lot, place, deck, proxy, wish = filed
      ada_switches
      kind = drawn_for_household

      patch lot_path(lot), params: { lot: { quantity: "7" }, **kind }
      patch location_path(place), params: { location: { name: "Renamed binder" }, **kind }
      patch deck_path(deck), params: { location: { name: "Renamed deck" }, **kind }
      patch deck_proxy_path(deck, proxy), params: { proxy: { quantity: "4" }, **kind }
      patch wish_path(wish), params: { wish: { printing: "this", finish: "", quantity: "9", note: "", price: "" }, **kind }

      expect([ lot.reload.quantity, place.reload.name, deck.location.reload.name, proxy.reload.quantity, wish.reload.quantity ])
        .to eq([ 7, "Renamed binder", "Renamed deck", 4, 9 ])
    end

    it "lets the other member remove them", :aggregate_failures do
      sam_files_everything
      _lot, place, deck, proxy, wish = filed
      ada_switches
      kind = drawn_for_household

      delete deck_proxy_path(deck, proxy), params: kind
      shared.lots.ids.each { delete lot_path(it), params: kind }
      delete deck_path(deck), params: kind
      delete wish_path(wish), params: kind
      delete location_path(place), params: kind

      expect([ shared.lots, shared.locations, shared.decks, shared.deck_proxies, shared.wishes ].map(&:count)).to eq([ 0 ] * 5)
    end
  end

  # Sam's own collection, asked for by the household's manager, who is also an admin of the instance (decision 8).
  [ false, true ].each do |household|
    describe "a member's own collection, to the manager working in #{household ? "the household collection" : "their own"} (AC-4.1)" do
      let!(:theirs) { furnish(sam, "Sam", number: "1") }
      let!(:mine) { furnish(ada, "Ada", number: "2", household:) }

      define_method(:kind) { kind_of(household) }

      # Writes on the requester's own records that name one of +theirs+ by id.
      def writes_naming(theirs, mine)
        [
          [ :post, lot_crossing_path(mine.lot), { move: { copies: "1", location_id: theirs.place.id }, **crossing_fields(kind) } ],
          # The bulk move of spec 140, of the requester's selection, which the example ticks first.
          [ :post, collection_crossing_path, { move: { location_id: theirs.place.id }, counted: "0" * 64, **crossing_fields(kind) } ],
          [ :patch, lot_path(mine.lot), { lot: { quantity: "1", location_id: theirs.place.id } } ],
          [ :patch, lot_path(mine.lot), { lot: { quantity: "1", location_id: theirs.zone.id } } ],
          [ :post, lot_move_path(mine.lot), { move: { copies: "1", location_id: theirs.place.id } } ],
          [ :post, catalog_entry_lots_path(mine.card), { lot: { quantity: "1", finish: "nonfoil", location_id: theirs.place.id } } ],
          [ :post, catalog_entry_deck_additions_path(mine.card), { zone_id: theirs.zone.id, quantity: "1", use: "proxy:nonfoil" } ],
          [ :post, wish_acquisition_path(mine.wish), { lot: { quantity: "1", finish: "nonfoil", location_id: theirs.place.id },
            shown: Wish::GotIt.shown_for(mine.wish.reload) } ],
          [ :get, edit_deck_proxy_path(mine.deck, theirs.proxy) ], [ :delete, deck_proxy_path(mine.deck, theirs.proxy) ]
        ]
      end

      it "answers 404 to every request that names one of its records, and changes nothing", :aggregate_failures do
        before = snapshot(sam.account)

        expect(before).to all(be_present) # every kind of record is there to be asked for
        expect(answered(theirs, kind:)).to eq([])
        expect(snapshot(sam.account)).to eq(before)
      end

      it "shows nothing of it on any page or in an export" do
        expect(shown_of(theirs, kind:)).to eq([])
      end

      it "serves nobody else its stored file" do
        expect(blob_answers(blob_paths(theirs.upload))).to eq([ 404, 404 ])
      end

      it "refuses a write of the requester's own that names one of its places, zones or proxies", :aggregate_failures do
        select_and("", mine.lot, kind:) # without a selected lot the bulk move answers 422 before it looks up the place
        before = [ snapshot(sam.account), snapshot(mine.account) ]

        statuses = writes_naming(theirs, mine).map do |verb, path, params|
          public_send(verb, path, params: (params || {}).merge(kind))
          response.status
        end

        expect(statuses).to eq([ 404 ] * 10)
        expect([ snapshot(sam.account), snapshot(mine.account) ]).to eq(before)
      end

      # These three answer as a location or a lot that has gone does, in the form that sent it, rather than with a 404.
      it "takes none of its places or lots from a form that answers in place", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the three forms, one after another
        before = snapshot(sam.account)

        patch scanner_sitting_path, params: { sitting: { location_id: theirs.place.id }, **kind }, headers: stream
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("That location isn&#39;t one of #{household ? "the household collection&#39;s" : "yours"} any more.")
        expect(response.body).not_to include("Sam binder")

        number_line(mine.number, kind:, location: theirs.place.id.to_s)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).not_to include("Sam binder")

        post deck_proxy_replacement_path(mine.deck, mine.proxy), params: { lots: { theirs.lot.id => "1" }, shown: { theirs.lot.id => "3" }, **kind }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).not_to include("Sam binder")

        expect(mine.account.lots.where(location_id: theirs.place.id)).to be_empty
        expect(snapshot(sam.account)).to eq(before)
      end

      it "leaves it alone when the requester removes, ends or applies what is their own", :aggregate_failures do
        before = snapshot(sam.account)

        select_and("remove", theirs.lot, kind:)
        expect(response.body).not_to include("Sam")
        post collection_bulk_removals_path, params: kind
        post collection_import_path, params: { fingerprint: theirs.upload.fingerprint, confirm_removal: "1", **kind }
        post collection_number_entry_ending_path, params: kind
        post scanner_sitting_ending_path, params: kind
        patch currency_path, params: { account: { currency: "SEK" }, **kind }

        expect(snapshot(sam.account)).to eq(before)
        expect(mine.account.reload.currency).to eq("SEK")
      end
    end
  end

  # One member, one browser: the session that made the records switches to the other of their two collections and asks for
  # them, the Undos it holds included.
  describe "the member's other collection (decision 8)" do
    def expect_the_other_collection_to_have_nothing_of(theirs, kind:)
      before = snapshot(theirs.account)

      expect(before).to all(be_present)
      expect(answered(theirs, kind:)).to eq([])
      expect(shown_of(theirs, kind:)).to eq([])
      expect(snapshot(theirs.account)).to eq(before)
    end

    it "has nothing of their own collection while they work in the household's", :aggregate_failures do
      theirs = furnish(sam, "Own", number: "1")
      use_household_collection(sam)

      expect_the_other_collection_to_have_nothing_of(theirs, kind: drawn_for_household)
    end

    it "has nothing of the household collection while they work in their own", :aggregate_failures do
      theirs = furnish(sam, "Shared", number: "1", household: true)
      use_own_collection(sam)

      expect_the_other_collection_to_have_nothing_of(theirs, kind: drawn_for_own)
    end
  end

  # The household collection, asked for by someone who can't reach it, on a session that says it works in the household
  # collection: theirs resolves to their own household's collection when they have one, and else to their own account.
  describe "the household collection, to a user who isn't in the household (AC-4.2)" do
    # The household's records and its stored file as furnished, every kind of record there to be asked for.
    def furnished_household_by(user)
      theirs = furnish(user, "Shared", number: "1", household: true)
      expect(snapshot(shared)).to all(be_present)
      [ theirs, blob_paths(theirs.upload) ]
    end

    def expect_no_way_in(theirs, file, user, kind:)
      use_household_collection(user)
      before = snapshot(shared)

      expect(answered(theirs, kind:)).to eq([])
      expect(shown_of(theirs, kind:)).to eq([])
      expect(blob_answers(file)).to eq([ 404, 404 ])
      expect(snapshot(shared)).to eq(before)
    end

    it "gives nothing to a user alone in another household", :aggregate_failures do
      theirs, file = furnished_household_by(ada)
      eve = create(:user, name: "Eve")
      as(eve, household: false)

      expect_no_way_in(theirs, file, eve, kind: drawn_for_own)
    end

    it "gives nothing to a member of another household that has a collection of its own", :aggregate_failures do
      theirs, file = furnished_household_by(ada)
      eve, = household_of_two
      as(eve, household: false)

      expect_no_way_in(theirs, file, eve, kind: drawn_for_household)
    end

    # Sam's browser stays signed in, so the session asking is the one that made the records, its Undos included.
    it "gives nothing to a member who was removed, not even what they made there", :aggregate_failures do
      theirs, file = furnished_household_by(sam)
      Household::Leaving.new(user: ada).remove!(sam.id)

      expect_no_way_in(theirs, file, sam, kind: drawn_for_own)
    end
  end
end
