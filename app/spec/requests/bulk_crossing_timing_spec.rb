require "rails_helper"

# Spec 140 NFR Performance, and decision 9's cap at its real size (AC-3.9): moving 5,000 lots, every one ticked one by one,
# from 300 places into one place of the other collection, a quarter of them merging, with 500 number-entry lines and 500
# sitting entries pointing at them, in under 2 seconds of server time. It commits (spec/support/backup_helpers.rb), so that
# the commit the write lock is held through is paid for. Measured, never gating (run with SCANNER_TIMING=1); the figures go
# in verification.md.
RSpec.describe "Bulk crossing timing", :backup, :committed, :timing, type: :request do
  let(:member) { household_of_two.last }
  let(:own) { member.account }
  let(:shared) { household_collection_of(member) }
  let(:entries) { Array.new(1_000) { |i| create(:mtg_printing, entry: create(:catalog_entry, name: "Card #{i}")).entry.id } }

  def row(account, entry_id, quantity:, price:, location:)
    now = Time.current
    { account_id: account.id, catalog_entry_id: entry_id, quantity:, finish: "nonfoil", price_paid_cents: price, location_id: location.id,
      lot_key: Lot.key_for("nonfoil", nil, price, location.id), created_at: now, updated_at: now }
  end

  # 5,000 lots over 300 places, each a printing and price of its own, so that none merges with another on arrival and the
  # destination gets the most rows a move can write. Returns the rows as inserted.
  def seed(account, count: 5_000, places: 300)
    locations = Array.new(places) { |i| account.locations.create!(name: "Place #{i}") }
    rows = Array.new(count) do |i|
      row(account, entries[i % entries.size], quantity: 1 + (i % 4), price: i / entries.size, location: locations[i % places])
    end
    rows.each_slice(1_000) { Lot.insert_all!(it) }
    rows
  end

  # A lot in +place+ of the household collection for every fourth of the +rows+, of the identity that lot arrives as. They
  # hold from 1 to 50 copies, so that the lots that gain copies end with many different totals.
  def seed_merge_targets(rows, place)
    targets = rows.each_slice(4).each_with_index.map do |(first, *), i|
      row(shared, first[:catalog_entry_id], quantity: 1 + (i % 50), price: first[:price_paid_cents], location: place)
    end
    targets.each_slice(1_000) { Lot.insert_all!(it) }
  end

  # 500 number-entry lines and 500 scanner sitting entries of the member, each pointing at a lot of their own.
  def point_at(lots)
    now = Time.current
    list = NumberEntry.create!(account: own, user: member)
    NumberEntry::Line.insert_all!(lots.first(500).map do |lot_id, entry_id|
      { number_entry_id: list.id, account_id: own.id, catalog_entry_id: entry_id, lot_id:, quantity: 1, finish: "nonfoil",
        line_key: SecureRandom.hex(16), created_at: now, updated_at: now }
    end)
    sitting = Scanner::Sitting.create!(account: own, user: member)
    Scanner::SittingEntry.insert_all!(lots.last(500).map do |lot_id, entry_id|
      { scanner_sitting_id: sitting.id, account_id: own.id, catalog_entry_id: entry_id, lot_id:, finish: "nonfoil",
        reading_key: SecureRandom.hex(16), created_at: now, updated_at: now }
    end)
  end

  # Every lot of the member's own collection ticked one by one in their session, as marks.
  def tick_every(lot_ids)
    selection = BulkSelection.for(Session.find_by!(user: member), own)
    selection.restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil))
    lot_ids.each_slice(1_000) do |slice|
      BulkSelection::Mark.insert_all!(slice.map { |lot_id| { bulk_selection_id: selection.id, account_id: own.id, lot_id: } })
    end
  end

  # Seeds in one transaction, so that the seeding commits once, and returns the household's place the lots go to.
  def seed_instance
    ActiveRecord::Base.transaction do
      2.times { seed(create(:user).account) }
      place = shared.locations.create!(name: "Shelf box")
      seed_merge_targets(seed(own), place)
      lots = own.lots.order(:id).pluck(:id, :catalog_entry_id)
      point_at(lots)
      sign_in_as(member)
      tick_every(lots.map(&:first))
      place
    end
  end

  # What the move page's form sends.
  def drawn_fields
    get new_collection_crossing_path
    page = Nokogiri::HTML5(response.body)
    %w[kind direction household_stamp counted].index_with { page.at_css(%(form.c-form input[name="#{it}"]))["value"] }
  end

  def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  # Runs the block and returns its time and the write lock's, in ms, and its statements. The lock's time runs from the BEGIN
  # (IMMEDIATE, which takes it) before the crossing's first statement to the end of the commit after it.
  def measure
    statements = 0
    begun = locked = released = nil
    listener = lambda do |_name, start, finish, _id, payload|
      next if payload[:cached] || payload[:name] == "SCHEMA"

      if payload[:name] == "TRANSACTION"
        begun = start if payload[:sql].start_with?("BEGIN")
        released ||= finish if locked && payload[:sql].start_with?("COMMIT")
      else
        statements += 1
        locked ||= begun if payload[:sql].start_with?('UPDATE "accounts" SET id = id')
      end
    end
    started = clock
    ActiveSupport::Notifications.subscribed(listener, "sql.active_record", monotonic: true) { yield }
    [ ((clock - started) * 1000).round, ((released - locked) * 1000).round, statements ]
  end

  it "moves 5,000 ticked lots in under 2 s", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a measured scenario: seed, move, count
    place = seed_instance
    fields = drawn_fields
    before = [ own.lots.count, own.lots.sum(:quantity) + shared.lots.sum(:quantity), shared.lots.count ]

    elapsed, lock, statements = measure { post collection_crossing_path, params: { **fields, move: { location_id: place.id } } }

    after = [ own.lots.count, shared.lots.sum(:quantity), shared.lots.count ]
    RSpec.configuration.reporter.message format("cross %d lots (%d merging) -> %d lots, %d copies kept, request %d ms, write lock %d ms, %d statements",
      before.first, before.last, after.last, after[1], elapsed, lock, statements)
    expect(response).to have_http_status(:see_other)
    expect(before).to match([ 5_000, anything, 1_250 ])
    expect(after).to eq([ 0, before[1], 5_000 ]) # no copy lost: 1,250 merged, 3,750 new
    expect(shared.lots.where.not(location_id: place.id)).to be_empty
    expect(NumberEntry::Line.where(lot_id: nil).count).to eq(500)
    expect(Scanner::SittingEntry.where(lot_id: nil).count).to eq(500)
    expect(BulkSelection::Mark.count).to eq(0)
    expect(elapsed).to be < 2_000
  end
end
