require "rails_helper"

# Spec 141 FR-1, FR-2: a whole deck moved between a member's own collection and the household's.
RSpec.describe Deck::Crossing, type: :model do
  let(:household) { household_of_two }
  let(:owner) { household.first }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def own = member.account

  def deck_of(account, name: "Goblins", **attributes) = create(:deck, account:, name:, **attributes)

  def furnished(account, name: "Goblins", entry: self.entry)
    deck = deck_of(account, name:)
    create(:lot, account:, entry:, finish: "nonfoil", quantity: 2, location: deck.zone("main"))
    create(:deck_proxy, account:, zone: deck.zone("main"), entry:, quantity: 3)
    deck
  end

  # A deck of +size+ lots and +size+ proxies, each of its own printing.
  def stocked(name:, size:)
    deck = deck_of(own, name:)
    size.times do
      printing = create(:mtg_printing).entry
      create(:lot, account: own, entry: printing, finish: "nonfoil", location: deck.zone("main"))
      create(:deck_proxy, account: own, zone: deck.zone("main"), entry: printing)
    end
    deck
  end

  def crossing(deck, to: "shared", stamp: Household::Crossing.stamp(shared), deck_id: deck.location_id)
    described_class.new(user: member, to:, stamp:, deck_id:)
  end

  def state = [ Location, Deck, Lot, Deck::Proxy ].map { it.order(:id).map(&:attributes) }

  # Everything a deck is made of, with no id of its own rows, so that the same deck reads the same wherever its rows are.
  def contents(account, name = "Goblins")
    deck = account.decks.joins(:location).find_by!(locations: { name_key: Location::Name.key(name) })
    zones = deck.zones.map do |zone|
      [ zone.zone, zone.name,
        account.lots.where(location: zone).order(:id).pluck(:catalog_entry_id, :finish, :condition, :price_paid_cents, :quantity),
        account.deck_proxies.where(zone:).order(:id).pluck(:catalog_entry_id, :finish, :quantity) ]
    end
    [ deck.name, deck.collectible_type, deck.format, zones ]
  end

  # A Commander deck whose lots differ in finish, condition and price, two of them and two proxies sharing a zone, the
  # printing made later added first, so that an order by printing would differ from the order added.
  def commander_deck
    deck = deck_of(own, format: "commander")
    other = [ entry, create(:mtg_printing, finishes: %w[nonfoil foil]).entry ].last # +entry+ first, so its id is lower
    commander, main, considering = %w[commander main considering].map { deck.zone(it) }
    create(:lot, account: own, entry: other, finish: "foil", condition: "near_mint", price_paid_cents: 400, quantity: 4, location: main)
    create(:lot, account: own, entry:, finish: "nonfoil", quantity: 2, location: main)
    create(:lot, account: own, entry:, finish: "foil", condition: "damaged", quantity: 1, location: commander)
    create(:deck_proxy, account: own, zone: main, entry: other, finish: "foil", quantity: 5)
    create(:deck_proxy, account: own, zone: main, entry:, quantity: 3)
    create(:deck_proxy, account: own, zone: considering, entry:, quantity: 7)
    deck
  end

  # What a save would now refuse, or a registration no longer offers, one deck for each (spec 141 AC-1.7).
  def spoilings
    lot = ->(deck) { own.lots.find_by!(location: deck.zone("main")) }
    proxy = ->(deck) { own.deck_proxies.find_by!(zone: deck.zone("main")) }
    {
      "unregistered format" => ->(deck) { deck.update_columns(format: "retired") },
      "unlisted zone" => ->(deck) { deck.zone("sideboard").update_columns(zone: "companion") },
      "unoffered lot" => ->(deck) { spoil_lot(lot.(deck), finish: "etched", condition: "mint") },
      "unoffered proxy" => ->(deck) { proxy.(deck).update_columns(finish: "etched") },
      "retired printing" => ->(deck) { lot.(deck).entry.update_columns(retired_at: Time.current) },
      "another collectible" => ->(deck) { proxy.(deck).update_columns(catalog_entry_id: create(:catalog_entry, collectible_type: "comics").id) }
    }
  end

  def spoil_lot(lot, finish:, condition:)
    lot.update_columns(finish:, condition:, lot_key: Lot.key_for(finish, condition, nil, lot.location_id))
  end

  # What "changes nothing else" keeps: another deck with its lot and proxy, a place, an unplaced and a placed lot, a wish.
  def bystanders(account)
    furnished(account, name: "Elves")
    create(:lot, account:, entry:, finish: "nonfoil", quantity: 1)
    create(:lot, account:, entry:, finish: "nonfoil", quantity: 1, location: create(:location, account:, name: "Shelf box"))
    create(:wish, account:, entry:, finish: "nonfoil", quantity: 2)
  end

  def every_row = [ Location, Deck, Lot, Deck::Proxy, Wish ].map { it.order(:id).map(&:attributes) }

  # {#every_row} without the rows of the household collection's deck called +name+.
  def every_row_but(name)
    deck = shared.decks.joins(:location).find_by!(locations: { name: })
    zones = deck.zones.ids
    moved = [ [ deck.location_id, *zones ], [ deck.id ], shared.lots.where(location_id: zones).ids, shared.deck_proxies.where(location_id: zones).ids, [] ]
    every_row.zip(moved).map { |held, ids| held.reject { ids.include?(it["id"]) } }
  end

  # One lot of +deck+'s Main zone that a sitting whose place is that zone, a number-entry line, a sitting entry, a bulk
  # mark and a Got it's record all point at.
  def pointed_at(deck)
    zone = deck.zone("main")
    Scanner::Sitting.choose!(account: own, location: zone)
    NumberEntry.add!(account: own, entry:, quantity: 1, finish: "nonfoil", location: zone, line_key: NumberEntry.new_line_key)
    Scanner::Sitting.add!(account: own, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
    session = member.sessions.create!
    BulkSelection.for(session, own).marks.create!(lot: own.lots.sole, account: own)
    got_it(session, zone)
  end

  def got_it(session, zone)
    wish = create(:wish, account: own, entry:, finish: "nonfoil", quantity: 3)
    fields = { quantity: "2", finish: "nonfoil", condition: "", price_paid: "", location_id: zone.id.to_s }
    expect(Wish::GotIt.new(session:, wish:, printing_key: nil, shown: Wish::GotIt.shown_for(wish), location: zone, fields:).save).to be_truthy
  end

  def working_rows
    [ Location, Deck, Lot, Deck::Proxy, NumberEntry::Line, Scanner::Sitting, Scanner::SittingEntry, BulkSelection::Mark,
      Wish::Acquisition ].map { it.order(:id).map(&:attributes) }
  end

  # Makes every delete of a location fail while the block runs.
  def with_failing_removal
    ActiveRecord::Base.lease_connection.execute(
      "CREATE TEMP TRIGGER fail_deck_removal BEFORE DELETE ON locations BEGIN SELECT RAISE(ABORT, 'fail_deck_removal'); END")
    yield
  ensure
    ActiveRecord::Base.lease_connection.execute("DROP TRIGGER IF EXISTS fail_deck_removal")
  end

  # Ids that are no deck of the own collection: +deck+ is one that is, for its zone and its id with text after it.
  def no_decks_of_the_source(deck)
    gone = deck_of(own, name: "Gone").tap(&:remove!)
    moved = deck_of(own, name: "Moved").tap { crossing(it).call! }
    { "another account's deck" => create(:deck).location_id, "another member's deck" => deck_of(owner.account).location_id,
      "the destination's deck" => deck_of(shared, name: "Ours").location_id, "a place" => create(:location, account: own).id,
      "a zone" => deck.zone("main").id, "an id with text after it" => "#{deck.location_id}abc", "a removed deck" => gone.location_id,
      "a deck already moved" => moved.location_id }
  end

  # +count+ places, written at once: the limit is 500.
  def fill(account, count)
    now = Time.current
    Location.insert_all!((1..count).map do |n|
      { account_id: account.id, name: "Box #{n}", name_key: Location::Name.key("Box #{n}"), created_at: now, updated_at: now }
    end)
  end

  it "moves a deck whole", :aggregate_failures do
    deck = furnished(own)

    moved = crossing(deck).call!

    expect(moved.name).to eq("Goblins")
    expect([ own.locations.count, own.decks.count, own.lots.count, own.deck_proxies.count ]).to eq([ 0, 0, 0, 0 ])
    arrived = shared.decks.sole
    expect(arrived.name).to eq("Goblins")
    expect(shared.lots.sole).to have_attributes(location: arrived.zone("main"), quantity: 2)
    expect(shared.deck_proxies.sole).to have_attributes(zone: arrived.zone("main"), quantity: 3)
  end

  it "refuses a taken name and writes nothing", :aggregate_failures do
    deck = furnished(own)
    create(:location, account: shared, name: "goblins")
    before = state

    expect { crossing(deck).call! }.to raise_error(described_class::Blocked) { expect(it.reason).to eq(:name_taken) }
    expect(state).to eq(before)
  end

  it "keeps everything a deck is made of", :aggregate_failures do
    deck = commander_deck
    [ Location, Deck, Lot, Deck::Proxy ].each { it.update_all(created_at: 5.days.ago, updated_at: 5.days.ago) }
    was = contents(own)
    freeze_time

    crossing(deck).call!

    expect(contents(shared)).to eq(was)
    expect(was[1..2]).to eq([ "mtg", "commander" ])
    rows = [ shared.locations, shared.decks, shared.lots, shared.deck_proxies ].flat_map(&:to_a)
    expect(rows.flat_map { [ it.created_at, it.updated_at ] }).to eq([ Time.current ] * 22)
    expect(shared.lots.map(&:lot_key)).to eq(shared.lots.map { Lot.key_for(it.finish, it.condition, it.price_paid_cents, it.location_id) })
    crossing(shared.decks.sole, to: "personal").call!
    expect(contents(own)).to eq(was)
  end

  it "moves a deck larger than a batch whole", :aggregate_failures do
    stub_const("Deck::Crossing::BATCH", 2)
    deck = stocked(name: "Many", size: 5)
    was = contents(own, "Many")

    crossing(deck).call!

    expect(contents(shared, "Many")).to eq(was)
    expect([ own.lots.count, own.deck_proxies.count ]).to eq([ 0, 0 ])
  end

  it "gives every row a new id", :aggregate_failures do
    deck = furnished(own)
    old = [ own.locations, own.decks, own.lots, own.deck_proxies ].map { [ it.klass, it.ids ] }

    crossing(deck).call!

    old.each do |model, ids|
      expect(ids).not_to be_empty
      expect(model.where(id: ids)).to be_empty
    end
  end

  it "moves a deck to the member's own collection and back", :aggregate_failures do
    deck = furnished(shared)
    furnished(owner.account, name: "Theirs")
    was = contents(shared)
    others = contents(owner.account, "Theirs")
    their_rows = -> { [ owner.account.locations, owner.account.lots, owner.account.deck_proxies ].map { it.order(:id).map(&:attributes) } }
    rows = their_rows.call

    crossing(deck, to: "personal").call!

    expect(contents(own)).to eq(was)
    expect(shared.locations).to be_empty

    crossing(own.decks.sole).call!

    expect(contents(shared)).to eq(was)
    expect([ own.locations.count, own.lots.count, own.deck_proxies.count ]).to eq([ 0, 0, 0 ])
    expect(their_rows.call).to eq(rows)
    expect(contents(owner.account, "Theirs")).to eq(others)
  end

  it "moves a deck no save would accept", :aggregate_failures do
    spoilings.each do |name, spoil|
      deck = furnished(own, name:, entry: create(:mtg_printing, finishes: %w[nonfoil]).entry)
      spoil.(deck)
      was = contents(own, name)

      crossing(deck).call!

      expect(contents(shared, name)).to eq(was), name
    end
  end

  it "moves an empty deck", :aggregate_failures do
    deck = deck_of(own)
    was = contents(own)
    zoneless = deck_of(own, name: "Zoneless")
    Location.where(parent_id: zoneless.location_id).delete_all

    crossing(deck).call!
    crossing(zoneless).call!

    expect(contents(shared)).to eq(was)
    expect(was.last.map(&:first)).to eq(%w[main sideboard considering])
    expect(contents(shared, "Zoneless").last).to eq([])
    expect(own.locations).to be_empty
    expect(own.decks).to be_empty
  end

  it "changes nothing else", :aggregate_failures do
    [ own, shared ].each { bystanders(it) }
    before = every_row
    deck = furnished(own)

    crossing(deck).call!

    expect(every_row_but("Goblins")).to eq(before)
  end

  it "refuses a full destination", :aggregate_failures do
    deck_of(shared, name: "Ours") # one of the limit, and three zones that aren't
    fill(shared, 498)
    deck = furnished(own)

    crossing(deck).call!

    expect(shared.locations.top_level.count).to eq(500)
    refused = furnished(own, name: "Elves")
    namesake = deck_of(own, name: "ours")
    before = state
    expect { crossing(refused).call! }.to raise_error(described_class::Blocked) do
      expect(it).to have_attributes(reason: :full, name: "Elves", deck_id: refused.location_id.to_s)
    end
    expect { crossing(namesake).call! }.to raise_error(described_class::Blocked) { expect(it.reason).to eq(:name_taken) }
    expect(state).to eq(before)
  end

  it "takes a name a zone has", :aggregate_failures do
    deck_of(shared, name: "Ours")
    deck = furnished(own, name: "Main")

    crossing(deck).call!

    expect(shared.locations.top_level.pluck(:name)).to contain_exactly("Ours", "Main")
  end

  it "is 404 for what isn't the source's deck", :aggregate_failures do
    ids = no_decks_of_the_source(furnished(own))
    before = state

    ids.each do |what, deck_id|
      expect { crossing(nil, deck_id:).call! }.to raise_error(ActiveRecord::RecordNotFound), what
    end
    expect(state).to eq(before)
  end

  it "is refused without the household's stamp", :aggregate_failures do
    deck = furnished(own)
    theirs = household_collection_of(household_of_two(name: "Kit").last)
    stamps = [ nil, "#{Household::Crossing.stamp(shared)}0", Household::Crossing.stamp(theirs) ]
    before = state

    stamps.each do |stamp|
      [ deck.location_id, 999_999 ].each do |deck_id|
        expect { crossing(deck, stamp:, deck_id:).call! }.to raise_error(Household::Crossing::Refused)
      end
    end
    expect(state).to eq(before)
  end

  it "rolls everything back when removing the source fails", :aggregate_failures do
    deck = furnished(own)
    pointed_at(deck)
    before = working_rows
    expect(before.map(&:size)).to all(be_positive)
    expect([ NumberEntry::Line, Scanner::SittingEntry, BulkSelection::Mark, Wish::Acquisition ].map { it.sole.lot_id }).to all(eq(own.lots.sole.id))

    with_failing_removal do
      expect { crossing(deck).call! }.to raise_error(ActiveRecord::StatementInvalid, /fail_deck_removal/)
    end

    expect(working_rows).to eq(before)
  end

  it "writes in statements that don't grow with the deck" do
    moves = [ stocked(name: "Few", size: 2), stocked(name: "Many", size: 20) ].map { crossing(it) }

    few, many = moves.map { |move| count_queries { move.call! } }

    expect(many).to eq(few)
  end
end
