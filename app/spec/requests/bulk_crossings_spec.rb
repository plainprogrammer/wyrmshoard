require "rails_helper"

# Spec 140 Stories 2 to 5: the page and the send that move the selected lots between a member's own collection and the
# household's. What arrives, lot for lot, and what the move refuses are spec/models/lot/bulk_crossing_spec.rb's.
RSpec.describe "Moving the selected lots to the other collection", type: :request do
  let(:household) { household_of_two }
  let(:owner) { household.first }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }

  def account = member.account

  # The collection the member's session works in.
  def working = Session.where(user: member).pluck(:shared_collection).any? ? shared : account

  def drawn = { kind: working.kind }

  def owned(name = "Lightning Bolt", holder: account, **lot) = owned_printing(name, account: holder, **lot)

  def shown(lot) = "#{lot.entry.name} (#{lot.entry.set.code.upcase} · #{lot.entry.number})"

  def stamp = Household::Crossing.stamp(shared)

  def state = [ Lot, Location, Loan, Deck::Proxy, BulkSelection, BulkSelection::Mark ].map { |model| model.order(:id).map(&:attributes) }

  def page_html = Nokogiri::HTML5(response.body)

  def texts(selector) = page_html.css(selector).map { it.text.squish }

  def alerts = texts("#status .c-status__message--alert")

  def heading = texts("main h1").sole

  def options = texts('select[name="move[location_id]"] option')

  def field(name) = page_html.at_css(%(form.c-form input[name="#{name}"]))&.[]("value")

  def submit_value = page_html.at_css("main input[type=submit]")&.[]("value")

  def cancel_and_back = [ page_html.css("main .c-form__actions a").map { it["href"] }, page_html.at_css('header a[aria-label="Back"]')&.[]("href") ]

  def bar_count = page_html.at_css(".c-bulkbar__count").text.squish

  # Edit many, then a page's ticks as the bulk table sends them.
  def tick(*lots, query: "", location: "", sort: {})
    post collection_selection_path, params: { q: query, location:, **sort, **drawn }
    patch collection_selection_path, params: { go: "", q: query, rendered_q: query, rendered_location: location, all_rendered: "0",
      shown_ids: lots.map(&:id), ticked_ids: lots.map(&:id), **sort, **drawn }
  end

  # "Select all" over the working collection.
  def select_everything(query: "", location: "")
    BulkSelection.for(Session.find_by!(user: member), working).restart!(query:, sort: CollectionTable::Sort.parse(nil, nil), location:, all: true)
  end

  # What the move page's form would send, read from the page.
  def draw(**address)
    get new_collection_crossing_path(**address)
    expect(response).to have_http_status(:ok)
    %w[kind direction household_stamp counted].index_with { field(it) }.symbolize_keys
  end

  def move(fields = draw, location_id: "", page: nil, headers: {}, **extra)
    post collection_crossing_path(page:), headers:, params: { **fields, move: { location_id: }, **extra }.compact
  end

  # The fields of a form made by hand, for requests no page offers.
  def made(to: "shared", kind: (to == "shared" ? "personal" : "shared"), **fields)
    { kind:, direction: to, household_stamp: stamp, counted: "0" * 64, **fields }.compact
  end

  def expect_refused(sentence, copies:)
    expect(response).to have_http_status(:unprocessable_content)
    expect(alerts).to eq([ sentence ])
    expect(heading).to eq("Move #{copies} to the household collection")
    expect(submit_value).to eq("Move to household")
  end

  describe "the page" do
    before { sign_in_as(member) }

    def expect_the_page(heading:, label:, places:, hint:, button:, kind:, direction:, held:)
      expect(response).to have_http_status(:ok)
      expect(texts("main.c-main.c-page.c-household h1.c-pagehead__title")).to eq([ heading ])
      expect(texts('label[for="move_location_id"]')).to eq([ label ])
      expect(options).to eq(places)
      expect(page_html.at_css('select[name="move[location_id]"] option[selected]')&.[]("value").to_s).to eq("")
      expect(texts("main p.c-field__hint")).to eq([ hint ])
      expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ kind, direction, stamp ])
      expect(field("counted")).to eq(Lot::BulkCrossing.count(held).digest)
      expect(submit_value).to eq(button)
      expect(texts("main .c-form__actions a")).to eq([ "Cancel" ])
      expect(page_html.at_css('input[name="move[copies]"]')).to be_nil
      expect(page_html.at_css("form.c-form")["action"]).to eq(collection_crossing_path)
      expect(page_html.at_css("form.c-scope__form")).to be_present
      expect(page_html.at_css('.c-tabbar a[aria-current="page"]').text).to include("Collection")
    end

    def fill_both_with_places
      create(:location, account:, name: "Blue binder")
      create(:deck, account:, name: "Mine")
      create(:location, account: shared, name: "Shelf box")
      create(:deck, account: shared, name: "Atraxa", format: "commander")
    end

    it "shows the page for the household collection (AC-2.1)", :aggregate_failures do
      fill_both_with_places
      tick(*[ 2, 5, 1, 4 ].map.with_index { |quantity, i| owned("Card #{i}", quantity:) })

      get new_collection_crossing_path

      expect_the_page(heading: "Move 12 items to the household collection", label: "Place in the household collection",
        places: [ "No location", "Shelf box", "Atraxa › Commander", "Atraxa › Main", "Atraxa › Considering" ],
        hint: "Everyone in the household can see, change and remove them there.", button: "Move to household",
        kind: "personal", direction: "shared", held: account.lots)
      expect(texts("title")).to eq([ "Move items · Wyrm's Hoard" ])
    end

    it "shows the page for the member's own (AC-2.2)", :aggregate_failures do
      fill_both_with_places
      create(:location, account: owner.account, name: "Owner's shoebox")
      use_household_collection(member)
      tick(*[ 2, 5, 1, 4 ].map.with_index { |quantity, i| owned("Card #{i}", holder: shared, quantity:) })

      get new_collection_crossing_path

      expect_the_page(heading: "Move 12 items to your collection", label: "Place in your collection",
        places: [ "No location", "Blue binder", "Mine › Main", "Mine › Sideboard", "Mine › Considering" ],
        hint: "Only you can see them there.", button: "Move to my collection", kind: "shared", direction: "personal", held: shared.lots)
      expect(texts("title")).to eq([ "Move items · Household · Wyrm's Hoard" ])
    end

    it "says 'Move 1 item' for one copy" do
      tick(owned)

      get new_collection_crossing_path

      expect(heading).to eq("Move 1 item to the household collection")
    end

    it "leads Back and Cancel to the bulk table it came from (AC-2.6)", :aggregate_failures do
      binder = create(:location, account:, name: "Blue binder")
      lot = owned("Card A", location: binder)
      tick(lot, query: "Card", location: binder.id.to_s, sort: { sort: "name", dir: "desc" })
      back = collection_path(bulk: 1, q: "Card", location: binder.id, sort: "name", dir: "desc", page: 2)

      fields = draw(page: 2)
      expect(cancel_and_back).to eq([ [ back ], back ])
      expect(page_html.at_css("form.c-form")["action"]).to eq(collection_crossing_path(page: 2))

      lot.update!(quantity: 2)
      move(fields, page: 2)
      expect(response).to have_http_status(:unprocessable_content)
      expect(cancel_and_back).to eq([ [ back ], back ])
      expect(page_html.at_css("form.c-scope__form")).to be_present
    end

    it "asks the same number of queries whatever the selection holds (NFR)" do
      create(:location, account: shared)
      first = owned("Card 0")
      tick(first)
      get new_collection_crossing_path # warm
      few = count_queries { get new_collection_crossing_path }
      more = Array.new(19) { owned("Card #{it + 1}") }
      19.times { create(:location, account: shared) }
      tick(first, *more)

      expect(count_queries { get new_collection_crossing_path }).to eq(few)
    end

    it "offers No location alone for a destination with no place, and the move works (AC-2.3)", :aggregate_failures do
      create(:location, account:)
      tick(owned(quantity: 2))

      fields = draw
      expect(options).to eq([ "No location" ])
      move(fields)

      expect(response).to have_http_status(:see_other)
      expect(shared.lots.pluck(:location_id, :quantity)).to eq([ [ nil, 2 ] ])
    end

    it "says what becomes of prices paid only when currencies differ and a price is paid (AC-2.4)", :aggregate_failures do
      free, paid = owned("Card A"), owned("Card B", price_paid_cents: 400)
      says = -> { texts("main p.c-field__hint").grep(/Price/) }

      tick(paid)
      get new_collection_crossing_path
      expect(says.call).to eq([])

      shared.update!(currency: "GBP")
      get new_collection_crossing_path
      expect(says.call).to eq([ "Prices paid stay as written and are read in GBP there." ])

      tick(free)
      get new_collection_crossing_path
      expect(says.call).to eq([])
    end

    it "says places and decks are left only when a selected lot has one (AC-2.5)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one page read as the selection grows
      loose = owned("Card A")
      zoned = owned("Card B", location: create(:deck, account:).zone("main"))
      placed = owned("Card C", location: create(:location, account:))
      shared.update!(currency: "GBP")
      hint = "Everyone in the household can see, change and remove them there."
      left = "They leave their places and decks here."

      tick(loose)
      get new_collection_crossing_path
      expect(texts("main p.c-field__hint")).to eq([ hint ])

      [ zoned, placed ].each do |lot|
        tick(loose, lot)
        get new_collection_crossing_path
        expect(texts("main p.c-field__hint")).to eq([ hint, left ])
      end

      placed.update!(price_paid_cents: 100)
      get new_collection_crossing_path
      expect(texts("main p.c-field__hint")).to eq([ hint, left, "Prices paid stay as written and are read in GBP there." ])
    end

    it "sends a GET with nothing selected to the bulk table (AC-2.7)", :aggregate_failures do
      lot = owned
      get new_collection_crossing_path
      expect(response).to have_http_status(:see_other).and redirect_to(collection_path(bulk: 1))
      expect(flash[:alert]).to eq("Select at least one item.")

      tick(lot)
      lot.destroy!
      get new_collection_crossing_path
      expect(response).to have_http_status(:see_other).and redirect_to(collection_path(bulk: 1))
      expect(flash[:alert]).to eq("Select at least one item.")
    end

    it "answers a selection over the limit with the sentence and no button (AC-3.9)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- over the limit on the GET and the send, then at it
      stub_const("Lot::BulkCrossing::LIMIT", 2)
      lots = Array.new(3) { owned("Card #{it}") }
      tick(*lots)
      sentence = "This selection has 3 lots. At most 2 can move at once. Filter the collection and move it in parts."

      get new_collection_crossing_path
      expect(response).to have_http_status(:ok)
      expect(alerts).to eq([ sentence ])
      expect(submit_value).to be_nil
      expect(page_html.at_css("form.c-form")).to be_nil
      expect(texts("main .c-form__actions a")).to eq([ "Cancel" ])
      expect(cancel_and_back).to eq([ [ collection_path(bulk: 1) ], collection_path(bulk: 1) ])

      before = state
      move(made)
      expect(response).to have_http_status(:unprocessable_content)
      expect(alerts).to eq([ sentence ])
      expect(submit_value).to be_nil
      expect(state).to eq(before)

      tick(*lots.first(2))
      lots.last.destroy!
      move
      expect(response).to have_http_status(:see_other)
      expect(shared.lots.count).to eq(2)
    end

    it "changes nothing on a prefetch (AC-5.8)", :aggregate_failures do
      tick(owned)
      before = state

      get new_collection_crossing_path, headers: { "X-Sec-Purpose" => "prefetch" }

      expect(state).to eq(before)
    end
  end

  describe "a move" do
    before { sign_in_as(member) }

    def expect_said(line, to: collection_path(bulk: 1), of:)
      expect(response).to have_http_status(:see_other).and redirect_to(to)
      expect(flash[:notice]).to eq(line)
      follow_redirect!
      expect(texts("#status .c-status__message")).to eq([ line ])
      expect(bar_count).to eq("0 of #{of} selected")
      expect(page_html.css("input[name='ticked_ids[]'][checked], input[name=all][checked]")).to be_empty
    end

    it "moves and returns to the bulk table with nothing selected and the line (AC-3.11)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk through every line, each way
      shelf = create(:location, account: shared, name: "Shelf box")
      binder = create(:location, account:, name: "Blue binder")
      zone = create(:deck, account: shared, name: "Atraxa").zone("main")
      stays = owned("Card Z", quantity: 3)

      tick(owned("Card A", quantity: 2), owned("Card B", quantity: 5))
      move(location_id: shelf.id.to_s)
      expect_said("Moved 7 items to the household collection, Shelf box.", of: 3)
      expect(shared.lots.where(location: shelf).sum(:quantity)).to eq(7)

      tick(owned("Card C"))
      move
      expect_said("Moved 1 item to the household collection.", of: 3)

      tick(owned("Card D", quantity: 1200))
      move(location_id: zone.id.to_s)
      expect_said("Moved 1,200 items to the household collection, Atraxa › Main.", of: 3)
      expect(account.lots).to eq([ stays ])

      use_household_collection(member)
      tick(*shared.lots.where(location: shelf))
      move(location_id: binder.id.to_s)
      expect_said("Moved 7 items to your collection, Blue binder.", of: "1,201")
      expect(account.lots.where(location: binder).sum(:quantity)).to eq(7)

      tick(shared.lots.where(location: zone).sole)
      move
      expect_said("Moved 1,200 items to your collection.", of: 1)
    end

    it "keeps the filters and the sort, and takes a page past the end (AC-3.11)", :aggregate_failures do
      binder = create(:location, account:, name: "Blue binder")
      lot = owned("Card A", location: binder, quantity: 2)
      owned("Card B", location: binder)
      tick(lot, query: "Card", location: binder.id.to_s, sort: { sort: "name", dir: "desc" })

      move(draw(page: 4), page: 4)

      expect(response).to redirect_to(collection_path(bulk: 1, q: "Card", location: binder.id, sort: "name", dir: "desc", page: 4))
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(bar_count).to eq("0 of 1 selected")
      expect(texts("tbody tr").sole).to include("Card B")
      expect(BulkSelection.sole).to have_attributes(query: "Card", location_filter: binder.id.to_s, sort_key: "name-desc", all_matching: false)
      expect(BulkSelection::Mark.count).to eq(0)
    end

    it "moves everything but the borrowed copies (AC-5.10)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the loans before and after one move
      deck = create(:deck, account:, name: "Mine")
      house = create(:mtg_printing, entry: create(:catalog_entry, name: "House Dragon"), finishes: %w[nonfoil foil]).entry
      source = create(:lot, account: shared, entry: house, finish: "nonfoil", quantity: 3)
      Loan::Borrowing.new(household: shared, borrower: member, zone: deck.zone("main"), picks: [ [ source, 1 ] ]).call!
      owned("Card A", holder: shared, quantity: 4)
      loans = -> { [ Loan.order(:id).map(&:attributes), shared.lots.where(location_id: Loan.select(:location_id)).map(&:attributes) ] }
      lent = loans.call
      get deck_path(deck)
      borrowers = texts("main")
      expect(borrowers.sole).to include("House Dragon")

      use_household_collection(member)
      select_everything
      fields = draw
      expect(heading).to eq("Move 6 items to your collection")
      move(fields)

      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Moved 6 items to your collection.")
      expect(shared.lots.not_borrowed).to be_empty
      expect(loans.call).to eq(lent)
      use_own_collection(member)
      get deck_path(deck)
      expect(response).to have_http_status(:ok)
      expect(page_html.at_css("main").text.squish).to include("House Dragon")
    end

    it "refuses copies borrowed after the page opened, then leaves them (AC-5.11)", :aggregate_failures do
      house = owned("House Dragon", holder: shared, quantity: 3)
      use_household_collection(member)
      select_everything
      fields = draw
      Loan::Borrowing.new(household: shared, borrower: owner, zone: create(:deck, account: owner.account).zone("main"),
        picks: [ [ house, 1 ] ]).call!

      move(fields)
      expect(response).to have_http_status(:unprocessable_content)
      expect(alerts).to eq([ "The selection changed since this page opened. Check the count and move again." ])
      expect(heading).to eq("Move 2 items to your collection")
      expect(account.lots).to be_empty

      move(draw)
      expect(account.lots.sum(:quantity)).to eq(2)
      expect(shared.lots.sum(:quantity)).to eq(1)
    end

    it "answers a selection all gone when the page is sent twice (AC-5.2)", :aggregate_failures do
      owned("Card B")
      tick(owned("Card A", quantity: 2))
      fields = draw
      move(fields)
      before = state

      move(fields)

      expect_refused("None of the selected items are in your collection any more.", copies: "0 items")
      expect(state).to eq(before)
      expect(shared.lots.sum(:quantity)).to eq(2)
    end

    it "refuses a changed selection, then moves it (AC-3.7)", :aggregate_failures do
      shelf = create(:location, account: shared, name: "Shelf box")
      owned("Card A")
      select_everything
      fields = draw
      owned("Card B", quantity: 2)
      before = state

      move(fields, location_id: shelf.id.to_s)

      expect_refused("The selection changed since this page opened. Check the count and move again.", copies: "3 items")
      expect(field("counted")).not_to eq(fields[:counted])
      expect(page_html.at_css('select[name="move[location_id]"] option[selected]')["value"]).to eq(shelf.id.to_s)
      expect(state).to eq(before)

      move(fields.merge(counted: field("counted")), location_id: shelf.id.to_s)
      expect(response).to have_http_status(:see_other)
      expect(shared.lots.where(location: shelf).sum(:quantity)).to eq(3)
      expect(account.lots).to be_empty
    end

    it "refuses a lot over the cap (AC-3.8)", :aggregate_failures do
      mine = owned("Card A", finish: "nonfoil", quantity: 2)
      create(:lot, account: shared, entry: mine.entry, finish: "nonfoil", quantity: 9_998)
      tick(mine)
      before = state

      move

      expect_refused("Nothing moved. #{shown(mine)} would have more than 9,999 copies in one lot.", copies: "2 items")
      expect(state).to eq(before)
    end

    it "refuses a lot that can't be saved (AC-3.8)", :aggregate_failures do
      foil = owned("Card A", finish: "foil")
      MTG::Printing.find_by!(entry: foil.entry).update!(finishes: %w[nonfoil])
      tick(foil, owned("Card B"))
      before = state

      move

      expect_refused("Nothing moved. #{shown(foil)} has a finish or condition that isn't offered any more. Edit that copy first.",
        copies: "2 items")
      expect(state).to eq(before)
    end

    it "answers 404 for a wrong or missing direction (AC-5.4)", :aggregate_failures do
      tick(owned)
      fields = draw
      before = state

      [ nil, "personal", "sideways" ].each do |direction|
        move(fields.merge(direction:))
        expect(response).to have_http_status(:not_found), "direction #{direction.inspect} answered #{response.status}"
      end
      expect(state).to eq(before)
    end

    it "answers 404 for a place that is not of the destination (AC-5.3)", :aggregate_failures do
      mine = create(:location, account:)
      tick(owned(location: mine))
      fields = draw
      lend_to_zone(member, create(:deck, account:), "main") # a loan location is no place of the household's to move into
      places = [ mine.id, create(:location).id, create(:deck, account: shared).location.id, shared.lots.borrowed.sole.location_id,
        create(:location, account: shared).tap(&:destroy!).id, "abc", "none", "#{create(:location, account: shared).id}abc" ]
      before = state

      places.each do |id|
        move(fields, location_id: id.to_s)
        expect(response).to have_http_status(:not_found), "place #{id.inspect} answered #{response.status}"
      end
      expect(state).to eq(before)
    end

    it "ignores account, household and user params (AC-5.6)", :aggregate_failures do
      stranger = create(:user)
      theirs = owned("Their card", holder: stranger.account)
      tick(owned(quantity: 2))

      move(draw, account_id: stranger.account.id, household_id: stranger.membership.household_id, user_id: stranger.id)

      expect(response).to have_http_status(:see_other)
      expect(shared.lots.sum(:quantity)).to eq(2)
      expect(stranger.account.lots.reload).to eq([ theirs ])
    end

    it "keeps a household of one in the household collection (AC-3.12)", :aggregate_failures do
      owner
      member.destroy!
      collection = household_collection_of(owner)
      create(:lot, account: collection, quantity: 1)
      reset!
      sign_in_as(owner)
      use_household_collection(owner)
      BulkSelection.for(Session.find_by!(user: owner), collection).restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil), all: true)
      get new_collection_crossing_path

      move({ kind: "shared", direction: "personal", household_stamp: Household::Crossing.stamp(collection), counted: field("counted") })
      follow_redirect!

      expect(texts("#status .c-status__message")).to eq([ "Moved 1 item to your collection." ])
      expect(Session.where(user: owner).pluck(:shared_collection)).to eq([ true ])
      expect(page_html.at_css(".c-scope")).to be_present
      expect(texts("title").sole).to include("Household")
    end
  end

  describe "a refusal of the crossing" do
    before { sign_in_as(member) }

    def reload_the_page = "Nothing was changed. Reload the page and try again."

    it "is refused when the session switched (AC-5.1)", :aggregate_failures do
      tick(owned)
      fields = draw
      use_household_collection(member)
      before = state

      move(fields, headers: { "HTTP_REFERER" => new_collection_crossing_url })

      expect(response).to have_http_status(:see_other).and redirect_to(collection_path(view: "table"))
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(state).to eq(before)
    end

    it "is refused from a bulk bar drawn before the switch (AC-5.1)", :aggregate_failures do
      lot = owned
      tick(lot)
      drawn_before = drawn
      use_household_collection(member)
      before = state

      patch collection_selection_path, headers: { "HTTP_REFERER" => collection_url(view: "table", bulk: 1) },
        params: { go: "move_collection", q: "", rendered_q: "", rendered_location: "", all_rendered: "0", shown_ids: [ lot.id ],
          ticked_ids: [ lot.id ], **drawn_before }

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(state).to eq(before)
    end

    # The member leaves the household a page of theirs was drawn in, and joins another.
    def change_household
      newcomers_host = create(:user)
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      join_household(member, of: newcomers_host)
    end

    it "is refused with a stale, missing or altered stamp and after joining another household (AC-5.7)", :aggregate_failures do
      lot = owned
      tick(lot)
      fields = draw
      change_household
      altered = fields[:household_stamp].tr("0-9a-f", "1-9a-f0")

      [ true, false ].each do |selected|
        BulkSelection.destroy_all unless selected
        before = state
        [ fields[:household_stamp], nil, altered, [ "x" ] ].each do |sent|
          move(fields.merge(household_stamp: sent))

          expect(response).to have_http_status(:see_other).and redirect_to(collection_path(view: "table"))
          expect(flash[:alert]).to eq(reload_the_page), "for #{sent.inspect}"
        end
        expect(state).to eq(before)
      end
    end

    it "answers a member who left by the household collection their page was drawn in", :aggregate_failures do
      owned("House Dragon", holder: shared)
      use_household_collection(member)
      select_everything
      fields = draw
      Household::Leaving.new(user: member).leave!
      before = state

      move(fields)

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for the household collection, and you're now in your collection.")
      expect(state).to eq(before)
    end

    it "answers 404 to a member who left after their own page opened", :aggregate_failures do
      tick(owned)
      fields = draw
      Household::Leaving.new(user: member).leave!
      before = state

      move(fields)

      expect(response).to have_http_status(:not_found)
      expect(state).to eq(before)
    end

    # Households showed when the request asked; the membership is gone by the write.
    it "asks a member removed during the request to reload", :aggregate_failures do
      tick(owned)
      fields = draw
      Household::Leaving.new(user: owner).remove!(member.id)
      allow(Current).to receive(:households_show?).and_return(true)
      before = state

      move(fields)

      expect(response).to have_http_status(:see_other).and redirect_to(collection_path(view: "table"))
      expect(flash[:alert]).to eq(reload_the_page)
      expect(state).to eq(before)
    end
  end

  describe "when households do not show" do
    let(:loner) { create(:user) }

    before { sign_in_as(loner) }

    it "is 404, the page and the send (AC-1.4)", :aggregate_failures do
      lot = create(:lot, account: loner.account)
      BulkSelection.for(Session.find_by!(user: loner), loner.account)
        .restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil), all: true)
      before = state

      get new_collection_crossing_path
      expect(response).to have_http_status(:not_found)
      [ {}, { kind: "personal" } ].each do |fields|
        post collection_crossing_path,
          params: { direction: "shared", household_stamp: "0" * 64, counted: "0" * 64, move: { location_id: "" }, **fields }
        expect(response).to have_http_status(:not_found), "#{fields} answered #{response.status}"
      end
      expect(state).to eq(before)
      expect(lot.reload.account).to eq(loner.account)
    end
  end

  describe "what points at a moved lot" do
    before { sign_in_as(member) }

    def set = @set ||= create(:catalog_set)
    def card = @card ||= import_printing(name: "Tracked Card", set:, number: "1", language: "en")

    # A number-entry line and a scanner entry of +user+ in +collection+, each pointing at the lot of the card there.
    def point_at(collection, user)
      NumberEntry.add!(account: collection, user:, entry: card, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
      Scanner::Sitting.add!(account: collection, user:, printing: card, finish: "nonfoil", reading_key: SecureRandom.hex(16))
    end

    def tags(path, selector)
      get path
      page_html.css(selector).map { it.text.squish }
    end

    def number_entry_tags = tags(collection_number_entry_path(type: "mtg", set: set.code, language: "en"), "main li .c-tag")

    def scanner_tags = tags(scanner_path, "#scanner_sitting .c-tag")

    def rows_of(collection)
      [ NumberEntry::Line.where(account: collection).pluck(:lot_id), Scanner::SittingEntry.where(account: collection).pluck(:lot_id) ]
    end

    it "leaves the member's own lines and sitting entries as changed (AC-4.1)", :aggregate_failures do
      point_at(account, member)
      select_everything

      move

      expect(rows_of(account)).to eq([ [ nil ], [ nil ] ])
      expect(number_entry_tags).to include("Changed in your collection")
      expect(scanner_tags).to include("Changed in your collection")
    end

    it "leaves another member's lines and sitting entries as changed (AC-4.1)", :aggregate_failures do
      point_at(shared, owner)
      use_household_collection(member)
      select_everything

      move

      expect(rows_of(shared)).to eq([ [ nil ], [ nil ] ])
      reset!
      sign_in_as(owner)
      use_household_collection(owner)
      expect(number_entry_tags).to include("Changed in the household collection")
      expect(scanner_tags).to include("Changed in the household collection")
    end

    it "leaves a Got it's Undo saying the copies changed (AC-4.2)", :aggregate_failures do
      wish = create(:wish, account:, entry: card, finish: "foil", quantity: 2)
      post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "foil" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_own }
      record = account.wish_acquisitions.sole
      select_everything
      move
      before = [ state, Wish.order(:id).map(&:attributes) ]

      post wish_acquisition_undo_path(record), params: { return_to: wishes_path, **drawn_for_own }

      expect(flash[:alert]).to eq("Those copies have changed in your collection, so this can't be undone.")
      expect([ state, Wish.order(:id).map(&:attributes) ]).to eq(before)
      expect(record.reload.lot_id).to be_nil
    end

    # Another session's selection in the member's own collection: ticked one by one, or every matching lot but +except+.
    def another_selection(ticked: nil, except: [])
      BulkSelection.for(member.sessions.create!, account).tap do |selection|
        next selection.include!(ticked.map(&:id)) if ticked

        selection.restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil), all: true)
        selection.record!(shown_ids: except.map(&:id), ticked_ids: [], baseline_ids: except.map(&:id), header_rendered: true, header_ticked: true)
      end
    end

    it "takes moved lots out of another session's selection, marks included (AC-4.3)", :aggregate_failures do
      moved, kept, other = owned("Card A", quantity: 2), owned("Card B", quantity: 3), owned("Card C", quantity: 4)
      selections = [ another_selection(ticked: [ moved, kept ]), another_selection(except: [ other ]), another_selection(except: [ moved ]) ]
      marks_of_moved = -> { BulkSelection::Mark.where(lot_id: moved.id).count }
      expect([ selections.map(&:copies), marks_of_moved.call ]).to eq([ [ 5, 5, 7 ], 2 ])
      tick(moved)

      move

      expect([ selections.map(&:copies), marks_of_moved.call ]).to eq([ [ 3, 3, 7 ], 0 ])
    end

    it "keeps a pending bulk removal's Undo, into the source (AC-4.4)", :aggregate_failures do
      gone = owned("Card A", quantity: 2)
      tick(gone)
      post collection_bulk_removals_path, params: drawn_for_own
      removal = account.bulk_removals.sole
      tick(owned("Card B"))
      move

      post collection_bulk_removal_undo_path(removal), params: { return_to: collection_path, **drawn_for_own }

      expect(response).to have_http_status(:see_other)
      expect(account.lots.pluck(:catalog_entry_id, :quantity)).to eq([ [ gone.entry.id, 2 ] ])
    end

    it "refuses an import preview drawn before the move (AC-4.5)", :aggregate_failures do
      tick(owned("Card A", quantity: 2))
      from_file = [ import_row(card) ]
      mine = store_import!(account:, user: member, data: import_file(member, from_file))
      theirs = store_import!(account: shared, user: member, data: import_file(member, from_file))
      move
      after = state

      post collection_import_path, params: { fingerprint: mine.fingerprint, confirm_removal: "1", **drawn_for_own }
      expect(response).to have_http_status(:conflict)
      use_household_collection(member)
      post collection_import_path, params: { fingerprint: theirs.fingerprint, confirm_removal: "1", **drawn_for_household }
      expect(response).to have_http_status(:conflict)
      expect(state).to eq(after)
    end
  end

  describe "the action in bulk mode (Story 1)" do
    before { sign_in_as(member) }

    def bulk_buttons = page_html.css(".c-bulkbar button").map(&:text)

    def bar_of(*actions) = [ *actions, *actions, "Done" ]

    # A page's ticks, then the pressed control, sent as the bulk table sends them.
    def press(*lots, go: "move_collection", page: nil, **extra)
      post collection_selection_path, params: drawn
      patch collection_selection_path, params: { go:, q: "", rendered_q: "", rendered_location: "", all_rendered: "0", page:,
        shown_ids: lots.map(&:id), ticked_ids: lots.map(&:id), **extra, **drawn }.compact
    end

    def expect_the_bulk_table_to_say(sentence)
      expect(response).to have_http_status(:unprocessable_content)
      expect(alerts).to eq([ sentence ])
      expect(page_html.at_css(".c-bulkbar")).to be_present
    end

    it "offers the action after Move to…, before Remove, in the bar and the menu (AC-1.1, AC-1.2)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the bar read in both collections
      create(:location, account:)
      create(:location, account: shared)
      owned("Card A")
      owned("House Card", holder: shared)

      post collection_selection_path, params: drawn
      get collection_path(bulk: 1)
      expect(bulk_buttons).to eq(bar_of("Set condition…", "Move to…", "Move to household…", "Remove"))
      expect(field_of_bulk_form("kind")).to eq("personal")

      use_household_collection(member)
      post collection_selection_path, params: drawn
      get collection_path(bulk: 1)
      expect(bulk_buttons).to eq(bar_of("Set condition…", "Move to…", "Move to my collection…", "Remove"))
      expect(field_of_bulk_form("kind")).to eq("shared")

      added = page_html.css(".c-bulkbar button[value=move_collection]")
      expect(added.map { [ it["type"], it["name"], it["form"] ] }).to eq([ %w[submit go bulk] ] * 2)
      expect(added.map { it["class"] }).to eq([ "c-btn c-btn--secondary c-btn--sm", "c-menu__item" ])
    end

    def field_of_bulk_form(name) = page_html.at_css(%(form#bulk input[name="#{name}"]))&.[]("value")

    it "offers it after Set condition… when the collection has no place (AC-1.3)" do
      owned
      post collection_selection_path, params: drawn

      get collection_path(bulk: 1)

      expect(bulk_buttons).to eq(bar_of("Set condition…", "Move to household…", "Remove"))
    end

    it "records the ticks and opens the move page (AC-1.5)", :aggregate_failures do
      lot = owned(quantity: 2)

      press(lot, page: 3)

      expect(response).to have_http_status(:see_other).and redirect_to(new_collection_crossing_path(page: 3))
      follow_redirect!
      expect(heading).to eq("Move 2 items to the household collection")
    end

    it "answers nothing selected, and a selection all gone, with 422 on the bulk table (AC-1.6)", :aggregate_failures do
      mine, theirs = owned("Card A"), owned("House Card", holder: shared)
      owned("Card B") # something stays, so that each bulk table is drawn with its bar
      owned("House Keeper", holder: shared)

      { mine => "None of the selected items are in your collection any more.",
        theirs => "None of the selected items are in the household collection any more." }.each do |lot, gone|
        lot.account.shared? ? use_household_collection(member) : use_own_collection(member)
        press
        expect_the_bulk_table_to_say("Select at least one item.")

        post collection_selection_path, params: drawn
        lot.destroy!
        patch collection_selection_path, params: { go: "move_collection", rendered_q: "", rendered_location: "", all_rendered: "0",
          shown_ids: [ lot.id ], ticked_ids: [ lot.id ], **drawn }
        expect_the_bulk_table_to_say(gone)
      end
    end

    it "answers nothing selected when only borrowed copies match (AC-5.10)", :aggregate_failures do
      lend_to_zone(member, create(:deck, account:), "main")
      use_household_collection(member)
      before = state.first(4)

      press(all: "1", header_toggled: "1")

      expect_the_bulk_table_to_say("Select at least one item.")
      expect(state.first(4)).to eq(before)
    end

    it "asks the same number of queries whatever is selected (NFR)" do
      lots = Array.new(20) { owned("Card #{it}") }
      tick(lots.first)
      get collection_path(bulk: 1) # warm
      few = count_queries { get collection_path(bulk: 1) }
      tick(*lots)

      expect(count_queries { get collection_path(bulk: 1) }).to eq(few)
    end

    it "moves from ticks to line with plain form posts (AC-6.1)", :aggregate_failures do
      shelf = create(:location, account: shared, name: "Shelf box")
      lot = owned(quantity: 2)

      press(lot)
      follow_redirect!
      form = page_html.at_css("main form.c-form")
      hidden = form.css("input[type=hidden]").to_h { [ it["name"], it["value"] ] }
      post form["action"], params: { **hidden, move: { location_id: shelf.id.to_s } }
      follow_redirect!

      expect(texts("#status .c-status__message")).to eq([ "Moved 2 items to the household collection, Shelf box." ])
      expect(shared.lots.where(location: shelf).sum(:quantity)).to eq(2)
    end
  end

  describe "bulk mode where households do not show (AC-1.4)" do
    # What the bulk table offers +user+, and what a submission asking for the move does.
    def expect_no_move(user)
      lot = create(:lot, account: user.account, quantity: 2)
      sign_in_as(user)
      post collection_selection_path

      get collection_path(bulk: 1)
      expect(page_html.css(".c-bulkbar button").map(&:text)).to eq([ "Set condition…", "Remove", "Set condition…", "Remove", "Done" ])

      patch collection_selection_path, params: { go: "move_collection", rendered_q: "", rendered_location: "", all_rendered: "0",
        shown_ids: [ lot.id ], ticked_ids: [ lot.id ] }
      expect(response).to have_http_status(:see_other).and redirect_to(collection_path(bulk: 1))
      expect(BulkSelection.find_by!(account: user.account).copies).to eq(2)
      expect(lot.reload.account).to eq(user.account)
    end

    it "offers nothing to a person alone, and treats the value as navigation", :aggregate_failures do
      expect_no_move(create(:user))
    end

    it "offers nothing to a household of one with an empty household collection", :aggregate_failures do
      owner, leaver = household_of_two
      leaver.destroy!

      expect_no_move(owner)
    end

    # The layout asks whether households show on every page of a collection, once; bulk mode's asking adds nothing.
    it "asks no added query for a person alone (NFR)" do
      user = sign_in_as(create(:user))
      create(:lot, account: user.account)
      post collection_selection_path
      memberships_read = lambda do |path|
        recorder = StatementRecorder.new
        ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { get path }
        recorder.statements.count { it.sql.include?("memberships") }
      end

      expect(memberships_read.call(collection_path(bulk: 1))).to eq(memberships_read.call(collection_path(view: "table")))
    end
  end
end
