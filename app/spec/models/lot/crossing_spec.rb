require "rails_helper"

# Spec 139 FR-1, FR-3: one lot's copies moved between a member's own collection and the household's.
RSpec.describe Lot::Crossing, type: :model do
  let(:household) { household_of_two }
  let(:member) { household.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def own = member.account
  def stamp = Household::Crossing.stamp(shared)

  def lot_in(account, quantity: 3, finish: "nonfoil", **attributes) = create(:lot, account:, entry:, finish:, quantity:, **attributes)

  def crossing(lot, to: "shared", **fields) = described_class.new(user: member, to:, stamp:, lot_id: lot.id.to_s, **fields)

  def move(lot, **fields) = crossing(lot, **fields).call!

  def state = Lot.order(:id).map(&:attributes)

  # The messages under Copies of a move that is refused, which must be raised on the move itself.
  def refusal(attempt)
    attempt.call!
    nil
  rescue ActiveRecord::RecordInvalid => error
    expect(error.record).to equal(attempt)
    attempt.errors[:copies]
  end

  # A number-entry line, a scanner sitting entry and a Got it's record of the own collection, all on one lot of 4 copies, of
  # which the Got it added 2 and left 1 wanted.
  def lists_of_the_source
    line = NumberEntry.add!(account: own, entry:, quantity: 1, finish: "nonfoil", line_key: NumberEntry.new_line_key).line
    scanned = Scanner::Sitting.add!(account: own, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16)).entry
    wish = create(:wish, account: own, entry:, finish: "nonfoil", quantity: 3)
    got_it = Wish::GotIt.new(session: member.sessions.create!, wish:, printing_key: nil, shown: Wish::GotIt.shown_for(wish), location: nil,
      fields: { quantity: "2", finish: "nonfoil", condition: "", price_paid: "", location_id: "" })
    got_it.save
    [ line, scanned, got_it.acquisition ]
  end

  it "moves all to no location, removing the source", :aggregate_failures do
    lot = lot_in(own, condition: "near_mint", price_paid_cents: 400, location: create(:location, account: own))

    moved = move(lot)

    expect(own.lots).to be_empty
    arrived = shared.lots.sole
    expect(arrived).to have_attributes(entry:, finish: "nonfoil", condition: "near_mint", price_paid_cents: 400, location_id: nil, quantity: 3)
    expect(arrived.id).not_to eq(lot.id)
    expect(moved).to have_attributes(count: 3, remaining: 0, lot: arrived, place: nil)
    expect(moved.lot.association(:entry)).to be_loaded
  end

  it "moves some to a place and merges into the twin there", :aggregate_failures do
    shelf = create(:location, account: shared, name: "Shelf box")
    source = lot_in(own)
    twin = lot_in(shared, quantity: 1, location: shelf)
    long_ago = 5.days.ago.change(usec: 0)
    [ source, twin ].each { it.update_columns(created_at: long_ago, updated_at: long_ago) }
    freeze_time

    moved = move(source, copies: "2", location_id: shelf.id.to_s)

    expect(moved).to have_attributes(count: 2, remaining: 1, lot: twin, place: shelf)
    expect(shared.lots.sole).to have_attributes(quantity: 3, created_at: long_ago, updated_at: Time.current)
    expect(source.reload).to have_attributes(quantity: 1, created_at: long_ago, updated_at: Time.current)
    expect(move(source).lot).to have_attributes(location_id: nil, quantity: 1, created_at: Time.current, updated_at: Time.current)
  end

  it "moves into a deck zone and leaves both decks' proxies alone", :aggregate_failures do
    own_zone = create(:deck, account: own, name: "Mine").zone("main")
    shared_zone = create(:deck, account: shared, name: "Ours").zone("main")
    create(:deck_proxy, account: own, zone: own_zone, entry:)
    create(:deck_proxy, account: shared, zone: shared_zone, entry:)
    source = lot_in(own, location: own_zone)
    proxies = Deck::Proxy.order(:id).map(&:attributes)

    moved = move(source, copies: "2", location_id: shared_zone.id.to_s)

    expect(moved.place.label).to eq("Ours › Main")
    expect(shared.lots.sole).to have_attributes(location: shared_zone, quantity: 2)
    expect(source.reload).to have_attributes(location: own_zone, quantity: 1)
    expect(Deck::Proxy.order(:id).map(&:attributes)).to eq(proxies)
  end

  it "takes a household lot back", :aggregate_failures do
    binder = create(:location, account: own, name: "Blue binder")
    source = lot_in(shared)

    moved = move(source, to: "personal", copies: "2", location_id: binder.id.to_s)

    expect(source.reload.quantity).to eq(1)
    expect(own.lots.sole).to have_attributes(location: binder, quantity: 2)
    expect(moved).to have_attributes(count: 2, remaining: 1, place: binder, to: "personal")
  end

  it "refuses copies out of range and changes neither", :aggregate_failures do
    lot = lot_in(own)
    before = state

    [ "0", "4", "", "-1", "2.5", "x" ].each do |copies|
      expect(refusal(crossing(lot, copies:))).to eq([ "Choose from 1 to 3 copies." ]), "for #{copies.inspect}"
    end
    expect(state).to eq(before)
    expect(move(lot, copies: nil).count).to eq(3)
  end

  it "refuses past the cap", :aggregate_failures do
    lot = lot_in(own)
    lot_in(shared, quantity: 9_998)
    before = state

    expect(refusal(crossing(lot, copies: "2"))).to eq([ "One lot can hold at most 9,999 copies." ])
    expect(state).to eq(before)
  end

  it "finds no place of another collection", :aggregate_failures do
    lot = lot_in(own)
    theirs = create(:location, account: own)
    foreign = create(:location, account: create(:user).account)
    deck_row = create(:deck, account: shared).location
    place = create(:location, account: shared)
    gone = create(:location, account: shared).tap(&:destroy!)
    before = state

    [ theirs.id, foreign.id, deck_row.id, gone.id, "#{place.id}abc" ].each do |id|
      expect { move(lot, location_id: id.to_s) }.to raise_error(ActiveRecord::RecordNotFound), "for #{id.inspect}"
    end
    expect(state).to eq(before)
  end

  it "finds no lot of another collection", :aggregate_failures do
    others = [ lot_in(household.first.account), lot_in(create(:user).account), lot_in(shared), lot_in(own).tap(&:destroy!) ]
    before = state

    others.each { |lot| expect { move(lot) }.to raise_error(ActiveRecord::RecordNotFound) }
    expect(state).to eq(before)
  end

  it "refuses a lot the catalog no longer offers", :aggregate_failures do
    lot = lot_in(own)
    lot.update_columns(finish: "etched")
    before = state
    expect(refusal(crossing(lot))).to eq([ "Finish isn't available for this printing" ])
    expect(state).to eq(before)

    lot.update_columns(finish: "nonfoil", condition: "worn")
    before = state
    expect(refusal(crossing(lot, copies: "1"))).to eq([ "Condition isn't a known condition" ])
    expect(state).to eq(before)
  end

  it "carries the price paid as a number and merges only with the same", :aggregate_failures do
    own.update!(currency: "USD")
    shared.update!(currency: "GBP")
    lot = lot_in(own, price_paid_cents: 400)
    dearer = lot_in(shared, quantity: 1, price_paid_cents: 500)

    moved = move(lot, copies: "1").lot

    expect(moved).to have_attributes(price_paid_cents: 400, quantity: 1)
    expect(dearer.reload.quantity).to eq(1)
    expect(move(lot, copies: "1").lot).to eq(moved)
    expect(moved.reload.quantity).to eq(2)
  end

  it "leaves the source's lists saying changed", :aggregate_failures do
    line, scanned, got_it = lists_of_the_source
    create(:wish, account: shared, entry:, finish: "nonfoil")
    lot = own.lots.sole
    wishes = Wish.order(:id).map(&:attributes)

    # Fewer remain than the Got it added (AC-5.2).
    move(lot, copies: "3")
    arrived = state
    expect { got_it.reload.undo! }.to raise_error(Wish::Acquisition::CopiesChanged)
    expect(state).to eq(arrived)

    move(lot)
    expect(line.reload).to have_attributes(lot_id: nil, undoable?: false)
    expect(scanned.reload).to have_attributes(lot_id: nil, state: :changed)
    expect(got_it.reload.lot_id).to be_nil
    expect { got_it.undo! }.to raise_error(Wish::Acquisition::CopiesChanged)
    expect(shared.lots.sole.quantity).to eq(4)
    expect(Wish.order(:id).map(&:attributes)).to eq(wishes)
  end

  it "leaves a bulk removal's Undo, which restores into the source", :aggregate_failures do
    removed = lot_in(own, quantity: 2)
    selection = BulkSelection.for(member.sessions.create!, own)
    selection.record!(shown_ids: [ removed.id ], ticked_ids: [ removed.id ], header_rendered: false, header_ticked: false)
    removal = BulkRemoval.remove!(selection)

    move(lot_in(own, quantity: 1))
    removal.undo!(sort: CollectionTable::Sort.parse(nil, nil))

    expect(own.lots.sole.quantity).to eq(2)
    expect(shared.lots.sole.quantity).to eq(1)
  end

  # Spec 139 decision 10: a row read before the write, even one the request's query cache still holds, is never judged.
  it "judges the lot as it is, not as the caller's query cache has it", :aggregate_failures do
    lot = lot_in(own)
    stamp # made outside the cache, since making the household writes and would clear it

    ActiveRecord::Base.cache do
      expect(own.lots.find(lot.id).quantity).to eq(3)
      # Written on the raw connection, which clears no query cache.
      ActiveRecord::Base.lease_connection.raw_connection.execute("UPDATE lots SET quantity = 1 WHERE id = ?", [ lot.id ])

      expect { ActiveRecord::Base.transaction { move(lot, copies: "3") } }.to raise_error(ActiveRecord::RecordInvalid) do |error|
        expect(error.record.errors[:copies]).to eq([ "Choose from 1 to 1 copies." ])
      end
      expect(ActiveRecord::Base.transaction { move(lot, copies: nil) }.count).to eq(1)
    end
  end
end
