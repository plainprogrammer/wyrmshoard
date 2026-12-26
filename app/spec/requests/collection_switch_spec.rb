require "rails_helper"

# Spec 123 decisions 5 and 6 (spec 113 decisions 1 to 4): the switch between a user's own collection and the household's,
# what says which of the two a page works in, and nothing of either while households don't show.
RSpec.describe "The collection switch", type: :request do
  let(:members) { household_of_two(name: "Sam") }
  let(:owner) { members.first }
  let(:member) { members.last }

  def shared = household_collection_of(member)

  def html = Nokogiri::HTML5(response.body)

  def bar = html.at_css(".c-scope")

  def pressed = bar.css(".c-seg button").to_h { [ it["value"], it["aria-pressed"] ] }

  def working_line = html.at_css(".c-appbar .c-menu__list > .c-menu__note:first-child")&.text

  def title = html.at_css("title").text

  def heading = html.at_css("h1").text.strip

  def chosen?(user) = Session.where(user:).pluck(:shared_collection).any?

  def printing(name) = import_printing(name:)

  def switch(kind, from: collection_path) = post(working_collection_path, params: { kind:, return_to: from })

  # Where the last redirect went, without the test host.
  def landed = response.location.delete_prefix("http://www.example.com")

  describe "a new session (AC-2.1)" do
    before do
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      create(:lot, account: shared, entry: printing("House Dragon"))
      sign_in_as(member)
      get collection_path
    end

    it "shows the bar with My collection pressed and the menu's line, on the member's own page", :aggregate_failures do
      expect(pressed).to eq("personal" => "true", "shared" => "false")
      expect(bar["class"]).to eq("c-scope")
      expect(bar.at_css(".c-seg[role=group]")["aria-label"]).to eq("Collection")
      expect(bar.css(".c-seg button").map { it.text.strip }).to eq([ "My collection", "Household collection" ])
      expect(bar.css(".c-seg button").map { it.css("svg").size }).to eq([ 0, 1 ])
      expect(bar.at_css(".c-scope__note")).to be_nil
      expect(working_line).to eq("Working in: My collection")
      expect([ heading, title ]).to eq([ "My collection", "My collection · Wyrm's Hoard" ])
      expect(response.body).to include("Own Goblin")
      expect(response.body).not_to include("House Dragon")
    end

    it "posts the page's own address, after the header and before the status line", :aggregate_failures do
      expect(bar.at_css("form.c-scope__form input[name=return_to]")["value"]).to eq(collection_path)
      expect(response.body.index('id="appbar"')).to be < response.body.index('class="c-scope"')
      expect(response.body.index('class="c-scope"')).to be < response.body.index('id="status"')
    end
  end

  describe "switched to the household collection (AC-2.2)" do
    before do
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      create(:lot, account: shared, entry: printing("House Dragon"))
      sign_in_as(member)
      switch("shared")
      follow_redirect!
    end

    def add_a_place
      post locations_path, params: { location: { name: "Cellar crate" }, **drawn_for_household }
      follow_redirect! # as a browser does, which is what shows the result line and uses it up
    end

    it "heads the collection page with its name and says whose it is in the bar and the menu", :aggregate_failures do
      expect([ heading, title ]).to eq([ "Household collection", "Household collection · Wyrm's Hoard" ])
      expect(bar["class"]).to eq("c-scope c-scope--household")
      expect(pressed).to eq("personal" => "false", "shared" => "true")
      expect(bar.at_css(".c-scope__note").text).to eq("#{member.membership.household.name}. Changes here are seen by everyone in it.")
      expect(working_line).to eq("Working in: Household collection")
      expect(response.body).to include("House Dragon")
      expect(response.body).not_to include("Own Goblin")
    end

    it "works there on later pages until switched back", :aggregate_failures do
      add_a_place
      expect(shared.locations.pluck(:name)).to eq([ "Cellar crate" ])

      switch("personal", from: locations_path)
      expect(landed).to eq(locations_path)
      follow_redirect!
      expect(pressed).to eq("personal" => "true", "shared" => "false")
      expect(response.body).not_to include("Cellar crate")
    end

    it "starts in one's own collection again when signed in anew" do
      delete session_path
      sign_in_as(member)
      get collection_path

      expect(heading).to eq("My collection")
    end
  end

  describe "where the switch lands (AC-2.3)" do
    before { sign_in_as(member) }

    # Presses the other collection's button on the page +address+, from the own collection.
    def from(address)
      use_own_collection(member)
      switch("shared", from: address)
      expect(chosen?(member)).to be(true)
      landed
    end

    def expect_landings(rows)
      rows.each { |address, to| expect(from(address)).to eq(to), "from #{address.inspect} did not land on #{to}" }
    end

    it "keeps the pages that stand in either collection, with their own params", :aggregate_failures do
      expect_landings(
        collection_path(view: "table", q: "a", sort: "name", dir: "desc", location: "3", page: 2) => collection_path(view: "table", q: "a", sort: "name", dir: "desc"),
        collection_path(view: "grid", bulk: 1) => collection_path(view: "grid"),
        deck_path(7) => decks_path,
        edit_location_path(7) => locations_path,
        wishes_path(q: "a", page: 2) => wishes_path(q: "a"),
        catalog_entries_path(q: "a") => catalog_entries_path(q: "a"),
        more_path => more_path
      )
    end

    it "sends a lot's forms to the card, found in the collection being left", :aggregate_failures do
      lot = create(:lot, account: member.account, entry: printing("Own Goblin"))

      expect_landings(
        edit_lot_path(lot, from: "collection") => catalog_entry_path(lot.entry, from: "collection"),
        catalog_entry_path(lot.entry, from: "collection") => catalog_entry_path(lot.entry, from: "collection")
      )
    end

    it "sends the move of a selection to the collection table (spec 140)", :aggregate_failures do
      expect_landings(new_collection_crossing_path => collection_path(view: "table"),
        new_collection_crossing_path(page: 2) => collection_path(view: "table"))
    end

    it "empties number entry, Currency and the import, and lands every other address on the collection", :aggregate_failures do
      expect_landings(
        collection_number_entry_path(set: "abc", type: "mtg") => collection_number_entry_path,
        edit_currency_path => edit_currency_path,
        collection_import_preview_path => new_collection_import_preview_path,
        household_path => collection_path,
        "https://evil.example/locations" => collection_path,
        "//evil.example/decks" => collection_path,
        "" => collection_path
      )
    end

    it "lands a bulk page on the table of the selection it then drops", :aggregate_failures do
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      BulkSelection.for(Session.find_by!(user: member), member.account).restart!(query: "Goblin", sort: CollectionTable::Sort.parse(nil, nil), all: true)

      switch("shared", from: new_collection_condition_change_path)

      expect(landed).to eq(collection_path(q: "Goblin", view: "table"))
      expect(BulkSelection.count).to eq(0)
    end

    it "lands on the collection with no address, or one that isn't text", :aggregate_failures do
      [ {}, { return_to: [ decks_path ] }, { return_to: { "a" => "b" } } ].each do |params|
        post working_collection_path, params: { kind: "shared", **params }
        expect(landed).to eq(collection_path), "#{params.inspect} landed on #{landed}"
      end
    end

    it "drops the session's bulk selection both ways", :aggregate_failures do
      [ [ "shared", member.account ], [ "personal", shared ] ].each do |kind, leaving|
        BulkSelection.for(Session.find_by!(user: member), leaving)
        switch(kind)
        expect(BulkSelection.count).to eq(0)
      end
    end

    it "ignores account_id, household_id and user_id (AC-4.3)", :aggregate_failures do
      stranger = create(:user)

      post working_collection_path, params: { kind: "shared", account_id: stranger.account_id, user_id: stranger.id, household_id: stranger.membership.household_id }
      follow_redirect!

      expect(bar.at_css(".c-scope__note").text).to start_with(member.membership.household.name)
    end
  end

  it "changes nothing for a kind that is none", :aggregate_failures do
    sign_in_as(member)
    use_household_collection(member)
    selection = BulkSelection.for(Session.find_by!(user: member), shared)

    [ "both", "", nil, [ "personal" ] ].each do |kind|
      switch(kind, from: decks_path)

      expect(landed).to eq(decks_path), "kind #{kind.inspect} landed on #{landed}"
      expect(chosen?(member)).to be(true), "kind #{kind.inspect} left the household collection"
    end
    expect(BulkSelection.exists?(selection.id)).to be(true)
  end

  it "sends a signed-out request to sign in" do
    member
    switch("shared")

    expect(response).to redirect_to(new_session_path)
  end

  # Forgery protection is off in tests; this turns it on to show the bar's own token is one the app takes.
  it "is covered by forgery protection, with the bar's own token", :aggregate_failures do
    sign_in_as(member)
    protecting = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    get collection_path
    token = bar.at_css("input[name=authenticity_token]")["value"]
    switch("shared")
    expect(response).to have_http_status(:unprocessable_content)
    expect(chosen?(member)).to be(false)

    post working_collection_path, params: { kind: "shared", return_to: collection_path, authenticity_token: token }
    expect(response).to have_http_status(:see_other)
    expect(chosen?(member)).to be(true)
  ensure
    ActionController::Base.allow_forgery_protection = protecting
  end

  it "names the page a refused write redrew by the address it was drawn at", :aggregate_failures do
    create(:lot, account: member.account, entry: printing("Own Goblin"))
    sign_in_as(member)

    post collection_condition_change_path, params: { condition: "lp", **drawn_for_own },
      headers: { "HTTP_REFERER" => "http://www.example.com#{collection_path(view: "table", bulk: 1)}" }

    expect(response).to have_http_status(:unprocessable_content)
    expect(bar.at_css("input[name=return_to]")["value"]).to eq(collection_path(view: "table", bulk: 1))
  end

  describe "when households don't show (AC-2.4)" do
    def pages_of(user)
      lot = create(:lot, account: user.account, location: create(:location, account: user.account))
      deck = create(:deck, account: user.account)
      [ collection_path, collection_path(view: "table", bulk: 1), catalog_entry_path(lot.entry), catalog_entries_path, decks_path,
        deck_path(deck), locations_path, wishes_path, more_path, scanner_path, collection_number_entry_path, edit_currency_path,
        new_collection_import_preview_path, household_path ]
    end

    def expect_nothing_of_it(user)
      pages_of(user).each do |path|
        get path

        expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
        expect(html.css(".c-scope")).to be_empty, "#{path} has a switch"
        expect(response.body).not_to include("Working in:", "Household collection", "Collection: ")
        expect(title).not_to include("· Household ·")
        expect(html.at_css(".c-scan__dest-text")&.text).to be_in([ nil, "No location" ])
      end

      switch("shared")

      expect(response).to have_http_status(:see_other)
      expect(chosen?(user)).to be(false)
    end

    it "shows nothing of it to a person alone, and a hand-made switch changes nothing", :aggregate_failures do
      user = sign_in_as(create(:user))

      expect_nothing_of_it(user)
    end

    it "shows nothing to a household whose second member never joined", :aggregate_failures do
      user = create(:user)
      invitation_code_for(user)
      sign_in_as(user)

      expect_nothing_of_it(user)
    end

    it "shows nothing to a household of one whose household collection is empty", :aggregate_failures do
      owner
      member.destroy!
      sign_in_as(owner)

      expect_nothing_of_it(owner)
    end
  end

  describe "orientation without the bar (AC-2.7)" do
    let(:entry) { printing("House Dragon") }

    before do
      create(:lot, account: shared, entry:)
      sign_in_as(member)
    end

    def destination = html.at_css(".c-scan__dest-text").text

    def collection_line = html.at_css("#scanner_destination_sheet #scanner_picker form > p.c-scanner__hint")&.text

    it "puts Household in the titles and starts the scanner's value with it", :aggregate_failures do
      use_household_collection(member)

      { catalog_entry_path(entry) => "House Dragon", decks_path => "Decks", more_path => "More", scanner_path => "Scan a card" }.each do |path, page|
        get path
        expect(title).to eq("#{page} · Household · Wyrm's Hoard")
      end
      expect(destination).to eq("Household · No location")
      expect(collection_line).to eq("Collection: Household collection")
    end

    it "keeps the titles in one's own collection, and names it on the scanner", :aggregate_failures do
      get decks_path
      expect(title).to eq("Decks · Wyrm's Hoard")

      get scanner_path
      expect(title).to eq("Scan a card · Wyrm's Hoard")
      expect(destination).to eq("My collection · No location")
      expect(collection_line).to eq("Collection: My collection")
    end

    it "keeps the collection in the value an answer redraws" do
      use_household_collection(member)

      patch scanner_sitting_path, params: { sitting: { condition: "lightly_played" }, **drawn_for_household }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(html.at_css("turbo-stream[target=scanner_sitting_bar] .c-scan__dest-text").text).to eq("Household · No location · LP")
    end

    it "keeps the collection page's own title, on a refused redraw too", :aggregate_failures do
      use_household_collection(member)

      patch collection_selection_path, params: { go: "set_condition", **drawn_for_household }

      expect(response).to have_http_status(:unprocessable_content)
      expect([ heading, title ]).to eq([ "Household collection", "Household collection · Wyrm's Hoard" ])
    end

    it "escapes a name in a title once", :aggregate_failures do
      use_household_collection(member)
      deck = create(:deck, account: shared, name: "Cats & <Dogs>")

      get deck_path(deck)

      expect(title).to eq("Cats & <Dogs> · Household · Wyrm's Hoard")
    end
  end

  it "keeps the titles of admin, household and licence pages, which have the menu's line (AC-2.8)", :aggregate_failures do
    owner.update!(admin: true)
    member
    sign_in_as(owner)
    use_household_collection(owner)

    { admin_users_path => "Users", household_path => owner.membership.household.name, licences_path => "licences" }.each do |path, words|
      get path

      expect(html.css(".c-scope")).to be_empty, "#{path} has a switch"
      expect(working_line).to eq("Working in: Household collection"), "#{path} has no line"
      expect(title).to include(words).and end_with(" · Wyrm's Hoard")
      expect(title).not_to include("· Household ·")
    end
  end

  it "keeps the switch for a household of one whose household collection holds something (AC-9.4)", :aggregate_failures do
    create(:lot, account: shared, entry: printing("House Card"))
    ada = owner
    ada.update!(admin: true)
    sign_in_as(ada)

    delete admin_user_path(member)
    expect(User.where(id: member.id)).to be_empty

    get collection_path
    expect(pressed).to eq("personal" => "true", "shared" => "false")
    expect(working_line).to eq("Working in: My collection")

    get household_path
    expect(heading).to eq(ada.membership.household.name)
    expect(html.at_css(".c-pagehead__stats").text).to eq("1 member · 1 copy in the household collection")
  end

  # NFR Performance: one query for whether households show, one to find the household collection.
  it "costs at most two queries more on a collection page in the household collection than for a user alone", :aggregate_failures do
    alone = create(:user)
    card = printing("Counted Card")
    [ alone.account, shared ].each { create(:lot, account: it, entry: card, location: create(:location, account: it)) }

    counts = [ collection_path, collection_path(view: "table"), decks_path, more_path ].map do |path|
      delete session_path
      sign_in_as(alone)
      before = count_queries { get path }
      delete session_path
      sign_in_as(member)
      use_household_collection(member)
      [ path, before, count_queries { get path } ]
    end

    counts.each { |path, before, after| expect(after).to be <= before + 2, "#{path}: #{before} queries alone, #{after} in the household collection" }
  end
end
