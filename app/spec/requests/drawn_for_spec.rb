require "rails_helper"

# Spec 123 decision 7 and FR-2: a write lands only in the collection its page was drawn for. Each request here sends the kind
# a form would have carried and the address a browser would name as the page it was on; the landing table is spec 113
# decision 4's.
RSpec.describe "A write drawn for one collection", type: :request do
  let(:members) { household_of_two(name: "Sam") }
  let(:owner) { members.first }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }

  def for_the_household = "Nothing was changed. This page was for the household collection, and you're now in your collection."
  def for_your_own = "Nothing was changed. This page was for your collection, and you're now in the household collection."
  def reload_the_page = "Nothing was changed. Reload the page and try again."

  def referred_from(address) = address ? { "HTTP_REFERER" => address.start_with?("/") && !address.start_with?("//") ? "http://www.example.com#{address}" : address } : {}

  # Everything a write of a collector could have changed, so that "nothing was changed" is read from the rows.
  def everything = [ Account, Lot, Location, Deck, Deck::Proxy, Wish, BulkSelection, BulkRemoval ].map { |model| model.order(:id).map(&:attributes) }

  def printing(name) = import_printing(name:)

  def selection_of_everything(account, query: "")
    BulkSelection.for(Session.find_by!(user: member), account).tap do |selection|
      selection.restart!(query:, sort: CollectionTable::Sort.parse(nil, nil), all: true)
    end
  end

  %w[household own].each do |drawn|
    describe "when the page was drawn for the #{drawn} collection and the session works in the other" do
      let(:entry) { printing("Drawn Dragon") }

      define_method(:drawn_account) { drawn == "household" ? shared : member.account }
      define_method(:kind) { drawn == "household" ? drawn_for_household : drawn_for_own }
      define_method(:sentence) { drawn == "household" ? for_the_household : for_your_own }

      before do
        create(:lot, account: drawn_account, entry:, quantity: 2)
        sign_in_as(member)
        use_household_collection(member) if drawn == "own"
      end

      # Sends the write and checks that nothing changed and that it said which way round it was.
      def send_stale(verb, path, from:, params: {})
        before = everything
        public_send(verb, path, params: params.merge(kind), headers: referred_from(from))
        expect(everything).to eq(before)
        expect(response).to have_http_status(:see_other)
        expect(flash[:alert]).to eq(sentence)
      end

      it "refuses a lot added from a card page and lands on the card", :aggregate_failures do
        send_stale(:post, catalog_entry_lots_path(entry), from: new_catalog_entry_lot_path(entry),
          params: { lot: { quantity: "1", finish: "nonfoil" } })

        expect(response).to redirect_to(catalog_entry_path(entry))
      end

      it "refuses a place added and lands on Locations", :aggregate_failures do
        send_stale(:post, locations_path, from: locations_path, params: { location: { name: "Binder" } })

        expect(response).to redirect_to(locations_path)
      end

      it "refuses a deck renamed and lands on Decks", :aggregate_failures do
        deck = create(:deck, account: drawn_account)

        send_stale(:patch, deck_path(deck), from: edit_deck_path(deck), params: { location: { name: "Renamed" } })

        expect(response).to redirect_to(decks_path)
      end

      it "refuses a wish removed and lands on the Wishlist, filtered as the list was", :aggregate_failures do
        wish = create(:wish, account: drawn_account)
        list = wishes_path(q: "Gob", page: 2)

        send_stale(:delete, wish_path(wish, return_to: list), from: new_wish_removal_path(wish, return_to: list))

        expect(response).to redirect_to(wishes_path(q: "Gob"))
      end

      it "refuses a bulk condition change and lands on the table of the selection", :aggregate_failures do
        selection_of_everything(drawn_account, query: "Dragon")

        send_stale(:post, collection_condition_change_path, from: new_collection_condition_change_path, params: { condition: "lp" })

        expect(response).to redirect_to(collection_path(q: "Dragon", view: "table"))
      end

      it "refuses a currency change and lands on the Currency page", :aggregate_failures do
        send_stale(:patch, currency_path, from: edit_currency_path, params: { account: { currency: "EUR" } })

        expect(response).to redirect_to(edit_currency_path)
      end
    end
  end

  describe "what is read before the check" do
    let!(:house_lot) { owned_printing("House Dragon", account: shared) }

    before { sign_in_as(member) }

    it "looks up no record of the working collection: a household lot sent from one's own answers the refusal, not 404", :aggregate_failures do
      patch lot_path(house_lot), params: { lot: { quantity: "3", finish: "nonfoil" }, **drawn_for_household },
        headers: referred_from(edit_lot_path(house_lot))

      expect(response).to redirect_to(catalog_entry_path(house_lot.entry))
      expect(flash[:alert]).to eq(for_the_household)
      expect(house_lot.reload.quantity).to eq(1)
    end

    it "lands on the collection when the drawn-for collection can't be reached any more", :aggregate_failures do
      Membership.find_by!(user: member).update_columns(household_id: create(:user).membership.household_id)

      patch lot_path(house_lot), params: { lot: { quantity: "3", finish: "nonfoil" }, **drawn_for_household },
        headers: referred_from(edit_lot_path(house_lot))

      expect(response).to redirect_to(collection_path)
      expect(flash[:alert]).to eq(for_the_household)
    end
  end

  describe "a write that names no collection (AC-5.3)" do
    it "is refused in either collection once households show", :aggregate_failures do
      sign_in_as(member)

      post locations_path, params: { location: { name: "Binder" } }, headers: referred_from(locations_path)
      expect(flash[:alert]).to eq(reload_the_page)
      expect(response).to redirect_to(locations_path)

      use_household_collection(member)
      post locations_path, params: { location: { name: "Binder" } }
      expect(flash[:alert]).to eq(reload_the_page)
      expect(response).to redirect_to(collection_path)
      expect(Location.count).to eq(0)
    end

    it "is refused for a household of one whose household collection holds something", :aggregate_failures do
      create(:lot, account: shared, entry: printing("House Card"))
      member.destroy!
      sign_in_as(owner)

      post locations_path, params: { location: { name: "Binder" } }

      expect(flash[:alert]).to eq(reload_the_page)
      expect(Location.count).to eq(0)
    end

    it "writes as before for a person whose households don't show", :aggregate_failures do
      alone = sign_in_as(create(:user))

      post locations_path, params: { location: { name: "Binder" } }

      expect(response).to redirect_to(locations_path)
      expect(alone.account.locations.pluck(:name)).to eq([ "Binder" ])
    end

    it "refuses a kind the session doesn't work in, households showing or not, and one that is no kind", :aggregate_failures do
      sign_in_as(create(:user))

      post locations_path, params: { location: { name: "Binder" }, **drawn_for_household }
      expect(flash[:alert]).to eq(for_the_household)

      [ "both", "", [ "personal" ], { "a" => "personal" } ].each do |kind|
        post locations_path, params: { location: { name: "Binder" }, kind: }
        expect(flash[:alert]).to eq(reload_the_page), "kind #{kind.inspect} said #{flash[:alert].inspect}"
      end
      expect(Location.count).to eq(0)
    end

    it "restores nothing for an Undo (AC-9.2)", :aggregate_failures do
      lot = owned_printing("Own Goblin", account: member.account)
      sign_in_as(member)
      selection_of_everything(member.account)
      post collection_bulk_removals_path, params: drawn_for_own
      removal = flash[:undo]

      post collection_bulk_removal_undo_path(removal), params: { return_to: collection_path }

      expect(flash[:alert]).to eq(reload_the_page)
      expect(response).to redirect_to(collection_path)
      expect(Lot.exists?(lot.id)).to be(false)
      expect(Lot.where(account: member.account)).to be_empty
    end
  end

  describe "the export (decision 7)" do
    before do
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      sign_in_as(member)
    end

    it "refuses a mismatch and a missing kind, and sends no file", :aggregate_failures do
      [ [ drawn_for_household, for_the_household ], [ {}, reload_the_page ] ].each do |params, sentence|
        get collection_export_path(params), headers: referred_from(more_path)

        expect(response).to redirect_to(more_path)
        expect(response.headers["Content-Disposition"]).to be_nil
        expect(response.body).not_to include("Own Goblin")
        expect(flash[:alert]).to eq(sentence)
      end
    end

    it "sends the file of the collection the link was drawn for", :aggregate_failures do
      get collection_export_path(drawn_for_own)

      expect(response.headers["Content-Disposition"]).to start_with("attachment")
      expect(response.body).to include("Own Goblin")
    end
  end

  it "ignores account_id, household_id and user_id (AC-4.3)", :aggregate_failures do
    sign_in_as(member)
    foreign = { account_id: shared.id, user_id: owner.id, household_id: create(:user).membership.household_id }

    post locations_path, params: { location: { name: "Binder" }, **foreign, **drawn_for_household }
    expect(flash[:alert]).to eq(for_the_household)

    post locations_path, params: { location: { name: "Binder" }, **foreign, **drawn_for_own }
    expect(member.account.locations.pluck(:name)).to eq([ "Binder" ])
    expect(Location.where.not(account: member.account)).to be_empty
  end

  describe "where a refused write lands (AC-2.3, spec 113 decision 4)" do
    let!(:house_lot) { owned_printing("House Dragon", account: shared) }

    def entry = house_lot.entry
    def identity = entry.identity

    before { sign_in_as(member) }

    # One write drawn for the household collection, sent from the own one, as if the form had been on the page +address+.
    def landing_from(address)
      post locations_path, params: { location: { name: "Nope" }, **drawn_for_household }, headers: referred_from(address)
      response.location&.delete_prefix("http://www.example.com")
    end

    def expect_landings(rows)
      rows.each { |from, to| expect(landing_from(from)).to eq(to), "from #{from.inspect} landed on #{landing_from(from).inspect}, not #{to}" }
    end

    it "keeps the collection's view, name filter and sort, and ends bulk mode", :aggregate_failures do
      expect_landings(
        collection_path(view: "grid", q: "a", location: "3", page: 2) => collection_path(view: "grid", q: "a"),
        collection_path(view: "table", sort: "name", dir: "desc") => collection_path(view: "table", sort: "name", dir: "desc"),
        collection_path(bulk: 1, q: "a", location: "none", page: 2) => collection_path(q: "a"),
        "/" => collection_path
      )
    end

    it "sends a deck's pages to Decks and a location's to Locations", :aggregate_failures do
      expect_landings(
        decks_path => decks_path,
        new_deck_path => decks_path,
        deck_path(7) => decks_path,
        edit_deck_path(7) => decks_path,
        new_deck_removal_path(7) => decks_path,
        deck_check_path(7) => decks_path,
        new_deck_proxy_replacement_path(7, 9) => decks_path,
        new_deck_zone_proxy_path(7, "main") => decks_path,
        locations_path => locations_path,
        edit_location_path(7) => locations_path,
        new_location_removal_path(7) => locations_path
      )
    end

    it "keeps the Wishlist's name filter and sort, from its own address or the one a wish's form came from", :aggregate_failures do
      list = wishes_path(q: "a", sort: "name", page: 2)
      expect_landings(
        list => wishes_path(q: "a", sort: "name"),
        edit_wish_path(7, return_to: list) => wishes_path(q: "a", sort: "name"),
        new_wish_acquisition_path(7, return_to: list) => wishes_path(q: "a", sort: "name"),
        edit_wish_path(7, return_to: "https://evil.example/wishlist?q=x") => wishes_path,
        edit_wish_path(7, return_to: catalog_entry_path(entry)) => wishes_path
      )
    end

    it "keeps search, a card page and printings as they were", :aggregate_failures do
      [ catalog_entries_path(q: "a", set: "x", page: 2), catalog_entry_path(entry, from: "collection"),
        catalog_identity_path(identity, set: "x") ].each { expect(landing_from(it)).to eq(it) }
    end

    # A doubled slash after the host is a path here, and would be another host's address if it were sent back as it came.
    it "builds its own path from an address, never echoing one that starts with two slashes" do
      expect(landing_from("http://www.example.com//catalog/entries?q=a")).to eq(catalog_entries_path(q: "a"))
    end

    it "sends a lot's forms and the adding forms to the card", :aggregate_failures do
      expect_landings(
        edit_lot_path(house_lot, from: "collection", return_to: collection_path) => catalog_entry_path(entry, from: "collection"),
        new_lot_removal_path(house_lot) => catalog_entry_path(entry),
        new_lot_move_path(house_lot) => catalog_entry_path(entry),
        new_catalog_entry_lot_path(entry, from: "collection") => catalog_entry_path(entry, from: "collection"),
        new_catalog_entry_deck_addition_path(entry) => catalog_entry_path(entry),
        new_catalog_entry_wish_addition_path(entry) => catalog_entry_path(entry),
        new_catalog_identity_wish_addition_path(identity) => catalog_identity_path(identity),
        # Without Turbo a refused write's redraw leaves the address it was sent to.
        catalog_entry_lots_path(entry) => catalog_entry_path(entry)
      )
    end

    it "sends the bulk pages to the table", :aggregate_failures do
      expect_landings(
        new_collection_condition_change_path(page: 2) => collection_path(view: "table"),
        new_collection_move_path => collection_path(view: "table"),
        new_collection_crossing_path => collection_path(view: "table"),
        new_collection_bulk_removal_path => collection_path(view: "table")
      )
    end

    it "empties number entry, Currency and the import, and leaves More at More", :aggregate_failures do
      expect_landings(
        collection_number_entry_path(set: "abc", type: "mtg") => collection_number_entry_path,
        edit_currency_path => edit_currency_path,
        new_collection_import_preview_path => new_collection_import_preview_path,
        collection_import_preview_path => new_collection_import_preview_path, # the preview, drawn by a POST
        collection_import_path => new_collection_import_preview_path,
        more_path => more_path
      )
    end

    it "sends any other page, a foreign host, an unrecognised address and none at all to the collection", :aggregate_failures do
      [ household_path, household_membership_path, scanner_path, admin_users_path, "/nowhere/at/all", "https://evil.example/locations",
        "//evil.example/decks", "http://[", "%", "/lots/%FF/edit", "/catalog/entries/%FF/lots/new", nil ].each do |from|
        expect(landing_from(from)).to eq(collection_path), "from #{from.inspect} landed on #{landing_from(from).inspect}"
      end
    end

    it "sends a lot it can't find through the drawn-for collection to the collection", :aggregate_failures do
      stranger = owned_printing("Stranger's Card", account: create(:user).account)
      mine = owned_printing("Own Goblin", account: member.account)

      expect_landings(edit_lot_path(stranger) => collection_path, edit_lot_path(mine) => collection_path, "/lots/999999/edit" => collection_path)
    end
  end

  describe "what is left unchecked" do
    it "writes from sign-out and the household's own page with no kind in a household that shows", :aggregate_failures do
      sign_in_as(owner)

      post household_invitation_path
      expect(response).to redirect_to(household_path)
      expect(flash[:alert]).to be_nil

      delete household_member_path(member) # spec 122's removal, with no kind
      expect(response).to redirect_to(household_path)
      expect(Membership.where(household_id: owner.membership.household_id).count).to eq(1)

      delete session_path
      expect(response).to redirect_to(new_session_path)
      expect(Session.where(user: owner)).to be_empty
    end

    it "writes from an admin page with no kind, or with one that differs", :aggregate_failures do
      owner.update!(admin: true)
      sign_in_as(owner)

      post admin_users_path, params: { user: { name: "Ada", email_address: "ada@example.test", password: AuthenticationHelpers::PASSWORD }, **drawn_for_household }

      expect(flash[:alert]).to be_nil
      expect(User.where(name: "Ada")).to exist
    end

    # A new controller is checked unless it is named here (FR-2).
    it "is these controllers and no other" do
      Rails.application.eager_load!
      unchecked = ApplicationController.descendants.reject(&:acts_on_collection?).map(&:name).sort

      expect(unchecked).to eq(%w[
        Admin::Catalogs::OperationRetriesController Admin::Catalogs::OperationStartsController Admin::CatalogsController
        Admin::Jobs::DiscardsController Admin::Jobs::RetriesController Admin::JobsController Admin::PriceRefreshesController
        Admin::SignUpSettingsController Admin::Users::DeletionsController Admin::Users::PlansController Admin::UsersController
        EmailConfirmationsController Households::InvitationsController Households::JoinConfirmationsController Households::Members::PromotionsController Households::Members::RemovalsController
        Households::MembersController Households::Memberships::DemotionsController
        Households::Memberships::RemovalsController Households::MembershipsController HouseholdsController LicencesController
        PasswordResetsController RegistrationsController Scanner::Measurements::CapturesController Scanner::Measurements::EventsController
        Scanner::Measurements::FramingsController Scanner::Measurements::PhotosController Scanner::Measurements::ReplaysController
        Scanner::Measurements::SkipsController Scanner::Measurements::StripsController SessionsController WorkingCollectionsController
      ])
    end

    it "leaves no write of the app outside the controllers that answer to the rule" do
      writers = Rails.application.routes.routes.reject { it.verb == "GET" }.filter_map { it.defaults[:controller] }.uniq
      writers.reject! { it.start_with?("active_storage/", "rails/", "turbo/", "action_mailbox/") }

      outside = writers.map { "#{it}_controller".camelize.constantize }.reject { it <= ApplicationController }

      expect(outside).to eq([])
    end
  end
end
