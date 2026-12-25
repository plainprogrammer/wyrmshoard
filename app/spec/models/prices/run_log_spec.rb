require "rails_helper"

# Spec 132 Stories 1, 3 and 4 (AC-1.8, AC-3.1 to AC-3.4, AC-4.1, AC-4.2): the runs one page of the log holds and the
# days it says had none.
RSpec.describe Prices::RunLog, type: :model do
  def registered = @registered ||= PriceSource.sync!(MTG::Scryfall::PriceQuotes)

  def run_at(time, on: registered, **attributes)
    PriceRefreshRun.create!(price_source: on, status: "finished", started_at: time, finished_at: time, **attributes)
  end

  def december(day, hour = 10, minute = 0) = Time.utc(2026, 12, day, hour, minute)

  def dates(first, last) = Date.new(2026, 12, first)..Date.new(2026, 12, last)

  # `count` runs a day apart, the oldest first, so the order opened and the order of days agree.
  def daily_runs(count, from: Time.utc(2026, 11, 10, 10))
    Array.new(count) { run_at(from + it.days) }
  end

  describe ".missed_days" do
    it "gives the dates strictly between two days", :aggregate_failures do
      expect(described_class.missed_days(Date.new(2026, 12, 20), Date.new(2026, 12, 17))).to eq(dates(18, 19))
      expect(described_class.missed_days(Date.new(2026, 12, 18), Date.new(2026, 12, 17))).to be_nil
    end
  end

  it "lists the registered source's runs newest first", :aggregate_failures do
    other = PriceSource.create!(key: "gone", name: "Gone", attribution: "As reported.", hosted_paid_allowed: false)
    runs = daily_runs(3)
    run_at(december(1), on: other)
    log = described_class.new

    expect(log.source).to eq(registered)
    expect(log.entries.map(&:run)).to eq(runs.reverse)
    expect(log.total).to eq(3)
    expect(log.collectible_type).to eq("mtg")
  end

  it "is empty with no run and with no registered source", :aggregate_failures do
    empty = [ nil, nil, 0, [] ]
    read = ->(log) { [ log.source, log.collectible_type, log.total, log.entries ] }
    expect(read.call(described_class.new)).to eq(empty)

    daily_runs(2)
    unregister_price_source

    expect(read.call(described_class.new)).to eq(empty)
  end

  it "pages 30 runs and clamps a bad page", :aggregate_failures do
    runs = daily_runs(31)

    expect(described_class.new.entries.map(&:run)).to eq(runs.last(30).reverse)
    expect(described_class.new(page: "2").entries.map(&:run)).to eq(runs.first(1))
    expect(described_class.new(page: "9").pagination.page).to eq(2)
    expect(described_class.new(page: "abc").pagination.page).to eq(1)
  end

  # The zone is ahead of UTC, where the local dates of these two would be 18 and 20 December.
  it "counts days by the UTC date a run started", :aggregate_failures do
    Time.use_zone("Pacific/Auckland") do
      run_at(december(17, 23, 30), run_on: nil)
      run_at(december(20, 0, 10), run_on: Date.new(2027, 3, 1))

      expect(described_class.new(now: december(20, 12)).entries.map(&:missed_below)).to eq([ dates(18, 19), nil ])
    end
  end

  it "states no missed day for consecutive days, several runs on one day or a clock moved back", :aggregate_failures do
    [ december(17), december(18, 0, 5), december(18, 23, 55), december(16) ].each { run_at(it) }
    entries = described_class.new(now: december(17)).entries

    expect(entries.size).to eq(4)
    expect(entries.flat_map { [ it.missed_above, it.missed_below ] }).to all(be_nil)
  end

  it "states the days from the newest run to yesterday, never today", :aggregate_failures do
    Time.use_zone("Pacific/Auckland") do
      now = Time.zone.parse("2026-12-25 23:00 UTC")
      above = -> { described_class.new(now:).entries.first.missed_above }

      run_at(december(22))
      expect(above.call).to eq(dates(23, 24))
      run_at(december(24))
      expect(above.call).to be_nil
      run_at(december(25))
      expect(above.call).to be_nil
    end
  end

  it "states nothing above a later page's first run", :aggregate_failures do
    stub_const("Prices::RunLog::PER_PAGE", 1)
    run_at(december(20))
    run_at(december(21))
    second = described_class.new(page: "2", now: december(25)).entries

    expect(second.size).to eq(1)
    expect(second.first.missed_above).to be_nil
  end

  it "states the days between a page's last run and the next page's first, once", :aggregate_failures do
    run_at(Time.utc(2026, 11, 1, 10))
    daily_runs(30)
    first = described_class.new.entries
    second = described_class.new(page: "2").entries

    expect(first.last.missed_below).to eq(Date.new(2026, 11, 2)..Date.new(2026, 11, 9))
    expect(first[0...-1].map(&:missed_below)).to all(be_nil)
    expect(second.map { [ it.missed_above, it.missed_below ] }).to eq([ [ nil, nil ] ])
  end

  describe "its work" do
    def insert_runs(count)
      rows = Array.new(count) do
        { price_source_id: registered.id, status: "finished", started_at: Time.utc(2026, 1, 1, 10) + it.days }
      end
      PriceRefreshRun.insert_all(rows)
    end

    # The run records a block loads, as `instantiation.active_record` counts them.
    def runs_loaded(&block)
      loads = []
      count = ->(event) { loads << event.payload[:record_count] if event.payload[:class_name] == "PriceRefreshRun" }
      ActiveSupport::Notifications.subscribed(count, "instantiation.active_record", &block)
      loads.sum
    end

    def read(log) = [ log.source, log.total, log.entries ]

    it "reads at most three statements and 31 rows", :aggregate_failures do
      insert_runs(200)
      log = described_class.new
      statements = writes = nil
      loaded = runs_loaded { writes = write_statements_to("price_refresh_runs") { statements = count_queries { read(log) } } }

      expect(statements).to eq(3)
      expect(loaded).to eq(31)
      expect(writes).to be_empty
      expect(count_queries { read(log) }).to eq(0)
    end
  end
end
