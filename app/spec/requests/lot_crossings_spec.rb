require "rails_helper"

# Spec 139 Stories 1 to 4: the page and the send that move a lot's copies between a member's own collection and the
# household's.
RSpec.describe "Moving a lot's copies to the other collection", type: :request do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def account = member.account

  def lot_in(collection, quantity: 3, finish: "nonfoil", condition: "near_mint", **attributes)
    create(:lot, account: collection, entry:, finish:, condition:, quantity:, **attributes)
  end

  def own_lot(**attributes) = lot_in(account, **attributes)

  def shown = "#{entry.name} (#{entry.set.code.upcase} · #{entry.number})"

  def stamp = Household::Crossing.stamp(shared)

  def state = Lot.order(:id).map(&:attributes)

  def page_html = Nokogiri::HTML5(response.body)

  def texts(selector) = page_html.css(selector).map { it.text.squish }

  def field(name) = page_html.at_css(%(input[name="#{name}"]))&.[]("value")

  def options = texts('select[name="move[location_id]"] option')

  # What the move page sends; a nil leaves its field out.
  def move(lot, to: "shared", stamp: self.stamp, kind: (to == "shared" ? "personal" : "shared"), copies: "1", location_id: "",
    address: {}, headers: {})
    post lot_crossing_path(lot, **address), headers:,
      params: { kind:, direction: to, household_stamp: stamp, move: { copies:, location_id: }.compact }.compact
  end

  def expect_the_page(heading:, stats:, label:, places:, hint:, button:, kind:, direction:)
    expect(response).to have_http_status(:ok)
    expect(texts("main.c-main.c-page.c-household h1.c-pagehead__title")).to eq([ heading ])
    expect(texts(".c-pagehead__stats")).to eq([ stats ])
    expect(texts('label[for="move_copies"], label[for="move_location_id"]')).to eq([ "Copies", label ])
    expect(options).to eq(places)
    expect(texts(".c-field__hint")).to eq([ hint ])
    expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ kind, direction, stamp ])
    expect(page_html.at_css(".c-form input[type=submit]")["value"]).to eq(button)
    expect(texts(".c-form__actions a")).to eq([ "Cancel" ])
  end

  describe "the row menu" do
    def menu_links = page_html.css("#copies .c-menu__list a").map { [ it.text, it["href"] ] }

    def links_of(lot, move:, **address)
      [ [ "Edit copy", edit_lot_path(lot, **address) ], [ "Move copies", new_lot_move_path(lot, **address) ],
        [ move, new_lot_crossing_path(lot, **address) ], [ "Remove", new_lot_removal_path(lot, **address) ] ]
    end

    it "offers the move after Move copies when households show", :aggregate_failures do
      sign_in_as(member)
      mine = own_lot

      get catalog_entry_path(entry)
      expect(menu_links).to eq(links_of(mine, move: "Move to household collection…"))

      use_household_collection(member)
      theirs = lot_in(shared)
      get catalog_entry_path(entry, from: "collection")
      expect(menu_links).to eq(links_of(theirs, move: "Move to my collection…", from: "collection"))
    end

    it "offers nothing where households do not show", :aggregate_failures, :public_catalog do
      loner = create(:user)
      mine = lot_in(loner.account)

      get catalog_entry_path(entry)
      expect(response).to have_http_status(:ok)
      expect(menu_links).to eq([])

      sign_in_as(loner)
      get catalog_entry_path(entry)
      expect(menu_links.map(&:first)).to eq([ "Edit copy", "Move copies", "Remove" ])
      expect(menu_links.map(&:last)).not_to include(new_lot_crossing_path(mine))
    end
  end

  describe "the page" do
    before { sign_in_as(member) }

    it "draws the page both ways", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one page read in each direction
      binder = create(:location, account:, name: "Blue binder")
      create(:deck, account:, name: "Mine")
      shelf = create(:location, account: shared, name: "Shelf box")
      create(:deck, account: shared, name: "Atraxa", format: "commander")
      number = "#{entry.set.code.upcase} · #{entry.number}"

      get new_lot_crossing_path(own_lot(location: binder))

      expect_the_page(heading: "Move copies of #{shown} to the household collection",
        stats: "#{number} · Nonfoil · NM · EN · Blue binder · ×3 · in your collection", label: "Place in the household collection",
        places: [ "No location", "Shelf box", "Atraxa › Commander", "Atraxa › Main", "Atraxa › Considering" ],
        hint: "Everyone in the household can see, change and remove them there.", button: "Move to household",
        kind: "personal", direction: "shared")
      expect(texts("title")).to eq([ "Move copies · Wyrm's Hoard" ])
      expect(page_html.at_css('input[name="move[copies]"]').to_h.values_at("type", "min", "max", "value")).to eq(%w[number 1 3 3])
      expect(page_html.at_css('select[name="move[location_id]"] option[selected]')&.[]("value").to_s).to eq("")

      use_household_collection(member)
      get new_lot_crossing_path(lot_in(shared, location: shelf))

      expect_the_page(heading: "Move copies of #{shown} to your collection",
        stats: "#{number} · Nonfoil · NM · EN · Shelf box · ×3 · in the household collection", label: "Place in your collection",
        places: [ "No location", "Blue binder", "Mine › Main", "Mine › Sideboard", "Mine › Considering" ],
        hint: "Only you can see them there.", button: "Move to my collection", kind: "shared", direction: "personal")
      expect(texts("title")).to eq([ "Move copies · Household · Wyrm's Hoard" ])
    end

    it "draws the form for a destination with no place", :aggregate_failures do
      create(:location, account:)

      get new_lot_crossing_path(own_lot)

      expect(options).to eq([ "No location" ])
      expect(page_html.at_css(".c-form input[type=submit]")["value"]).to eq("Move to household")
    end

    it "says what becomes of the price only when the currencies differ", :aggregate_failures do
      cheap = own_lot(price_paid_cents: 400)
      dear = own_lot(condition: "damaged", price_paid_cents: 123_450)
      free = own_lot(condition: "lightly_played")
      says = -> { texts(".c-field__hint").grep(/Price/) }

      get new_lot_crossing_path(cheap)
      expect(says.call).to eq([])

      shared.update!(currency: "GBP")
      get new_lot_crossing_path(cheap)
      expect(says.call).to eq([ "Price paid stays 4.00 and is read in GBP there." ])
      get new_lot_crossing_path(dear)
      expect(says.call).to eq([ "Price paid stays 1234.50 and is read in GBP there." ])
      get new_lot_crossing_path(free)
      expect(says.call).to eq([])
    end

    it "lands the switch on the card's page", :aggregate_failures do
      lot = own_lot
      shared

      get new_lot_crossing_path(lot)
      switch = page_html.at_css("form.c-scope__form")
      expect(switch).to be_present
      expect(switch.css('button[name="kind"]').map { it["value"] }).to eq(%w[personal shared])

      post switch["action"], params: { kind: "shared", return_to: switch.at_css('input[name="return_to"]')["value"] }

      expect(response).to have_http_status(:see_other).and redirect_to(catalog_entry_path(entry))
    end

    # A member removed while the request runs: households showed when it asked, and the household collection is gone.
    it "answers 404 when there is no household collection any more" do
      lot = own_lot
      shared.destroy!
      allow(Current).to receive(:households_show?).and_return(true)

      get new_lot_crossing_path(lot)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a move" do
    before { sign_in_as(member) }

    def expect_said(line, address: {})
      expect(response).to have_http_status(:see_other).and redirect_to(catalog_entry_path(entry, **address))
      expect(flash[:notice]).to eq(line)
    end

    it "moves and says where", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk through every line, each way
      shelf = create(:location, account: shared, name: "Shelf box")
      binder = create(:location, account:, name: "Blue binder")
      zone = create(:deck, account: shared, name: "Atraxa").zone("main")
      some = own_lot

      move(some, copies: "2", location_id: shelf.id.to_s)
      expect_said("Moved 2 × #{shown} to the household collection, Shelf box, and 1 is still in your collection.")
      expect([ some.reload.quantity, shared.lots.where(location: shelf).sum(:quantity) ]).to eq([ 1, 2 ])
      follow_redirect!
      expect(response.body).to include("to the household collection, Shelf box, and 1 is still in your collection.")

      all = own_lot(condition: "lightly_played")
      move(all, copies: "3")
      expect_said("Moved 3 × #{shown} to the household collection.")
      expect(Lot.exists?(all.id)).to be(false)
      expect(shared.lots.find_by!(condition: "lightly_played")).to have_attributes(quantity: 3, location_id: nil)

      move(own_lot(condition: "moderately_played", quantity: 4), copies: "2", location_id: zone.id.to_s)
      expect_said("Moved 2 × #{shown} to the household collection, Atraxa › Main, and 2 are still in your collection.")

      move(own_lot(condition: "heavily_played", quantity: 2_500), copies: "1200", address: { from: "collection" })
      expect_said("Moved 1,200 × #{shown} to the household collection, and 1,300 are still in your collection.", address: { from: "collection" })

      use_household_collection(member)
      move(lot_in(shared, finish: "foil"), to: "personal", copies: "2", location_id: binder.id.to_s)
      expect_said("Moved 2 × #{shown} to your collection, Blue binder, and 1 is still in the household collection.")
      expect(account.lots.where(location: binder).sum(:quantity)).to eq(2)

      move(lot_in(shared, condition: "damaged"), to: "personal", copies: "3")
      expect_said("Moved 3 × #{shown} to your collection.")
      move(lot_in(shared, finish: "foil", condition: "damaged"), to: "personal", copies: "3", location_id: binder.id.to_s)
      expect_said("Moved 3 × #{shown} to your collection, Blue binder.")
    end

    it "runs the same statements whatever either collection holds", :aggregate_failures do
      others = ->(count) { [ account, shared ].each { |holder| count.times { create(:lot, account: holder) } } }
      counted = lambda do
        lot = create(:lot, account:, entry: create(:mtg_printing).entry, quantity: 2)
        count_queries { move(lot) }.tap { expect(response).to have_http_status(:see_other) }
      end
      others.call(1)
      counted.call # warm
      few = counted.call
      others.call(19)

      expect(counted.call).to eq(few)
    end

    it "answers 422 with the field's error", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of refusals
      refused = lambda do |lot, message, **sent|
        before = state
        move(lot, **sent)
        expect(response).to have_http_status(:unprocessable_content), "#{sent} answered #{response.status}"
        expect(texts("#move_copies-error")).to eq([ message ]), "for #{sent}"
        expect(state).to eq(before)
      end
      lot = own_lot
      [ "0", "4", "", nil, "-1", "2.5", "x" ].each { refused.call(lot, "Choose from 1 to 3 copies.", copies: it) }

      lot_in(shared, quantity: 9_998)
      refused.call(lot, "One lot can hold at most 9,999 copies.", copies: "2")

      foil = own_lot(finish: "foil")
      MTG::Printing.find_by!(entry:).update!(finishes: %w[nonfoil])
      refused.call(foil, "Finish isn't available for this printing")

      unknown = own_lot(condition: "damaged")
      unknown.update_columns(condition: "mint", lot_key: Lot.key_for("nonfoil", "mint", nil))
      refused.call(unknown, "Condition isn't a known condition")
      expect(texts(".c-pagehead__stats").sole).to include("Mint")

      [ foil, unknown ].each do |held|
        get new_lot_crossing_path(held)
        expect(response).to have_http_status(:ok)
      end
    end

    it "answers 404", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of records that are not there
      mine = own_lot
      place = create(:location, account: shared)
      gone_place = create(:location, account: shared).tap(&:destroy!)
      places = [ create(:location, account:).id, create(:location).id, create(:deck, account: shared).location.id, gone_place.id,
        "abc", "#{place.id}abc" ]
      lots = [ create(:lot, entry:), lot_in(household.first.account), lot_in(shared, finish: "foil"),
        own_lot(condition: "damaged").tap(&:destroy!) ]
      before = state

      places.each do |id|
        move(mine, location_id: id.to_s)
        expect(response).to have_http_status(:not_found), "place #{id.inspect} answered #{response.status}"
      end
      lots.each do |lot|
        get new_lot_crossing_path(lot)
        expect(response).to have_http_status(:not_found)
        move(lot)
        expect(response).to have_http_status(:not_found)
      end
      [ nil, "personal", "sideways" ].each do |direction|
        post lot_crossing_path(mine), params: { kind: "personal", direction:, household_stamp: stamp, move: { copies: "1" } }.compact
        expect(response).to have_http_status(:not_found), "direction #{direction.inspect} answered #{response.status}"
      end
      expect(state).to eq(before)
    end

    it "refuses a page drawn before the switch", :aggregate_failures do
      lot = own_lot
      get new_lot_crossing_path(lot)
      drawn = field("household_stamp")
      use_household_collection(member)
      before = state

      move(lot, stamp: drawn, headers: { "HTTP_REFERER" => new_lot_crossing_url(lot) })

      expect(response).to have_http_status(:see_other).and redirect_to(catalog_entry_path(entry))
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(state).to eq(before)
    end

    # The member leaves the household a page of theirs was drawn in, and joins another.
    def change_household
      newcomers_host = create(:user)
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      join_household(member, of: newcomers_host)
    end

    it "moves nothing for a page drawn in the household since left", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of stamps
      lot = own_lot
      get new_lot_crossing_path(lot)
      drawn = field("household_stamp")
      change_household
      before = state
      altered = drawn.tr("0-9a-f", "1-9a-f0")

      [ { stamp: drawn }, { stamp: nil }, { stamp: altered }, { stamp: [ "x" ] },
        { stamp: drawn, headers: { "HTTP_REFERER" => decks_url } } ].each do |sent|
        move(lot, **sent)

        expect(response).to have_http_status(:see_other).and redirect_to(catalog_entry_path(entry))
        expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again."), "for #{sent}"
      end
      expect(state).to eq(before)
    end

    it "answers a household page sent after a change of household", :aggregate_failures do
      lot = lot_in(shared)
      use_household_collection(member)
      get new_lot_crossing_path(lot)
      drawn = field("household_stamp")
      change_household
      before = state

      move(lot, to: "personal", stamp: drawn)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for the household collection, and you're now in your collection.")

      use_household_collection(member)
      move(lot, to: "personal", stamp: drawn)
      expect(response).to have_http_status(:see_other).and redirect_to(collection_path)
      expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again.")
      expect(state).to eq(before)
    end
  end

  it "keeps a household of one in the household collection", :aggregate_failures do
    owner, leaver = household_of_two
    leaver.destroy!
    collection = household_collection_of(owner)
    lot = lot_in(collection, quantity: 1)
    sign_in_as(owner)
    use_household_collection(owner)

    move(lot, to: "personal", stamp: Household::Crossing.stamp(collection))
    follow_redirect!

    expect(response.body).to include("Moved 1 × #{entry.name}", "to your collection.")
    expect(Session.where(user: owner).pluck(:shared_collection)).to eq([ true ])
    expect(page_html.at_css(".c-scope")).to be_present
    expect(texts("title").sole).to include("Household")
  end

  describe "when households do not show" do
    let(:loner) { create(:user) }

    before { sign_in_as(loner) }

    def send_move(lot, **fields)
      post lot_crossing_path(lot), params: { direction: "shared", household_stamp: "0" * 64, move: { copies: "1", location_id: "" }, **fields }
    end

    it "answers 404", :aggregate_failures do
      lot = lot_in(loner.account)
      before = state

      get new_lot_crossing_path(lot)
      expect(response).to have_http_status(:not_found)
      [ {}, { kind: "personal" } ].each do |fields|
        send_move(lot, **fields)
        expect(response).to have_http_status(:not_found), "#{fields} answered #{response.status}"
      end
      expect(state).to eq(before)
    end

    it "leaves kind=shared to the drawn-for rule when households do not show", :aggregate_failures do
      lot = lot_in(loner.account)
      before = state

      send_move(lot, kind: "shared")

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for the household collection, and you're now in your collection.")
      expect(state).to eq(before)
    end
  end

  it "sends a visitor to sign in", :aggregate_failures do
    lot = own_lot
    before = state

    get new_lot_crossing_path(lot)
    expect(response).to redirect_to(new_session_path)
    move(lot, stamp: "0" * 64)
    expect(response).to redirect_to(new_session_path)
    expect(state).to eq(before)
  end
end
