require "rails_helper"

# Spec 140 decisions 3 to 7: the set-based move of a bulk selection into the other collection.
RSpec.describe Lot::BulkCrossing, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:session) { member.sessions.create! }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:shelf) { create(:location, account: shared, name: "Shelf box") }

  def own = member.account

  def lot_in(account, quantity: 1, finish: "nonfoil", entry: self.entry, **attributes)
    create(:lot, account:, entry:, finish:, quantity:, **attributes)
  end

  def place_of(account) = create(:location, account:)

  def select_all(account = own, query: "", location: "")
    BulkSelection.for(session, account).restart!(query:, sort: CollectionTable::Sort.parse(nil, nil), location:, all: true)
  end

  def state = [ Lot, Location, Loan, Deck::Proxy ].map { |model| model.order(:id).map(&:attributes) }

  # A printing of its own name, for the name filter.
  def named(name) = create(:mtg_printing, entry: create(:catalog_entry, name:), finishes: %w[nonfoil foil]).entry

  def counted(account = own) = described_class.count(BulkSelection.of(session, account)&.lots || Lot.none)

  def move(to: "shared", location_id: shelf.id.to_s, from: own, digest: counted(from).digest)
    described_class.new(user: member, session:, to:, stamp: Household::Crossing.stamp(shared), location_id:, counted: digest).call!
  end

  it "moves the selected lots into the destination place", :aggregate_failures do
    create(:lot, account: own, entry:, finish: "nonfoil", quantity: 2)
    create(:lot, account: own, entry:, finish: "foil", quantity: 5)
    select_all

    result = move

    expect(result.moved).to eq(7)
    expect(shared.lots.where(location: shelf).pluck(:finish, :quantity)).to contain_exactly([ "nonfoil", 2 ], [ "foil", 5 ])
    expect(own.lots).to be_empty
  end

  it "adds to the destination lot of the same identity, keeping its id and added time", :aggregate_failures do
    twin = lot_in(shared, quantity: 3, location: shelf)
    added = twin.reload.created_at
    lot_in(own, quantity: 2)
    select_all
    travel_to 1.day.from_now

    move

    expect(shared.lots.sole).to have_attributes(id: twin.id, quantity: 5, created_at: added, updated_at: Time.current)
    expect(own.lots).to be_empty
  end

  it "makes one lot of selected lots that differed only in their place", :aggregate_failures do
    lot_in(own, quantity: 2, location: place_of(own))
    lot_in(own, quantity: 4, location: place_of(own))
    select_all

    result = move

    expect(result).to have_attributes(moved: 6, place: shelf)
    expect(shared.lots.sole).to have_attributes(quantity: 6, location: shelf)
    expect(own.lots).to be_empty
  end

  it "keeps lots apart that differ in finish, condition or price paid" do
    lot_in(own)
    lot_in(own, finish: "foil", quantity: 2)
    lot_in(own, condition: "near_mint", quantity: 3)
    lot_in(own, price_paid_cents: 100, quantity: 4)
    select_all

    move

    expect(shared.lots.pluck(:finish, :condition, :price_paid_cents, :quantity)).to contain_exactly(
      [ "nonfoil", nil, nil, 1 ], [ "foil", nil, nil, 2 ], [ "nonfoil", "near_mint", nil, 3 ], [ "nonfoil", nil, 100, 4 ])
  end

  it "moves to no location when none is chosen", :aggregate_failures do
    lot_in(own, condition: "near_mint", price_paid_cents: 400, location: place_of(own))
    select_all

    result = move(location_id: "")

    expect(result.place).to be_nil
    expect(shared.lots.sole).to have_attributes(location_id: nil, lot_key: Lot.key_for("nonfoil", "near_mint", 400))
  end

  it "moves from the household collection into the member's own", :aggregate_failures do
    binder = place_of(own)
    lot_in(shared, quantity: 3, location: shelf)
    select_all(shared)

    result = move(to: "personal", from: shared, location_id: binder.id.to_s)

    expect(result).to have_attributes(moved: 3, place: binder)
    expect(own.lots.sole).to have_attributes(location: binder, quantity: 3)
    expect(shared.lots).to be_empty
  end

  it "takes lots out of deck zones and leaves the deck's proxies", :aggregate_failures do
    zone = create(:deck, account: own, name: "Mine").zone("main")
    create(:deck_proxy, account: own, zone:, entry:)
    lot_in(own, quantity: 2, location: zone)
    proxies = Deck::Proxy.order(:id).map(&:attributes)
    select_all

    move

    expect(own.lots).to be_empty
    expect(shared.lots.sole).to have_attributes(location: shelf, quantity: 2)
    expect(Deck.where(account_id: own.id).count).to eq(1)
    expect(Deck::Proxy.order(:id).map(&:attributes)).to eq(proxies)
  end

  it "moves exactly the matching lots under a name and a place filter, exceptions left", :aggregate_failures do
    bolt, shock, box = named("Lightning Bolt"), named("Shock"), place_of(own)
    lot_in(own, entry: bolt, quantity: 1, location: box)
    lot_in(own, entry: bolt, finish: "foil", quantity: 2, location: box)
    excepted = lot_in(own, entry: bolt, condition: "damaged", quantity: 3, location: box)
    elsewhere = lot_in(own, entry: bolt, quantity: 4)
    other_name = lot_in(own, entry: shock, quantity: 5, location: box)
    select_all(query: "bolt", location: box.id.to_s)
    BulkSelection.of(session, own).marks.create!(lot_id: excepted.id, account_id: own.id)

    result = move

    expect(result.moved).to eq(3)
    expect(own.lots).to contain_exactly(excepted, elsewhere, other_name)
    expect(shared.lots.pluck(:finish, :quantity)).to contain_exactly([ "nonfoil", 1 ], [ "foil", 2 ])
  end

  describe "beside the one-lot move" do
    # One household's lots before a move, made the same way for both: lots that merge among themselves, one that merges with
    # a destination lot, one whose twin is in another place and so doesn't, placed and priced ones.
    def seed(user)
      from, into = user.account, household_collection_of(user)
      box, crate, target, other = [ [ from, "Box" ], [ from, "Crate" ], [ into, "Shelf box" ], [ into, "Attic" ] ].map do |account, name|
        create(:location, account:, name:)
      end
      lot_in(from, quantity: 2, condition: "near_mint", price_paid_cents: 400, location: box)
      lot_in(from, quantity: 3, condition: "near_mint", price_paid_cents: 400, location: crate)
      lot_in(from, finish: "foil", quantity: 4)
      lot_in(from, price_paid_cents: 100, location: box)
      lot_in(into, price_paid_cents: 100, quantity: 5, location: target)
      lot_in(into, finish: "foil", quantity: 6, location: other)
      lot_in(into, quantity: 7)
      target
    end

    # The member's own lots moved by {Lot::Crossing}, one at a time.
    def move_one_by_one(user, place)
      stamp = Household::Crossing.stamp(household_collection_of(user))
      user.account.lots.order(:id).each do |lot|
        Lot::Crossing.new(user:, to: "shared", stamp:, lot_id: lot.id, location_id: place.id.to_s).call!
      end
    end

    # What an account holds, ids aside: each lot's identity (the place by name) and which of two times it was added and changed.
    def held(account, seeded:, moved:)
      account.lots.includes(:location).map do |lot|
        times = [ lot.created_at, lot.updated_at ].map { |at| { seeded => :seeded, moved => :moved }.fetch(at) }
        [ lot.catalog_entry_id, lot.finish, lot.condition, lot.price_paid_cents, lot.location&.name, lot.quantity,
          lot.lot_key.delete_suffix("|#{lot.location_id}"), *times ]
      end
    end

    it "arrives as the one-lot move would", :aggregate_failures do
      one_by_one = household_of_two.last
      seeded, moved = 2.days.ago.change(usec: 0), 1.day.ago.change(usec: 0)
      travel_to(seeded)
      places = [ one_by_one, member ].map { seed(it) }
      travel_to(moved)

      move_one_by_one(one_by_one, places.first)
      select_all
      move(location_id: places.last.id.to_s)

      expected = held(household_collection_of(one_by_one), seeded:, moved:)
      expect(expected.size).to eq(5)
      expect(held(shared, seeded:, moved:)).to match_array(expected)
      expect([ own, one_by_one.account ].flat_map { held(it, seeded:, moved:) }).to eq([])
    end
  end

  it "writes in a fixed number of statements per 1,000 lots", :aggregate_failures do
    prices = (1..).each
    statements = lambda do |alone, merging = 0|
      alone.times { lot_in(own, price_paid_cents: prices.next) }
      merging.times do
        price = prices.next
        lot_in(shared, price_paid_cents: price, location: shelf)
        lot_in(own, price_paid_cents: price)
      end
      select_all
      write_statements_to("lots") { move }.size
    end

    few = statements.call(3)
    expect(few).to eq(2)
    expect(statements.call(6)).to eq(few)
    expect(statements.call(3, 2)).to eq(few + 2)
  end

  # The count of a new read of the selection under +limit+, and the statements it took.
  def count_under(limit)
    stub_const("Lot::BulkCrossing::LIMIT", limit)
    selected = BulkSelection.of(session, own).lots
    answer = nil
    statements = count_queries { answer = described_class.count(selected) }
    [ answer, statements ]
  end

  it "counts a selection over the limit without reading its lots", :aggregate_failures do
    lot_in(own, quantity: 2, price_paid_cents: 100, location: place_of(own))
    lot_in(own, finish: "foil", quantity: 3)
    select_all

    _, under = count_under(2)
    answer, over = count_under(1)

    expect(answer).to have_attributes(lots: 2, copies: 5, digest: nil, priced: false, placed: false)
    expect(over).to eq(under - 1)
  end

  it "counts the selection's lots, copies, price and place", :aggregate_failures do
    first, second = lot_in(own, quantity: 2), lot_in(own, finish: "foil", quantity: 3)
    select_all

    expect(counted).to have_attributes(lots: 2, copies: 5, priced: false, placed: false, digest: match(/\A\h{64}\z/))
    second.update!(price_paid_cents: 100)
    expect(counted).to have_attributes(priced: true, placed: false)
    second.update!(location: place_of(own))
    expect(counted).to have_attributes(priced: true, placed: true)
    first.destroy!
    expect(counted).to have_attributes(lots: 1, copies: 3)
  end

  it "changes the digest with the lots and their quantities and with nothing else", :aggregate_failures do
    first = lot_in(own, quantity: 2)
    select_all
    before = counted.digest

    first.update!(condition: "damaged", price_paid_cents: 100, location: place_of(own))
    expect(counted.digest).to eq(before)
    first.update!(quantity: 1)
    changed = counted.digest
    expect(changed).not_to eq(before)
    lot_in(own, finish: "foil")
    expect(counted.digest).not_to eq(changed)
  end

  describe "a household lot partly borrowed" do
    # Five household copies in a place, two of them lent to the member, and one more lot; answers the borrowed lot.
    def lend_part
      zone = create(:deck, account: own, name: "Mine").zone("main")
      source = lot_in(shared, quantity: 5, location: shelf)
      Loan::Borrowing.new(household: shared, borrower: member, zone:, picks: [ [ source, 2 ] ]).call!
      lot_in(shared, finish: "foil", quantity: 1)
      shared.lots.borrowed.sole
    end

    def loan_of(lot) = [ lot.reload.attributes, lot.location.reload.attributes, Loan.order(:id).map(&:attributes) ]

    it "leaves borrowed copies behind when everything is selected", :aggregate_failures do
      borrowed = lend_part
      before = loan_of(borrowed)
      select_all(shared)

      expect(counted(shared)).to have_attributes(lots: 2, copies: 4)
      expect(move(to: "personal", from: shared, location_id: "").moved).to eq(4)
      expect(loan_of(borrowed)).to eq(before)
      expect(shared.lots).to contain_exactly(borrowed)
      expect(own.lots.pluck(:finish, :quantity)).to contain_exactly([ "nonfoil", 3 ], [ "foil", 1 ])
    end
  end

  it "raises rather than lose copies when a destination row conflicts", :aggregate_failures do
    # A row whose key says the shelf and whose place says none: the lookup by place misses it, and the unique index does not.
    lot_in(shared, quantity: 3, location: shelf).update_columns(location_id: nil)
    lot_in(own, quantity: 2)
    select_all
    before = state

    expect { move }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(state).to eq(before)
  end
end
