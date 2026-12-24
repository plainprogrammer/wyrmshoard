require "rails_helper"

# Spec 119 decision 5: a history row wherever the source's latest one disagrees with the current price. It reads and
# writes the prices database only, so the printings here are bare ids. What the refresh asks it to walk is in
# `refresh_catch_up_spec.rb`.
RSpec.describe Prices::HistoryCatchUp, type: :model do
  def day = PriceRefreshHelpers::DAY
  def other_source = PriceSource.sync!(OtherFakePriceSource)
  def foil = Prices::Sources::Series.new(finish: "foil", currency: "USD", kind: "market")
  def keys(entry_id, source: price_source_row, series: PriceRefreshHelpers::PLAIN) = { catalog_entry_id: entry_id, price_source_id: source.id, price_series_id: series_row(series).id }

  def current(entry_id, cents, **) = CurrentPrice.insert_all!([ keys(entry_id, **).merge(cents:, reported_on: day - 1, changed_on: day - 1) ])
  def recorded(entry_id, cents, on: day - 1, **) = PriceChange.insert_all!([ keys(entry_id, **).merge(recorded_on: on, cents:) ])

  def catch_up(entry_ids, source: price_source_row, series: [ PriceRefreshHelpers::PLAIN ])
    described_class.new(source:, series_ids: series.map { series_row(it).id }, on: day).write!(entry_ids)
  end

  def rows = PriceChange.order(:catalog_entry_id, :price_source_id, :price_series_id, :recorded_on).pluck(:catalog_entry_id, :price_source_id, :price_series_id, :recorded_on, :cents)
  def written(source: price_source_row) = PriceChange.where(recorded_on: day, price_source_id: source.id).order(:catalog_entry_id).pluck(:catalog_entry_id, :cents)

  it "writes a row only where the latest row disagrees with the current price", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- the nine keys are one table
    current(1, 100) # no history
    recorded(2, 999, on: day - 5) # an older row that disagrees says nothing
    recorded(2, 100)
    current(2, 100)
    recorded(3, 150, on: day - 5) # an older row that agrees says nothing
    recorded(3, 100)
    current(3, 150)
    recorded(4, nil) # latest blank, and a price again
    current(4, 100)
    recorded(5, 100) # the price went away
    recorded(6, 100, on: day - 5)
    recorded(6, nil) # latest blank, and still no price
    recorded(8, 0)
    current(8, 0)
    recorded(9, nil)
    current(9, 0) # 0 is a price, no price is not
    earlier = rows

    count = catch_up((1..9).to_a) # 7 has neither a price nor history

    expect(count).to eq(5)
    expect(written).to eq([ [ 1, 100 ], [ 3, 150 ], [ 4, 100 ], [ 5, nil ], [ 9, 0 ] ])
    expect(rows.reject { |row| row[3] == day }).to eq(earlier)
    expect(catch_up((1..9).to_a)).to eq(0) # history agrees now
  end

  it "judges each series of a printing on its own, and leaves the printings it isn't asked about", :aggregate_failures do
    series = [ PriceRefreshHelpers::PLAIN, foil ]
    recorded(1, 100)
    current(1, 100)
    current(1, 300, series: foil)
    current(2, 100) # not asked

    expect(catch_up([ 1 ], series:)).to eq(1)
    expect(PriceChange.where(recorded_on: day).pluck(:catalog_entry_id, :price_series_id, :cents)).to eq([ [ 1, series_row(foil).id, 300 ] ])
    expect(catch_up([], series:)).to eq(0)
  end

  it "reads the run's source only", :aggregate_failures do
    current(1, 100)
    recorded(1, 100, source: other_source) # agrees, but it isn't this source's history
    current(2, 100, source: other_source) # nor is this its current price

    expect(catch_up([ 1, 2 ])).to eq(1)
    expect(written).to eq([ [ 1, 100 ] ])
  end

  it "gives a second source's price its own row", :aggregate_failures do
    current(1, 100)
    recorded(1, 100)
    current(1, 120, source: other_source)
    first = rows

    expect(catch_up([ 1 ], source: other_source)).to eq(1)
    expect(written(source: other_source)).to eq([ [ 1, 120 ] ])
    expect(rows - first).to eq([ [ 1, other_source.id, series_row.id, day, 120 ] ])
  end

  it "finds each latest row through the primary key", :aggregate_failures do
    current(1, 100)
    recorded(1, 90)
    queries = []
    callback = ->(*, payload) { queries << payload.slice(:sql, :binds) if payload[:sql].start_with?("SELECT") && payload[:sql].include?("price_changes") }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { catch_up([ 1, 2 ]) }
    query = queries.sole
    plan = PricesRecord.lease_connection.select_rows("EXPLAIN QUERY PLAN #{query[:sql]}", "plan", query[:binds]).map(&:last)

    expect(query[:binds]).to include("[1,2]") # the printings are one bound value, however many
    expect(plan.grep(/\bSCAN\b/)).to all(include("VIRTUAL TABLE")) # only the two bound lists are walked
    # the row, and the day it is of, each by the whole key prefix
    expect(plan.grep(/\ASEARCH (latest|price_changes) USING PRIMARY KEY \(catalog_entry_id=\? AND price_source_id=\? AND price_series_id=\?/).size).to eq(2)
  end
end
