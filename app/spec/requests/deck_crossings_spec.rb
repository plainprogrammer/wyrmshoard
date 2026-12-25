require "rails_helper"

# Spec 141 Stories 1 to 3: the menu item, the confirmation and the send that move a whole deck between a member's own
# collection and the household's.
RSpec.describe "Moving a deck to the other collection", type: :request do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def account = member.account

  def deck_in(collection, name: "Goblins", **attributes) = create(:deck, account: collection, name:, **attributes)

  def stock(deck, copies: 0, proxies: 0, zone: "main", **attributes)
    create(:lot, account: deck.account, entry:, finish: "nonfoil", quantity: copies, location: deck.zone(zone), **attributes) if copies.positive?
    create(:deck_proxy, account: deck.account, zone: deck.zone(zone), entry:, quantity: proxies) if proxies.positive?
    deck
  end

  # A deck of +size+ lots and +size+ proxies, each of its own printing and each lot with a price paid.
  def stocked(name:, size:)
    deck = deck_in(account, name:)
    size.times do
      printing = create(:mtg_printing).entry
      create(:lot, account:, entry: printing, finish: "nonfoil", price_paid_cents: 100, location: deck.zone("main"))
      create(:deck_proxy, account:, zone: deck.zone("main"), entry: printing)
    end
    deck
  end

  def stamp = Household::Crossing.stamp(shared)

  def state = [ Location, Deck, Lot, Deck::Proxy ].map { it.order(:id).map(&:attributes) }

  def page_html = Nokogiri::HTML5(response.body)

  def texts(selector) = page_html.css(selector).map { it.text.squish }

  def field(name) = page_html.at_css(%(main input[name="#{name}"]))&.[]("value")

  def menu = page_html.css(".c-item__actions .c-menu__list > *").map { it["class"] == "c-menu__sep" ? :separator : it.text.squish }

  # What the confirmation sends; a nil leaves its field out.
  def move(deck, to: "shared", stamp: self.stamp, kind: (to == "shared" ? "personal" : "shared"), headers: {})
    post deck_crossing_path(deck), headers:, params: { kind:, direction: to, household_stamp: stamp }.compact
  end

  # The rows of the Decks page: name, cards, owned and proxies.
  def listed_decks
    get decks_path
    page_html.css(".c-table tbody tr").map do |row|
      cells = row.css("td").map { it.text.squish }
      [ row.at_css("a").text, cells[2], cells[3], cells[4] ]
    end
  end

  def switch_to(kind) = post(working_collection_path, params: { kind:, return_to: collection_path })

  def expect_not_found(context = nil)
    expect(response).to have_http_status(:not_found), "#{context} answered #{response.status}"
  end

  def expect_both_404(deck, context, to: "shared")
    get new_deck_crossing_path(deck)
    expect_not_found("GET #{context}")
    move(deck, to:)
    expect_not_found("POST #{context}")
  end

  describe "the menu" do
    it "offers the move in the deck's menu", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- both collections
      sign_in_as(member)
      mine = deck_in(account)

      get deck_path(mine)
      expect(menu).to eq([ "Change format", "Move to household collection…", :separator, "Remove deck" ])
      expect(page_html.at_css(".c-menu__list a[href='#{new_deck_crossing_path(mine)}']")&.[]("class")).to eq("c-menu__item")
      get decks_path
      expect(response.body).not_to include(new_deck_crossing_path(mine), "Move to household")

      use_household_collection(member)
      theirs = deck_in(shared)
      get deck_path(theirs)
      expect(menu).to eq([ "Change format", "Move to my collection…", :separator, "Remove deck" ])
      expect(page_html.at_css(".c-menu__list a[href='#{new_deck_crossing_path(theirs)}']")).to be_present
      get decks_path
      expect(response.body).not_to include(new_deck_crossing_path(theirs), "Move to my collection")
    end

    it "offers nothing where households don't show", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a member alone, then one removed
      loner = create(:user)
      deck = deck_in(loner.account)
      sign_in_as(loner)
      before = state

      get deck_path(deck)
      expect(menu).to eq([ "Change format", :separator, "Remove deck" ])
      get new_deck_crossing_path(deck)
      expect_not_found("the page")
      [ {}, { kind: "personal" } ].each do |fields|
        post deck_crossing_path(deck), params: { direction: "shared", household_stamp: "0" * 64, **fields }
        expect_not_found(fields)
      end
      expect(state).to eq(before)

      sign_in_as(member)
      mine = deck_in(account)
      drawn = stamp
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      before = state
      move(mine, stamp: drawn)
      expect_not_found("a member removed since the page was drawn")
      expect(state).to eq(before)
    end
  end

  describe "the confirmation" do
    before { sign_in_as(member) }

    def expect_the_confirmation(deck, heading:, sentence:, kind:, direction:)
      expect(response).to have_http_status(:ok)
      expect(texts("main.c-main.c-page.c-decks.c-household section.c-confirm h1.c-pagehead__title")).to eq([ heading ])
      expect(texts("section.c-confirm p")).to eq([ sentence ])
      expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ kind, direction, stamp ])
      expect(page_html.at_css("section.c-confirm form")["action"]).to eq(deck_crossing_path(deck))
      expect(texts("section.c-confirm .c-form__actions button.c-btn--primary")).to eq([ "Move deck" ])
      expect(page_html.css("section.c-confirm a.c-btn--secondary").map { [ it.text, it["href"] ] }).to eq([ [ "Cancel", deck_path(deck) ] ])
    end

    it "draws the confirmation", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one page read in each direction
      mine = stock(stock(deck_in(account), copies: 70, proxies: 2), copies: 4, zone: "sideboard")
      theirs = stock(deck_in(shared), copies: 74, proxies: 2)
      before = state

      get new_deck_crossing_path(mine)
      expect_the_confirmation(mine, heading: "Move Goblins to the household collection?",
        sentence: "It moves whole, with 74 copies and 2 proxies in its zones. Everyone in the household can see and change it there.",
        kind: "personal", direction: "shared")
      expect(texts("title")).to eq([ "Move deck · Wyrm's Hoard" ])
      expect(state).to eq(before)

      use_household_collection(member)
      get new_deck_crossing_path(theirs)
      expect_the_confirmation(theirs, heading: "Move Goblins to your collection?",
        sentence: "It moves whole, with 74 copies and 2 proxies in its zones. Only you can see it there.",
        kind: "shared", direction: "personal")
      expect(texts("title")).to eq([ "Move deck · Household · Wyrm's Hoard" ])
      expect(state).to eq(before)
    end

    it "words the contents", :aggregate_failures do
      { [ 1, 1 ] => "It moves whole, with 1 copy and 1 proxy in its zones.",
        [ 74, 0 ] => "It moves whole, with 74 copies in its zones.",
        [ 0, 2 ] => "It moves whole, with 2 proxies in its zones.",
        [ 0, 0 ] => "It moves whole. Its zones are empty.",
        [ 1_200, 1_001 ] => "It moves whole, with 1,200 copies and 1,001 proxies in its zones." }.each do |(copies, proxies), sentence|
        get new_deck_crossing_path(stock(deck_in(account, name: "Deck #{copies}-#{proxies}"), copies:, proxies:))

        expect(texts("section.c-confirm p")).to eq([ "#{sentence} Everyone in the household can see and change it there." ])
      end
    end

    it "names the currency when prices paid change meaning", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of decks
      priced = stock(deck_in(account), copies: 1, price_paid_cents: 400)
      free = stock(deck_in(account, name: "Elves"), copies: 1, proxies: 1)
      create(:lot, account:, entry:, price_paid_cents: 400) # unplaced: it doesn't move
      says = lambda do |deck|
        get new_deck_crossing_path(deck)
        texts("section.c-confirm p").drop(1)
      end

      expect(says.call(priced)).to eq([])
      shared.update!(currency: "GBP")
      expect(says.call(priced)).to eq([ "Prices paid stay as written and are read in GBP there." ])
      expect(says.call(free)).to eq([])
    end

    it "asks no more queries for a larger deck", :aggregate_failures do
      shared.update!(currency: "GBP") # so the page also asks whether a price paid moves
      small = stocked(name: "Small", size: 2)
      large = stocked(name: "Large", size: 20)
      counted = ->(deck) { count_queries { get new_deck_crossing_path(deck) }.tap { expect(response).to have_http_status(:ok) } }
      counted.call(small) # warm

      expect(counted.call(large)).to eq(counted.call(small))
    end
  end

  describe "a move" do
    before { sign_in_as(member) }

    def expect_moved(line)
      expect(response).to have_http_status(:see_other).and redirect_to(decks_path)
      expect(flash[:notice]).to eq(line)
      follow_redirect!
      expect(texts(".c-status__message")).to eq([ line ])
    end

    it "moves and says so", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the move and the move back
      expect(Membership.find_by!(user: member)).not_to be_manager
      mine = stock(deck_in(account), copies: 74, proxies: 2)
      counts = [ [ "Goblins", "76", "74", "Proxy 2" ] ]
      expect(listed_decks).to eq(counts)

      move(mine)
      expect_moved("Moved Goblins to the household collection.")
      expect(listed_decks).to eq([])
      switch_to("shared")
      expect(listed_decks).to eq(counts)

      move(shared.decks.sole, to: "personal")
      expect_moved("Moved Goblins to your collection.")
      expect(listed_decks).to eq([])
      switch_to("personal")
      expect(listed_decks).to eq(counts)
    end

    it "the other member uses the moved deck", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- each use, one after another
      move(stock(deck_in(account), copies: 3))
      expect(response).to have_http_status(:see_other)
      owner = household.first
      reset!
      sign_in_as(owner)
      use_household_collection(owner)
      expect(listed_decks.map(&:first)).to eq([ "Goblins" ])
      deck = shared.decks.sole

      patch deck_path(deck), params: { location: { name: "Orcs" }, **drawn_for_household }
      expect(flash[:notice]).to eq("Renamed “Goblins” to “Orcs” in the household collection.")
      post lot_move_path(shared.lots.sole), params: { move: { copies: "3", location_id: "" }, **drawn_for_household }
      expect(shared.lots.sole).to have_attributes(quantity: 3, location_id: nil)
      delete deck_path(deck), params: drawn_for_household
      expect(flash[:notice]).to eq("Removed “Orcs” in the household collection.")
      expect(shared.decks).to be_empty
    end

    it "shows the refusal", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- both refusals, each way
      refused = lambda do |deck, sentence, to: "shared"|
        before = state
        move(deck, to:)

        expect(response).to have_http_status(:conflict)
        expect(texts("main.c-main.c-page.c-decks.c-household section.c-confirm h1.c-pagehead__title")).to eq([ "Goblins can't move yet" ])
        expect(texts("section.c-confirm p")).to eq([ sentence ])
        expect(page_html.css("section.c-confirm a, section.c-confirm button").map { [ it.text, it["href"] ] })
          .to eq([ [ "Back to Goblins", deck_path(deck) ] ])
        expect(texts("title").sole).to start_with("Move deck · ")
        expect(state).to eq(before)
      end
      fill_up = lambda do |collection|
        now = Time.current
        Location.insert_all!(Array.new(Location::MAX_PER_ACCOUNT - collection.locations.top_level.count) do
          { account_id: collection.id, kind: "place", name: "Box #{it}", name_key: "box #{it}", created_at: now, updated_at: now }
        end)
      end
      mine = stock(deck_in(account), copies: 1)

      get new_deck_crossing_path(mine) # drawn while the name is free
      expect(response).to have_http_status(:ok)
      taken = create(:location, account: shared, name: "goblins")
      refused.call(mine, "The household collection already has a place or a deck named “Goblins”. Rename one of them, then move the deck.")
      taken.destroy!
      fill_up.call(shared)
      refused.call(mine, "The household collection already has 500 places and decks. Remove one, then move the deck.")

      use_household_collection(member)
      shared.locations.places.delete_all
      theirs = stock(deck_in(shared), copies: 1)
      mine.rename("Elves")
      get new_deck_crossing_path(theirs)
      expect(response).to have_http_status(:ok)
      mine.rename("goblins")
      refused.call(theirs, "Your collection already has a place or a deck named “Goblins”. Rename one of them, then move the deck.", to: "personal")
      mine.rename("Elves")
      fill_up.call(account)
      refused.call(theirs, "Your collection already has 500 places and decks. Remove one, then move the deck.", to: "personal")
    end

    it "lands a stale page", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of stale pages
      mine = stock(deck_in(account), copies: 1)
      get new_deck_crossing_path(mine)
      drawn = field("household_stamp")
      use_household_collection(member)
      before = state

      move(mine, stamp: drawn, headers: { "HTTP_REFERER" => new_deck_crossing_url(mine) })
      expect(response).to have_http_status(:see_other).and redirect_to(decks_path)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(state).to eq(before)

      use_own_collection(member)
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      join_household(member, of: create(:user))
      before = state
      [ drawn, nil, drawn.tr("0-9a-f", "1-9a-f0") ].each do |sent|
        move(mine, stamp: sent)

        expect(response).to have_http_status(:see_other).and redirect_to(decks_path)
        expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again."), "for #{sent.inspect}"
      end
      expect(state).to eq(before)
    end

    it "404 for a wrong direction", :aggregate_failures do
      mine = stock(deck_in(account), copies: 1)
      shared
      before = state

      [ nil, "personal", "other" ].each do |direction|
        post deck_crossing_path(mine), params: { kind: "personal", direction:, household_stamp: stamp }.compact
        expect_not_found(direction.inspect)
      end
      expect(state).to eq(before)
    end

    it "404 for a deck that isn't the working collection's", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of ids
      mine = stock(deck_in(account), copies: 1)
      shared
      others = [ deck_in(create(:user).account), deck_in(household.first.account), deck_in(shared, name: "Elves") ]
      ids = [ create(:location, account:).id, mine.zone("main").id, "#{mine.location_id}abc" ]
      before = state

      (others + ids).each { expect_both_404(it, it.inspect) }
      expect(state).to eq(before)

      move(mine)
      expect(response).to have_http_status(:see_other)
      move(mine)
      expect_not_found("a second press")
    end

    it "leaves the deck's old addresses answering 404", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a table of addresses
      mine = stock(deck_in(account), copies: 1, proxies: 1)
      proxy = mine.proxies.sole
      addresses = [ deck_path(mine), edit_deck_path(mine), edit_deck_format_path(mine), new_deck_removal_path(mine), deck_check_path(mine),
        new_deck_zone_proxy_path(mine, "main"), edit_deck_proxy_path(mine, proxy), new_deck_crossing_path(mine) ]
      move(mine)
      expect(response).to have_http_status(:see_other)

      %w[personal shared].each do |kind|
        switch_to(kind)
        addresses.each do |path|
          get path
          expect_not_found("#{kind}: GET #{path}")
        end
        post deck_selection_path(mine), params: { kind: }
        expect_not_found("#{kind}: bulk mode")
        move(mine, to: (kind == "personal" ? "shared" : "personal"))
        expect_not_found("#{kind}: the move")
      end
    end

    it "lets a household of one take its deck", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the move, then what is left
      owner, leaver = household_of_two
      leaver.destroy!
      collection = household_collection_of(owner)
      deck = stock(deck_in(collection), copies: 1)
      reset!
      sign_in_as(owner)
      use_household_collection(owner)

      move(deck, to: "personal", stamp: Household::Crossing.stamp(collection))

      expect(response).to have_http_status(:see_other).and redirect_to(decks_path)
      expect(owner.account.decks.map(&:name)).to eq([ "Goblins" ])
      expect(collection.locations).to be_empty
      use_own_collection(owner)
      get deck_path(owner.account.decks.sole)
      expect(menu).to eq([ "Change format", :separator, "Remove deck" ])
      get new_deck_crossing_path(owner.account.decks.sole)
      expect_not_found("with an empty household collection")
    end
  end

  it "sends a visitor to sign in", :aggregate_failures do
    mine = stock(deck_in(account), copies: 1)
    shared
    before = state

    get new_deck_crossing_path(mine)
    expect(response).to redirect_to(new_session_path)
    move(mine, stamp: "0" * 64)
    expect(response).to redirect_to(new_session_path)
    expect(state).to eq(before)
  end
end
