require "rails_helper"

# Spec 141 Stories 4 and 5: what each member's working state, and the rest of each collection, read once a deck has moved.
# The foreign keys and lookups do what they do when a row is removed (decision 8); these pin it from the pages.
RSpec.describe "What a deck's move leaves behind", type: :request do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def account = member.account

  def printing = create(:mtg_printing, finishes: %w[nonfoil foil]).entry

  def page_html(session = self) = Nokogiri::HTML5(session.response.body)

  def stream = { "Accept" => "text/vnd.turbo-stream.html" }

  def deck_in(collection, name: "Goblins") = create(:deck, account: collection, name:)

  def stock(deck, copies: 0, proxies: 0, card: entry, **attributes)
    create(:lot, account: deck.account, entry: card, finish: "nonfoil", quantity: copies, location: deck.zone("main"), **attributes) if copies.positive?
    create(:deck_proxy, account: deck.account, zone: deck.zone("main"), entry: card, quantity: proxies) if proxies.positive?
    deck
  end

  def move_params(to:)
    { kind: (to == "shared" ? "personal" : "shared"), direction: to, household_stamp: Household::Crossing.stamp(shared) }
  end

  def move(deck, to: "shared", session: self)
    session.post deck_crossing_path(deck), params: move_params(to:)
    expect(session.response).to have_http_status(:see_other), "the move answered #{session.response.status}"
  end

  # A browser of +user+'s own, signed in and working in the household collection, so that two members keep their sessions
  # side by side.
  def browser_of(user)
    open_session.tap do |browser|
      browser.post session_path, params: { email_address: user.email_address, password: AuthenticationHelpers::PASSWORD }
      use_household_collection(user)
    end
  end

  def set_sitting(browser, **sitting)
    browser.patch scanner_sitting_path, params: { sitting:, **drawn_for_household }, headers: stream
  end

  def scan(browser, card)
    browser.post scanner_sitting_entries_path, headers: stream,
      params: { entry: { printing: card.external_key, finish: "nonfoil", reading_key: SecureRandom.hex(16) }, **drawn_for_household }
  end

  def add_by_number(browser, card, location:, **to)
    browser.post collection_number_entry_lines_path, params: { type: "mtg", set: card.set.code, language: card.language,
      line: { number: card.number, quantity: "1", finish: "nonfoil", location:, line_key: SecureRandom.hex(16) }, **to, **drawn_for_household }
  end

  def select_under(browser, filter, **ticks)
    browser.post collection_selection_path, params: { location: filter, **drawn_for_household }
    browser.patch collection_selection_path, params: { go: "filter", q: "", rendered_q: "", location: filter,
      rendered_location: filter, all_rendered: "0", **ticks, **drawn_for_household }
  end

  # The entry rows of the sitting and the list rows of one card, as the member reads them.
  def scanned_row(browser, card)
    browser.get scanner_path
    page_html(browser).css("#scanner_sitting li").find { it.text.include?(card.name) }
  end

  def listed_rows(browser, card)
    browser.get collection_number_entry_path(type: "mtg", set: card.set.code, language: card.language)
    page_html(browser).css("main li").select { it.text.include?(card.name) }
  end

  def lots_of(collection) = collection.lots.order(:id).map(&:attributes)

  # Every bulk action's page and send, after the move.
  def expect_nothing_to_act_on(browser, place)
    before = [ lots_of(account), lots_of(shared) ]
    [ new_collection_move_path, new_collection_condition_change_path, new_collection_bulk_removal_path ].each do |path|
      browser.get path

      expect(browser.response).to have_http_status(:see_other), path
      expect(browser.flash[:alert]).to eq(BulkSelection::NOTHING_SELECTED), path
    end
    { collection_move_path => { to: place.id }, collection_condition_change_path => { condition: "damaged" },
      collection_bulk_removals_path => {} }.each do |path, fields|
      browser.post path, params: { **fields, **drawn_for_household }

      expect(browser.response).to have_http_status(:unprocessable_content), path
      expect(page_html(browser).css(".c-status__message--alert").map { it.text.squish }.uniq).to eq([ BulkSelection::HOUSEHOLD_NONE_LEFT ]), path
    end
    expect([ lots_of(account), lots_of(shared) ]).to eq(before)
  end

  # The scanner and number entry as +browser+'s member reads them after the move, and where their next card goes.
  def expect_sitting_and_list_let_go(browser, user, card)
    expect(shared.scanner_sitting(user)).to have_attributes(location_id: nil, condition: "near_mint")
    expect(shared.scanner_sitting(user).entries.pluck(:lot_id)).to eq([ nil ])

    row = scanned_row(browser, card)
    expect(row.css(".c-tag").map(&:text)).to eq([ "Changed in the household collection" ])
    expect(row.text).not_to include("Goblins", "NM")
    expect(row.css("button, a")).to be_empty

    wish_row, copy_row = listed_rows(browser, card)
    expect(copy_row.css(".c-tag").map(&:text)).to eq([ "Changed in the household collection" ])
    expect(copy_row.text).not_to include("Goblins")
    expect(copy_row.css("button")).to be_empty
    expect(wish_row.css("button").map(&:text)).to eq([ "Undo" ])

    after = printing
    scan(browser, after)
    expect(shared.lots.find_by!(catalog_entry_id: after.id)).to have_attributes(location_id: nil, condition: "near_mint")
  end

  # A sitting at a zone with a card scanned into it, a line that put a copy there and a wish line.
  def work_in(browser, card, zone)
    set_sitting(browser, condition: "near_mint", location_id: zone.id)
    scan(browser, card)
    add_by_number(browser, card, location: zone.id)
    add_by_number(browser, card, location: zone.id, to: "wishlist")
  end

  it "another member's sitting, list and selection let go", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- three members' state, then the move
    owner = household.first
    third = join_household(create(:user, name: "Lee"), of: owner)
    place = create(:location, account: shared, name: "Binder")
    create(:lot, account: shared, entry: printing, location: place)
    deck = deck_in(shared)
    zone = deck.zone("main")
    cards = { member => printing, owner => printing }
    browsers = [ member, owner, third ].index_with { browser_of(it) }
    cards.each { |user, card| work_in(browsers[user], card, zone) }
    set_sitting(browsers[third], location_id: zone.id)
    select_under(browsers[member], "", shown_ids: [ shared.lots.where(location: zone).first.id ], ticked_ids: [ shared.lots.where(location: zone).first.id ])
    select_under(browsers[owner], "deck:#{deck.location_id}", all: "1", header_toggled: "1")
    select_under(browsers[third], zone.id.to_s, all: "1", header_toggled: "1")
    expect([ member, owner, third ].map { BulkSelection.find_by!(session: Session.find_by!(user: it)).lots.count }).to eq([ 1, 4, 4 ])
    wish_lines = NumberEntry::Line.to_wishlist.order(:id).map(&:attributes)

    move(deck, to: "personal", session: browsers[member])

    expect(shared.scanner_sitting(third)).to have_attributes(location_id: nil, condition: nil)
    browsers[third].get scanner_path
    expect(shared.scanner_sitting(third)).to be_nil
    expect(NumberEntry::Line.to_wishlist.order(:id).map(&:attributes)).to eq(wish_lines)
    cards.each do |user, card|
      expect_nothing_to_act_on(browsers[user], place)
      expect_sitting_and_list_let_go(browsers[user], user, card)
    end
    expect_nothing_to_act_on(browsers[third], place)
  end

  it "Got it's Undo is refused", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- Got it, the move, the Undo
    sign_in_as(member)
    deck = deck_in(account)
    wish = create(:wish, account:, entry:, quantity: 2)
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "nonfoil", location_id: deck.zone("main").id },
      shown: Wish::GotIt.shown_for(wish), **drawn_for_own }
    record = flash[:got_it]
    expect(record).to be_present
    move(deck)
    before = [ wish.reload.attributes, lots_of(account), lots_of(shared) ]

    post wish_acquisition_undo_path(record), params: drawn_for_own

    expect(response).to redirect_to(wishes_path)
    expect(flash[:alert]).to eq(Wishes::Acquisitions::UndosController::CHANGED)
    expect([ wish.reload.attributes, lots_of(account), lots_of(shared) ]).to eq(before)
  end

  it "a bulk removal's Undo brings the copies back in no location", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- remove, move, undo
    sign_in_as(member)
    deck = stock(deck_in(account), copies: 3, proxies: 1)
    lot = account.lots.sole
    post collection_selection_path, params: drawn_for_own
    patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ],
      ticked_ids: [ lot.id ], **drawn_for_own }
    post collection_bulk_removals_path, params: drawn_for_own
    removal = flash[:undo]
    expect(account.lots).to be_empty
    move(deck)

    post collection_bulk_removal_undo_path(removal), params: drawn_for_own

    expect(flash[:notice]).to eq("Restored 3 items to your collection. 1 lot came back without a location.")
    expect(account.lots.pluck(:location_id, :quantity)).to eq([ [ nil, 3 ] ])
    expect(shared.lots).to be_empty
  end

  # The collection's export with one unplaced copy of another card added, so that applying it has something to do.
  def file_of_the_collection(kind, extra)
    get collection_export_path, params: { kind: }
    file = JSON.parse(response.body)
    file["lots"] << import_row(extra, location: nil).as_json
    JSON.generate(file)
  end

  def preview(kind, data)
    post collection_import_preview_path, params: { export_file: import_upload_file(data), kind: }
    expect(response).to have_http_status(:ok)
    page_html.at_css("input[name=fingerprint]")["value"]
  end

  def apply(kind, fingerprint) = post(collection_import_path, params: { fingerprint:, confirm_removal: "1", kind: })

  def everything = [ Location, Deck, Lot, Deck::Proxy, Wish ].map { it.order(:id).map(&:attributes) }

  def of(collection) = everything.map { |rows| rows.select { it["account_id"] == collection.id } }

  it "an import preview made before the move is judged against the collection after it", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a preview in each collection, the move, both applies
    sign_in_as(member)
    deck = stock(deck_in(account), copies: 2, proxies: 1)
    create(:lot, account: shared, entry: printing)
    previews = { "personal" => preview("personal", file_of_the_collection("personal", printing)) }
    use_household_collection(member)
    previews["shared"] = preview("shared", file_of_the_collection("shared", printing))
    use_own_collection(member)
    move(deck)
    before = everything

    apply("personal", previews["personal"])
    expect(response).to have_http_status(:conflict)
    again = page_html.at_css("input[name=fingerprint]")["value"]
    use_household_collection(member)
    apply("shared", previews["shared"])
    expect(response).to have_http_status(:conflict)
    expect(everything).to eq(before)

    use_own_collection(member)
    theirs = of(shared)
    apply("personal", again)
    expect(response).to have_http_status(:see_other)
    expect(account.decks.map(&:name)).to eq([ "Goblins" ]) # the file's own, made again in the collection it is applied to
    expect(of(shared)).to eq(theirs)
  end

  it "wishes are unchanged and You own follows", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- both collections, before and after
    sign_in_as(member)
    deck = stock(deck_in(account), copies: 3, proxies: 1)
    create(:lot, account:, entry:, finish: "nonfoil")
    create(:wish, account:, entry:, quantity: 2, finish: "nonfoil", max_price_cents: 250, note: "for the deck")
    create(:wish, account: shared, identity: entry.identity, quantity: 5, note: "for the club")
    wishes = -> { Wish.order(:id).map(&:attributes) }
    owned = lambda do
      [ account, shared ].map do |collection|
        collection.shared? ? use_household_collection(member) : use_own_collection(member)
        get wishes_path
        page_html.css(".c-wish__counts").map { it.text.squish }
      end.tap { use_own_collection(member) }
    end
    before = wishes.call
    expect(owned.call).to eq([ [ "Want 2 · You own 4" ], [ "Want 5 · The household owns 0" ] ])

    move(deck)

    expect(wishes.call).to eq(before)
    expect(owned.call).to eq([ [ "Want 2 · You own 1" ], [ "Want 5 · The household owns 3" ] ])
  end

  it "prices read in the destination's currency", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the card page on each side of the move
    sign_in_as(member)
    account.update!(currency: "USD")
    shared.update!(currency: "GBP")
    seed_market_price(entry, 142)
    finish_price_run(on: Date.new(2026, 11, 12))
    deck = stock(deck_in(account), copies: 1, price_paid_cents: 400)
    paid = -> { page_html.css("#copies tbody td.is-num.is-opt").map { it.text.squish } }
    get catalog_entry_path(entry)
    expect(paid.call).to eq([ "$4.00" ])

    move(deck)
    use_household_collection(member)
    get catalog_entry_path(entry)

    expect(shared.lots.pluck(:price_paid_cents)).to eq([ 400 ])
    expect(paid.call).to eq([ "£4.00" ])
    expect(page_html.at_css("#market-price").text.squish).to include("$1.42 USD", "Shown in US dollars; not converted to GBP.")
  end

  it "each export holds what its collection holds", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- two files, before and after
    sign_in_as(member)
    deck = stock(deck_in(account), copies: 3, proxies: 2)
    files = lambda do
      %w[personal shared].map do |kind|
        kind == "shared" ? use_household_collection(member) : use_own_collection(member)
        get collection_export_path, params: { kind: }
        JSON.parse(response.body)
      end.tap { use_own_collection(member) }
    end
    held = lambda do |file|
      [ file["decks"].map { it["name"] }, file["lots"].map { [ it["quantity"], it["location"] ] },
        file["proxies"].map { [ it["quantity"], it["deck"], it["zone"] ] } ]
    end
    main = { "deck" => "Goblins", "zone" => "main" }
    everything_of_it = [ [ "Goblins" ], [ [ 3, main ] ], [ [ 2, "Goblins", "main" ] ] ]
    nothing = [ [], [], [] ]
    mine, theirs = files.call
    expect([ held.call(mine), held.call(theirs) ]).to eq([ everything_of_it, nothing ])
    versions = [ mine["format_version"], theirs["format_version"] ]

    move(deck)
    mine, theirs = files.call

    expect([ held.call(mine), held.call(theirs) ]).to eq([ nothing, everything_of_it ])
    expect([ mine["format_version"], theirs["format_version"] ]).to eq(versions).and eq([ 5, 5 ])
  end

  it "the card page follows", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- both collections, before and after
    sign_in_as(member)
    deck = stock(deck_in(account), copies: 3, proxies: 2)
    create(:lot, account:, entry:, finish: "nonfoil")
    create(:lot, account: shared, entry:, finish: "nonfoil", quantity: 5)
    read = lambda do
      [ account, shared ].map do |collection|
        collection.shared? ? use_household_collection(member) : use_own_collection(member)
        get catalog_entry_path(entry)
        stats = page_html.css(".c-stats .c-stat").to_h { [ it.at_css("dt").text, it.at_css("dd").text ] }
        rows = page_html.css("#in-decks tbody tr").map do |row|
          [ row.at_css("td a").text, *row.css("td").drop(1).map { it.text.squish } ]
        end
        [ stats.values_at("Owned", "In decks", "Free to use"), rows ]
      end.tap { use_own_collection(member) }
    end
    in_goblins = [ [ "Goblins", "Main", "3", "2" ] ]
    expect(read.call).to eq([ [ %w[4 3 1], in_goblins ], [ %w[5 0 5], [] ] ])

    move(deck)

    expect(read.call).to eq([ [ %w[1 0 1], [] ], [ %w[8 3 5], in_goblins ] ])
  end
end
