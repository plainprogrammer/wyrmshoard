require "rails_helper"

# Spec 174 Story 3, FR-2: a household past its margin edits, removes, moves, builds decks and exports as at any size. The
# household is on Free and holds 600 printings, 50 past the ceiling; each example checks that the write happened.
# rubocop:disable RSpec/ExampleLength -- each example walks one group of actions and what each leaves
RSpec.describe "Nothing but adding is restricted past the margin", :hosted, type: :request do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:account) { member.account }
  # The printings the member holds, one nonfoil copy of each, past the ceiling on their own.
  let!(:held) do
    Household.where(id: account.household_id).update_all(plan_key: "free")
    fill_printings(account, 600)
  end

  before { sign_in_as(member) }

  def lot_of(number, collection = account) = collection.lots.where(catalog_entry_id: held.fetch(number)).sole

  def entry(number) = Catalog::Entry.find(held.fetch(number))

  def stamp = Household::Crossing.stamp(shared)

  def to_shared = { direction: "shared", household_stamp: stamp, **drawn_for_own }

  def to_own = { direction: "personal", household_stamp: stamp, **drawn_for_household }

  # The last write went through: redirected, with no refusal among its flash.
  def expect_done(what)
    expect([ response.status, flash[:alert] ]).to eq([ 303, nil ]), "#{what}: #{response.status} #{flash[:alert]}"
  end

  def tick(*lots, go:, kind: drawn_for_own)
    post collection_selection_path, params: { q: "", **kind }
    patch collection_selection_path, params: { go:, q: "", rendered_q: "", all_rendered: "0", shown_ids: lots.map(&:id), ticked_ids: lots.map(&:id), **kind }
  end

  # Build mode's buttons (spec 173) write lots through `Lot::Transfer`, never `Lot.add!`: copies change place, so the gate is
  # never asked and the count can't move.
  it "cuts, steps and moves a row in build mode, and undoes, keeping the stored count right", :aggregate_failures do # AC-3.1
    deck = create(:deck, account:)
    create_lot_in_zone(deck, "main", entry: entry(0), quantity: 3, finish: "nonfoil")
    row = [ deck, "main", held.first ]
    sent = ->(owned, **more) { { shown: { owned: owned.to_s, borrowed: "0", proxy: "0" }, view: "main", **more, **drawn_for_own } }
    in_zone = ->(key) { account.lots.where(location_id: deck.zone(key).id).sum(:quantity) }
    check = lambda do |what, main, considering = 0|
      expect_done(what)
      expect([ in_zone.("main"), in_zone.("considering") ]).to eq([ main, considering ]), what
      expect(Household.where(id: account.household_id).pick(:entry_count)).to eq(600), what
      Household.where(id: account.household_id).update_all(entry_count: 7) # a stale figure the next write puts right
    end
    undo = lambda do
      get deck_build_path(deck)
      form = Nokogiri::HTML5(response.body).at_css("button#build-undo").ancestors("form").first
      post form["action"], params: form.css("input[type=hidden]").to_h { [ it["name"], it["value"] ] }.except("authenticity_token")
    end

    get deck_build_path(deck)
    expect(response.body).to include('id="entry_limit"')

    post deck_build_card_cut_path(*row), params: sent.(3, cuts: "")
    check.("Cut", 0)
    undo.()
    check.("Undo of the Cut", 3)
    delete deck_build_card_copy_path(*row), params: sent.(3, cuts: "")
    check.("One fewer", 2)
    post deck_build_card_copy_path(*row), params: sent.(2)
    check.("One more", 3)
    post deck_build_card_move_path(*row), params: sent.(3, to: "considering")
    check.("the move", 0, 3)
    undo.()
    check.("Undo of the move", 3)
  end

  it "edits a lot's quantity, finish, condition, price and location, and moves its copies", :aggregate_failures do # AC-3.1
    lot = lot_of(0)
    shelf = create(:location, account:, name: "Shelf")

    patch lot_path(lot), params: { lot: { quantity: "3", finish: "foil", condition: "near_mint", price_paid: "1.50", location_id: shelf.id }, **drawn_for_own }
    expect_done("the edit")
    expect(lot.reload).to have_attributes(quantity: 3, finish: "foil", condition: "near_mint", price_paid_cents: 150, location_id: shelf.id)

    post lot_move_path(lot), params: { move: { copies: "1", location_id: "" }, **drawn_for_own }
    expect_done("Move copies")
    expect(account.lots.where(catalog_entry_id: held.first).pluck(:quantity)).to contain_exactly(2, 1)
  end

  it "changes the condition of a selection and moves it", :aggregate_failures do # AC-3.1
    lots = [ lot_of(0), lot_of(1) ]
    shelf = create(:location, account:, name: "Shelf")

    tick(*lots, go: "set_condition")
    post collection_condition_change_path, params: { condition: "lightly_played", **drawn_for_own }
    expect_done("Set condition")
    expect(lots.map { it.reload.condition }).to eq(%w[lightly_played lightly_played])

    tick(*lots, go: "move")
    post collection_move_path, params: { to: shelf.id, **drawn_for_own }
    expect_done("Move to")
    expect(lots.map { it.reload.location_id }).to eq([ shelf.id, shelf.id ])
  end

  it "moves a lot and a selection to the household and back", :aggregate_failures do # AC-3.2
    post lot_crossing_path(lot_of(0)), params: { move: { copies: "1", location_id: "" }, **to_shared }
    expect_done("a lot to the household")
    use_household_collection(member)
    post lot_crossing_path(lot_of(0, shared)), params: { move: { copies: "1", location_id: "" }, **to_own }
    expect_done("a lot back")

    use_own_collection(member)
    cross_selection(lot_of(1), to_shared, drawn_for_own)
    expect_done("a selection to the household")
    use_household_collection(member)
    cross_selection(lot_of(1, shared), to_own, drawn_for_household)
    expect_done("a selection back")
    expect([ account.lots.count, shared.lots.count ]).to eq([ 600, 0 ])
  end

  def cross_selection(lot, fields, kind)
    tick(lot, go: "move_collection", kind:)
    get new_collection_crossing_path
    counted = Nokogiri::HTML5(response.body).at_css(%(input[name="counted"]))["value"]
    post collection_crossing_path, params: { move: { location_id: "" }, counted:, **fields }
  end

  it "moves a whole deck to the household and back", :aggregate_failures do # AC-3.2
    deck = create(:deck, account:, name: "Goblins")
    lot_of(0).update!(location: deck.zone("main"))

    post deck_crossing_path(deck), params: to_shared
    expect_done("a deck to the household")
    expect(shared.lots.count).to eq(1)

    use_household_collection(member)
    post deck_crossing_path(shared.decks.sole), params: to_own
    expect_done("a deck back")
    expect([ shared.lots.count, account.lots.count ]).to eq([ 0, 600 ])
  end

  it "borrows copies into a deck, returns them and marks them returned", :aggregate_failures do # AC-3.2
    deck = create(:deck, account:, name: "Izzet Tempo")
    source = create(:lot, account: shared, entry: entry(0), quantity: 2, finish: "nonfoil")
    proxy = create(:deck_proxy, account:, zone: deck.zone("main"), entry: entry(0), quantity: 2)

    post deck_proxy_borrowing_path(deck, proxy), params: { lots: { source.id => "2" }, shown: { source.id => "2" }, **to_shared }
    expect_done("the borrow")
    expect(shared.lots.borrowed.sum(:quantity)).to eq(2)

    post deck_zone_returns_path(deck, "main"), params: { entry: entry(0).external_key, lots: { shared.lots.borrowed.sole.id => "1" }, **to_shared }
    expect_done("the return")
    use_household_collection(member)
    post lot_marked_return_path(shared.lots.borrowed.sole), params: { return: { copies: "1" }, **drawn_for_household }
    expect_done("Mark returned")
    expect(shared.lots.borrowed.count).to eq(0)
  end

  it "creates a deck, changes its format, adds to it, checks it and removes it", :aggregate_failures do # AC-3.3
    post decks_path, params: { deck: { name: "Elves", format: "mtg/modern" }, **drawn_for_own }
    expect_done("the new deck")
    deck = account.decks.sole
    patch deck_format_path(deck), params: { deck: { format: "mtg/pauper" }, **drawn_for_own }
    expect_done("the format")
    expect(deck.reload.format).to eq("pauper")

    post catalog_entry_deck_additions_path(entry(0)), params: { zone_id: deck.zone("main").id, use: "copies", quantity: "1", shown_copies: "1", **drawn_for_own }
    expect_done("free copies added")
    post deck_zone_proxies_path(deck, "main"), params: { proxy: { entry: entry(1).external_key, finish: "nonfoil", quantity: "1" }, **drawn_for_own }
    expect_done("the proxy")
    swapped = lot_of(1)
    post deck_proxy_replacement_path(deck, Deck::Proxy.sole), params: { lots: { swapped.id => "1" }, shown: { swapped.id => "1" }, **drawn_for_own }
    expect_done("the proxy swapped")
    expect([ account.lots.where(location_id: deck.zone("main").id).count, Deck::Proxy.count ]).to eq([ 2, 0 ])

    get deck_check_path(deck)
    expect(response).to have_http_status(:ok)
    # A deck that holds copies is removed by nobody at any size: its copies are moved out first.
    account.lots.where(location_id: deck.zone("main").id).find_each do |lot|
      post lot_move_path(lot), params: { move: { copies: lot.quantity.to_s, location_id: "" }, **drawn_for_own }
      expect_done("a copy moved out")
    end
    delete deck_path(deck), params: drawn_for_own
    expect_done("the deck removed")
    expect([ account.decks.count, account.lots.sum(:quantity) ]).to eq([ 0, 600 ])
  end

  it "removes a lot and a selection", :aggregate_failures do # AC-3.4
    delete lot_path(lot_of(0)), params: drawn_for_own
    expect_done("a lot removed")

    tick(lot_of(1), lot_of(2), go: "remove")
    post collection_bulk_removals_path, params: drawn_for_own
    expect_done("a selection removed")
    expect(account.lots.count).to eq(597)
  end

  it "undoes a number-entry line, a scanner entry and a Got it", :aggregate_failures do # AC-3.4
    printing = entry(0)
    post collection_number_entry_lines_path, params: { type: "mtg", set: printing.set.code, language: "en",
      line: { number: printing.number, quantity: "1", line_key: SecureRandom.hex(16) }, **drawn_for_own }
    expect_done("the line")
    post scanner_sitting_entries_path, params: { entry: { printing: entry(1).external_key, finish: "nonfoil", reading_key: "a" * 32 }, **drawn_for_own }
    expect(response).to have_http_status(:ok)
    wish = create(:wish, account:, entry: entry(2), finish: "nonfoil")
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_own }
    expect_done("the Got it")

    post collection_number_entry_line_undo_path(NumberEntry::Line.sole), params: drawn_for_own
    expect_done("the line's undo")
    post scanner_sitting_entry_undo_path(Scanner::SittingEntry.sole), params: drawn_for_own, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(response).to have_http_status(:ok)
    post wish_acquisition_undo_path(account.wish_acquisitions.usable.sole), params: drawn_for_own
    expect_done("Got it's undo")
    expect([ account.lots.sum(:quantity), account.wishes.count ]).to eq([ 600, 1 ])
  end

  it "exports everything, and names no plan and no limit", :aggregate_failures do # AC-3.5
    get collection_export_path(**drawn_for_own)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["lots"].size).to eq(600)
    expect(response.body).not_to match(/plan|limit/i)
  end
end
# rubocop:enable RSpec/ExampleLength
