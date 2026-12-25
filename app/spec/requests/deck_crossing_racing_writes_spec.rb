require "rails_helper"

# Spec 141 AC-4.7, AC-4.8: a request that read the deck or one of its zones before the move and writes after it puts no lot
# or proxy of one collection in the other, and answers without a server error. A race is made by running the real move after
# the controller's read and before its write.
RSpec.describe "Writes that race a deck's move", type: :request do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  before { sign_in_as(member) }

  def account = member.account

  def page_html = Nokogiri::HTML5(response.body)

  def stream = { "Accept" => "text/vnd.turbo-stream.html" }

  # A deck of +collection+ with one copy and one proxy in Main, beside a place and an unplaced lot, so that a picker still
  # has something to offer once the deck has gone.
  def deck_in(collection)
    create(:location, account: collection, name: "Binder")
    create(:lot, account: collection, entry:, finish: "nonfoil", quantity: 2)
    create(:deck, account: collection, name: "Goblins").tap do |deck|
      create(:lot, account: collection, entry:, finish: "nonfoil", location: deck.zone("main"))
      create(:deck_proxy, account: collection, zone: deck.zone("main"), entry:)
    end
  end

  def move!(deck, to:)
    Deck::Crossing.new(user: member, to:, stamp: Household::Crossing.stamp(shared), deck_id: deck.location_id).call!
  end

  # Runs the move the first time +receiver+ is asked for +method+, then what was asked for.
  def race(receiver, method, deck, to:)
    moved = false
    allow(receiver).to receive(method).and_wrap_original do |original, *args, **options, &block|
      move!(deck, to:) unless moved
      moved = true
      original.call(*args, **options, &block)
    end
  end

  # The lots and proxies of one collection that are in a location of another.
  def astray
    Lot.where.not(location_id: nil).includes(:location).reject { it.location.account_id == it.account_id } +
      Deck::Proxy.includes(:zone).reject { it.zone.account_id == it.account_id }
  end

  def state = [ Location, Deck, Lot, Deck::Proxy, Wish ].map { it.order(:id).map(&:attributes) }

  def add_by_number(location, kind:)
    post collection_number_entry_lines_path, params: { kind:, type: "mtg", set: entry.set.code, language: entry.language,
      line: { number: entry.number, quantity: "1", finish: "nonfoil", location:, line_key: SecureRandom.hex(16) } }
  end

  def set_sitting(kind:, **sitting) = patch(scanner_sitting_path, params: { kind:, sitting: }, headers: stream)

  def expect_location_gone_on_number_entry(message, zone_label)
    expect(response).to have_http_status(:unprocessable_content)
    expect(page_html.css("#line_location_error").map(&:text)).to eq([ message ])
    offered = page_html.css("#line_location option").map(&:text)
    expect(offered).to include("Binder")
    expect(offered).not_to include(zone_label)
  end

  def expect_the_set_refused(message, zone_label)
    expect(response).to have_http_status(:unprocessable_content)
    expect(page_html.css(".c-status__message--alert").map(&:text)).to eq([ message ])
    offered = page_html.css("select[name='sitting[location_id]'] option").map(&:text)
    expect(offered).to include("Binder")
    expect(offered).not_to include(zone_label)
  end

  it "a proxy add racing a move answers 404", :aggregate_failures do
    use_household_collection(member)
    deck = deck_in(shared)
    race(Deck::Proxy::Addition, :new, deck, to: "personal")

    post deck_zone_proxies_path(deck, "main"), params: { proxy: { entry: entry.external_key, finish: "nonfoil", quantity: "3" },
      **drawn_for_household }

    expect(response).to have_http_status(:not_found)
    expect([ shared.deck_proxies.count, account.deck_proxies.sum(:quantity) ]).to eq([ 0, 1 ])
    expect(astray).to be_empty
  end

  it "a number entry add racing a move says the location is gone", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the race, then its answer
    deck = deck_in(account)
    race(NumberEntry, :add!, deck, to: "shared")

    add_by_number(deck.zone("main").id, kind: "personal")

    expect_location_gone_on_number_entry(Location::GONE, "Goblins › Main")
    expect(account.lots.pluck(:quantity, :location_id)).to eq([ [ 2, nil ] ])
    expect(shared.lots.pluck(:quantity)).to eq([ 1 ])
    expect([ NumberEntry.count, NumberEntry::Line.count ]).to eq([ 0, 0 ])
    expect(astray).to be_empty
  end

  it "a scanner Set racing a move is refused", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the sitting, the race, its answer
    use_household_collection(member)
    deck = deck_in(shared)
    set_sitting(kind: "shared", condition: "lightly_played")
    before = Scanner::Sitting.sole.attributes
    race(Scanner::Sitting, :choose!, deck, to: "personal")

    set_sitting(kind: "shared", condition: "near_mint", location_id: deck.zone("main").id)

    expect_the_set_refused(Location::HOUSEHOLD_GONE, "Goblins › Main")
    expect(Scanner::Sitting.sole.attributes).to eq(before)
    expect(astray).to be_empty
  end

  it "the other writes of a lot and a zone answer as for one that is gone", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- every write, one after another
    deck = deck_in(account)
    zone = deck.zone("main")
    zoned = account.lots.find_by!(location: zone)
    loose = account.lots.find_by!(location: nil)
    proxy = deck.proxies.sole
    wish = create(:wish, account:, entry:)
    post collection_selection_path
    patch collection_selection_path, params: { kind: "personal", go: "move", q: "", rendered_q: "", all_rendered: "0",
      shown_ids: [ loose.id ], ticked_ids: [ loose.id ] }
    move!(deck, to: "shared")
    before = state

    writes = {
      "lot edit" => -> { patch lot_path(zoned), params: { lot: { quantity: "5" }, **drawn_for_own } },
      "lot edit into the zone" => -> { patch lot_path(loose), params: { lot: { quantity: "2", location_id: zone.id }, **drawn_for_own } },
      "lot removal" => -> { delete lot_path(zoned), params: drawn_for_own },
      "Move copies" => -> { post lot_move_path(loose), params: { move: { copies: "1", location_id: zone.id }, **drawn_for_own } },
      "bulk Move to…" => -> { post collection_move_path, params: { to: zone.id, **drawn_for_own } },
      "Add to deck, copies" => -> { post catalog_entry_deck_additions_path(entry), params: { zone_id: zone.id, quantity: "1", use: "copies", **drawn_for_own } },
      "Add to deck, a proxy" => -> { post catalog_entry_deck_additions_path(entry), params: { zone_id: zone.id, quantity: "1", use: "proxy:nonfoil", **drawn_for_own } },
      "Got it" => -> { post wish_acquisition_path(wish), params: { lot: { quantity: "1", finish: "nonfoil", location_id: zone.id }, shown: Wish::GotIt.shown_for(wish), **drawn_for_own } },
      "format change" => -> { patch deck_format_path(deck), params: { deck: { format: "mtg/commander" }, **drawn_for_own } },
      "Use my copy" => -> { post deck_proxy_replacement_path(deck, proxy), params: { lots: { loose.id => "1" }, shown: { loose.id => "2" }, **drawn_for_own } },
      "Add a new copy" => -> { post deck_proxy_copy_path(deck, proxy), params: { lot: { quantity: "1", finish: "nonfoil" }, shown_quantity: "1", **drawn_for_own } },
      "proxy count change" => -> { patch deck_proxy_path(deck, proxy), params: { proxy: { quantity: "4" }, **drawn_for_own } }
    }
    writes.each do |name, write|
      write.call

      expect(response).to have_http_status(:not_found), "#{name} answered #{response.status}"
      expect(state).to eq(before), "#{name} wrote"
    end
    expect(astray).to be_empty
  end

  # The count is changed on a proxy read before the move: the update meets no row, as for a proxy removed under it.
  it "changes nothing when a proxy count change races the move", :aggregate_failures do
    deck = deck_in(account)
    race(Deck::Proxy, :parse_quantity, deck, to: "shared")

    patch deck_proxy_path(deck, deck.proxies.sole), params: { proxy: { quantity: "4" }, **drawn_for_own }

    expect(response).to have_http_status(:see_other)
    expect(Deck::Proxy.pluck(:account_id, :quantity)).to eq([ [ shared.id, 1 ] ])
    expect(astray).to be_empty
  end

  it "ticking rows as their deck moves is no error", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the race, then its answer
    deck = deck_in(account)
    zoned = account.lots.find_by!(location: deck.zone("main"))
    loose = account.lots.find_by!(location: nil)
    post collection_selection_path
    allow(BulkSelection).to receive(:for).and_wrap_original do |find, *args|
      find.call(*args).tap do |selection|
        moved = false
        allow(selection).to receive(:transaction).and_wrap_original do |original, *targs, **options, &block|
          move!(deck, to: "shared") unless moved
          moved = true
          original.call(*targs, **options, &block)
        end
      end
    end

    patch collection_selection_path, params: { kind: "personal", go: "filter", q: "", rendered_q: "", all_rendered: "0",
      shown_ids: [ zoned.id, loose.id ], ticked_ids: [ zoned.id, loose.id ] }

    expect(response).to have_http_status(:see_other)
    expect(account.lots.ids).to eq([ loose.id ])
    expect(BulkSelection::Mark.pluck(:lot_id)).to eq([ loose.id ])
  end

  it "the addresses that name the zone behave as for a removed location", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- each address, one after another
    deck = deck_in(account)
    zone = deck.zone("main")
    move!(deck, to: "shared")
    before = state

    [ zone.id.to_s, "deck:#{deck.location_id}" ].each do |filter|
      get collection_path(view: "table", location: filter)

      expect(response).to have_http_status(:ok), "#{filter} answered #{response.status}"
      expect(page_html.css("tbody tr").size).to eq(1), filter
      expect(page_html.css("select[name=location] option[selected]").map { it["value"] } - [ "" ]).to be_empty, filter
    end

    post catalog_entry_lots_path(entry), params: { lot: { quantity: "1", location_id: zone.id }, **drawn_for_own }
    expect(response).to have_http_status(:not_found)

    add_by_number(zone.id, kind: "personal")
    expect_location_gone_on_number_entry(Location::GONE, "Goblins › Main")

    set_sitting(kind: "personal", location_id: zone.id)
    expect_the_set_refused(Location::GONE, "Goblins › Main")

    expect(state).to eq(before)
    expect(Scanner::Sitting.count).to eq(0)
  end
end
