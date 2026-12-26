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

  def crossing(to: "shared", location_id: shelf.id.to_s, from: own, digest: counted(from).digest, stamp: Household::Crossing.stamp(shared))
    described_class.new(user: member, session:, to:, stamp:, location_id:, counted: digest)
  end

  def move(**fields) = crossing(**fields).call!

  # The error a move raises, which must change nothing.
  def refusal(**fields)
    shelf # made before the snapshot, not by the move's default argument
    before = state
    move(**fields)
    raise "the move was not refused"
  rescue Lot::BulkMove::NoLotsLeft, Lot::CapExceeded, Household::Crossing::Refused, ActiveRecord::RecordNotFound,
      described_class::TooMany, described_class::Changed, described_class::Unsaveable => error
    expect(state).to eq(before)
    error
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
    expect(statements.call(3, 2)).to eq(few + 1) # one statement sets every destination lot that gains copies
  end

  it "gives each destination lot its own total in one statement", :aggregate_failures do
    twins = [ 1, 1, 3 ].each_with_index.map do |held, price|
      lot_in(own, quantity: 2, price_paid_cents: price)
      lot_in(shared, quantity: held, price_paid_cents: price, location: shelf)
    end
    select_all

    writes = write_statements_to("lots") { move }

    expect(twins.map { it.reload.quantity }).to eq([ 3, 3, 5 ])
    expect(writes.grep(/\A\s*UPDATE/).size).to eq(1)
  end

  it "writes every slice when the lots are more than one statement holds", :aggregate_failures do
    stub_const("Lot::BulkCrossing::BATCH", 2)
    3.times { lot_in(shared, price_paid_cents: it, location: shelf) }
    8.times { lot_in(own, quantity: 2, price_paid_cents: it) }
    select_all

    expect(move.moved).to eq(16)
    expect(shared.lots.order(:price_paid_cents).pluck(:quantity)).to eq([ 3, 3, 3, 2, 2, 2, 2, 2 ])
    expect(own.lots).to be_empty
  end

  it "says the lots and copies its digest covers, though a lot is added while it counts" do
    lot_in(own, quantity: 2)
    select_all
    selected = BulkSelection.of(session, own).lots
    allow(selected).to receive(:pluck).and_wrap_original do |original, *columns|
      lot_in(own, finish: "foil", quantity: 3)
      original.call(*columns)
    end

    expect(described_class.count(selected)).to have_attributes(lots: 2, copies: 5, digest: counted.digest)
  end

  # The count of a new read of the selection under +limit+, and its statements that read what a lot holds.
  def count_under(limit)
    stub_const("Lot::BulkCrossing::LIMIT", limit)
    selected = BulkSelection.of(session, own).lots
    statements = []
    record = ->(*, payload) { statements << payload[:sql] }
    answer = ActiveSupport::Notifications.subscribed(record, "sql.active_record") { described_class.count(selected) }
    [ answer, statements.grep(/"lots"\."price_paid_cents"/) ]
  end

  it "counts a selection over the limit without reading its lots", :aggregate_failures do
    lot_in(own, quantity: 2, price_paid_cents: 100, location: place_of(own))
    lot_in(own, finish: "foil", quantity: 3)
    select_all

    _, under = count_under(2)
    answer, over = count_under(1)

    expect(answer).to have_attributes(lots: 2, copies: 5, digest: nil, priced: false, placed: false)
    expect([ under.size, over.size ]).to eq([ 1, 0 ])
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
    # +copies+ of a household lot borrowed by the member into a deck of their own.
    def lend(lot, copies)
      zone = create(:deck, account: own, name: "Mine").zone("main")
      Loan::Borrowing.new(household: shared, borrower: member, zone:, picks: [ [ lot, copies ] ]).call!
    end

    # Five household copies in a place, two of them lent to the member, and one more lot; answers the borrowed lot.
    def lend_part
      lend(lot_in(shared, quantity: 5, location: shelf), 2)
      lot_in(shared, finish: "foil", quantity: 1)
      shared.lots.borrowed.sole
    end

    def loan_of(lot) = [ lot.reload.attributes, lot.location.reload.attributes, Loan.order(:id).map(&:attributes) ]

    it "refuses when copies of a counted lot were borrowed since", :aggregate_failures do
      source = lot_in(shared, quantity: 5, location: shelf)
      select_all(shared)
      digest = counted(shared).digest
      lend(source, 2)

      expect(refusal(to: "personal", from: shared, location_id: "", digest:)).to be_a(described_class::Changed)
      expect(move(to: "personal", from: shared, location_id: "").moved).to eq(3)
      expect(own.lots.sum(:quantity)).to eq(3)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(2)
    end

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

  it "refuses a selection of no lot", :aggregate_failures do
    mine, theirs = lot_in(own), lot_in(shared)
    expect(refusal).to have_attributes(class: Lot::BulkMove::NoLotsLeft, message: BulkSelection::NONE_LEFT)

    select_all(shared) # a selection made in the destination is none of the source's
    expect(refusal).to be_a(Lot::BulkMove::NoLotsLeft)

    select_all
    mine.destroy!
    expect(refusal).to have_attributes(class: Lot::BulkMove::NoLotsLeft, message: BulkSelection::NONE_LEFT)

    select_all(shared)
    theirs.destroy!
    expect(refusal(to: "personal", from: shared, location_id: ""))
      .to have_attributes(class: Lot::BulkMove::NoLotsLeft, message: BulkSelection::HOUSEHOLD_NONE_LEFT)
  end

  describe "the first refusal, in the spec's order" do
    # Two lots, one of which will be past the cap where it goes, and both selected.
    def selected_pair
      stuck = lot_in(own)
      lot_in(own, finish: "foil", quantity: 2)
      lot_in(shared, finish: "foil", quantity: 9_999, location: shelf)
      select_all
      stuck.tap { it.update_columns(finish: "etched") }
    end

    it "answers the first refusal in the spec's order", :aggregate_failures do
      foreign = place_of(own).id.to_s
      expect(refusal(location_id: foreign, digest: "stale")).to be_a(Lot::BulkMove::NoLotsLeft)

      stuck = selected_pair
      stub_const("Lot::BulkCrossing::LIMIT", 1)
      expect(refusal(location_id: foreign, digest: "stale")).to be_a(ActiveRecord::RecordNotFound)
      expect(refusal(digest: "stale")).to be_a(described_class::TooMany)
      stub_const("Lot::BulkCrossing::LIMIT", 2)
      expect(refusal(digest: "stale")).to be_a(described_class::Changed)
      expect(refusal).to be_a(described_class::Unsaveable)
      stuck.update_columns(finish: "nonfoil")
      expect(refusal).to be_a(Lot::CapExceeded)
    end
  end

  it "refuses a place that is not the destination's", :aggregate_failures do
    lot_in(own)
    select_all
    lend_to_zone(member, create(:deck, account: own, name: "Borrower"), "main")
    loan = shared.lots.borrowed.sole.location
    ids = [ place_of(own), place_of(create(:user).account), create(:deck, account: shared).location, loan ].map { it.id.to_s }

    [ *ids, "none", "12abc", "#{shelf.id}abc" ].each do |id|
      expect(refusal(location_id: id)).to be_a(ActiveRecord::RecordNotFound), "for #{id.inspect}"
    end
  end

  it "refuses more than the limit and allows exactly it", :aggregate_failures do
    lots = [ lot_in(own), lot_in(own, finish: "foil"), lot_in(own, condition: "damaged") ]
    select_all
    stub_const("Lot::BulkCrossing::LIMIT", 2)

    expect(refusal.message)
      .to eq("This selection has 3 lots. At most 2 can move at once. Filter the collection and move it in parts.")
    lots.last.destroy!
    expect(move.moved).to eq(2)
  end

  it "says the counts of a selection over the limit delimited" do
    expect(described_class.too_many(8210)).to have_attributes(class: described_class::TooMany,
      message: "This selection has 8,210 lots. At most 5,000 can move at once. Filter the collection and move it in parts.")
  end

  it "refuses more than the limit without reading the lots", :aggregate_failures do
    lot_in(own)
    lot_in(own, finish: "foil")
    select_all
    stub_const("Lot::BulkCrossing::LIMIT", 1)
    attempt = crossing
    statements = []
    record = ->(*, payload) { statements << payload[:sql] }

    ActiveSupport::Notifications.subscribed(record, "sql.active_record") do
      expect { attempt.call! }.to raise_error(described_class::TooMany)
    end

    expect(statements.grep(/COUNT/)).not_to be_empty
    expect(statements.grep(/SELECT "lots"\.\*/)).to eq([])
  end

  it "refuses a selection that changed since it was counted", :aggregate_failures do
    first = lot_in(own, quantity: 2)
    select_all
    digest = counted.digest
    added = lot_in(own, finish: "foil")
    expect(refusal(digest:)).to have_attributes(class: described_class::Changed,
      message: "The selection changed since this page opened. Check the count and move again.")

    digest = counted.digest
    added.destroy!
    expect(refusal(digest:)).to be_a(described_class::Changed)

    digest = counted.digest
    first.update!(quantity: 3)
    expect(refusal(digest:)).to be_a(described_class::Changed)
    expect(refusal(digest: "")).to be_a(described_class::Changed)
    expect(move.moved).to eq(3)
  end

  describe "a lot that can no longer be saved" do
    # A finish the printing no longer lists; named to come last in the table though made first.
    def withdrawn_finish
      lot = lot_in(own, entry: named("Zap"))
      MTG::Printing.find_by!(catalog_entry_id: lot.catalog_entry_id).update!(finishes: %w[foil])
      lot
    end

    def unknown_condition
      lot_in(own, entry: named("Abrade")).tap { it.update_column(:condition, "worn") }
    end

    def named_by_refusal
      error = refusal
      expect(error).to be_a(described_class::Unsaveable)
      expect(error.lot.association(:entry)).to be_loaded
      expect(error.lot.entry.association(:set)).to be_loaded
      error.lot
    end

    it "refuses a lot that can no longer be saved", :aggregate_failures do
      lot_in(own)
      first_made = withdrawn_finish
      select_all

      expect(named_by_refusal).to eq(first_made)
      later_made = unknown_condition
      expect(named_by_refusal).to eq(later_made) # the first in the table's order, not the first made
      [ first_made, later_made ].each { expect(Lot.find(it.id)).not_to be_valid }
    end

    it "takes a finish as not offered when the printing has no record of its finishes", :aggregate_failures do
      bare = create(:catalog_entry)
      lot = lot_in(own, entry: bare, finish: nil)
      select_all
      lot.update_columns(finish: "nonfoil")
      expect(refusal).to be_a(described_class::Unsaveable)

      lot.update_columns(finish: nil)
      expect(move.moved).to eq(1)
    end

    it "asks each lot's own vocabulary", :aggregate_failures, :other_collecting do
      other = create(:catalog_entry, collectible_type: "other")
      lot = lot_in(own, entry: other, finish: nil, condition: "mint")
      select_all
      lot.update_columns(condition: "near_mint")
      expect(refusal).to be_a(described_class::Unsaveable)

      lot.update_columns(condition: "mint")
      expect(move.moved).to eq(1)
    end
  end

  describe "the cap of 9,999 copies" do
    it "refuses past 9,999, counting the destination's lot", :aggregate_failures do
      lot = lot_in(own, quantity: 2)
      lot_in(shared, quantity: 9_998, location: shelf)
      select_all

      error = refusal
      expect(error).to have_attributes(class: Lot::CapExceeded, lot:)
      expect(error.lot.association(:entry)).to be_loaded
      expect(error.lot.entry.association(:set)).to be_loaded
      lot.update!(quantity: 1)
      expect(move.moved).to eq(1)
    end

    it "refuses past 9,999, counting selected lots that merge, naming the first in the table's order", :aggregate_failures do
      first_made, table_first = [ "Zap", "Abrade" ].map do |name|
        entry = named(name)
        lot_in(own, entry:, quantity: 5_000, location: place_of(own))
      end
      [ first_made, table_first ].each { lot_in(own, entry: it.entry, quantity: 5_000, location: place_of(own)) }
      select_all

      expect(refusal).to have_attributes(class: Lot::CapExceeded, lot: table_first)
    end
  end

  it "is refused for a departed member or a stale stamp", :aggregate_failures do
    lot_in(own)
    select_all
    stamp = Household::Crossing.stamp(shared)
    expect(refusal(stamp: "0" * 64)).to be_a(Household::Crossing::Refused)

    expect(Household::Leaving.new(user: member).leave!).to eq(:left)
    expect(refusal(stamp:)).to be_a(Household::Crossing::Refused)
  end

  describe "when the source delete fails" do
    def forbid_deletes_of(account)
      ActiveRecord::Base.lease_connection.execute(
        "CREATE TEMP TRIGGER keep_lots BEFORE DELETE ON lots WHEN OLD.account_id = #{account.id.to_i} BEGIN SELECT RAISE(ABORT, 'no'); END")
    end

    after { ActiveRecord::Base.lease_connection.execute("DROP TRIGGER IF EXISTS keep_lots") }

    it "rolls both collections back when the source delete fails", :aggregate_failures do
      lot_in(own, quantity: 2)
      lot_in(own, finish: "foil")
      lot_in(shared, quantity: 3, location: shelf)
      select_all
      forbid_deletes_of(own)
      before = state

      writes = write_statements_to("lots") { expect { move }.to raise_error(ActiveRecord::StatementInvalid) }

      expect(writes.map { it[/\A\s*(\w+)/, 1] }).to eq(%w[INSERT UPDATE DELETE])
      expect(state).to eq(before)
    end
  end

  it "ignores the other accounts' lot ids among the marks", :aggregate_failures do
    mine = lot_in(own, quantity: 2)
    theirs = lot_in(create(:user).account)
    there = lot_in(shared, finish: "foil", quantity: 4)
    selection = BulkSelection.for(session, own)
    [ mine, theirs, there ].each { selection.marks.create!(lot_id: it.id, account_id: own.id) }

    expect(move.moved).to eq(2)
    expect([ theirs, there ].map { it.reload.attributes.values_at("account_id", "quantity") })
      .to eq([ [ theirs.account_id, 1 ], [ shared.id, 4 ] ])
  end
end
