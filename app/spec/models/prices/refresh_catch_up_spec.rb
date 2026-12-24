require "rails_helper"

# A refresh catching history up with the current prices (spec 119 decision 5), over the widget sources: which printings
# it walks, when in the run, and in what transactions. The rule for one key is in `history_catch_up_spec.rb`.
RSpec.describe Prices::Refresh, type: :model do
  def refresh(job_id: "job-1", **) = described_class.new("fake_source", job_id:, **)
  def last_run = PriceRefreshRun.order(:id).last
  def day = PriceRefreshHelpers::DAY
  def gold = Prices::Sources::Series.new(finish: "gold", currency: "USD", kind: "market")
  def owned(entry) = entry.tap { create(:lot, entry: it) }
  def history = PriceChange.order(:catalog_entry_id, :price_series_id, :recorded_on).pluck(:catalog_entry_id, :price_series_id, :recorded_on, :cents)
  def history_of(entry) = PriceChange.where(catalog_entry_id: entry.id).order(:recorded_on).pluck(:recorded_on, :cents)
  def seeded(key, cents = 100) = widget_entry(key).tap { seed_price(it, cents) }
  def seed_candidates(count) = Array.new(count) { |index| seeded("keep-#{index}") }
  def keep_quotes(count) = Array.new(count) { |index| widget_quote("keep-#{index}", 100) }
  # The file of `days` after the first, with a version of its own.
  def use_file(records, days) = use_widget_sources(records:, version: "v#{days}", reported_on: day + days)

  # A current price with no history row, as a run at a level that didn't cover the printing left it.
  def seed_current(entry_id, cents, series: PriceRefreshHelpers::PLAIN)
    CurrentPrice.insert_all!([ { catalog_entry_id: entry_id, price_source_id: price_source_row.id, price_series_id: series_row(series).id, cents:,
                                 reported_on: day - 1, changed_on: day - 1 } ])
  end

  def unrecorded(key, cents = 100) = widget_entry(key).tap { seed_current(it.id, cents) }

  def counting_memory
    Struct.new(:calls) do
      def resident_bytes
        self.calls += 1
        100
      end
    end.new(0)
  end

  it "gives a newly owned printing its first row, dated the file", :aggregate_failures, price_history: :tracked do
    entry = widget_entry("w-1")
    records = [ widget_quote("w-1", 100) ]
    use_file(records, 0)
    refresh.call
    create(:lot, entry:)
    use_file(records, 1)

    second = refresh.call

    expect(history_of(entry)).to eq([ [ day + 1, 100 ] ])
    expect(second).to have_attributes(status: "finished", unchanged: 1, history_rows: 1)

    use_file(records, 2)
    third = refresh.call

    expect(history_of(entry)).to eq([ [ day + 1, 100 ] ])
    expect(third).to have_attributes(status: "finished", history_rows: 0)
  end

  it "gives a printing owned again its row only if the price moved, and a blank one if it went away", :aggregate_failures, price_history: :tracked do
    seed_candidates(20)
    moved, same, gone = %w[moved same gone].map { seeded(it) } # their rows are from when they were owned before
    records = keep_quotes(20) + [ widget_quote("moved", 150), widget_quote("same", 100) ]
    use_file(records, 0)
    refresh.call
    expect([ moved, same, gone ].map { history_of(it) }).to all(eq([ [ day - 1, 100 ] ])) # nobody's, so nothing recorded

    [ moved, same, gone ].each { owned(it) }
    use_file(records, 1)
    run = refresh.call

    expect(history_of(moved)).to eq([ [ day - 1, 100 ], [ day + 1, 150 ] ])
    expect(history_of(same)).to eq([ [ day - 1, 100 ] ])
    expect(history_of(gone)).to eq([ [ day - 1, 100 ], [ day + 1, nil ] ])
    expect(run).to have_attributes(status: "finished", history_rows: 2)
  end

  it "writes nothing extra at full where history agrees", :aggregate_failures, price_history: :full do
    seed_candidates(3)
    went = widget_entry("went")
    PriceChange.insert_all!([ { catalog_entry_id: went.id, price_source_id: price_source_row.id, price_series_id: series_row.id, recorded_on: day - 1, cents: nil } ])
    use_file(keep_quotes(3), 0)
    before = history

    run = refresh.call

    expect(history).to eq(before)
    expect(run).to have_attributes(status: "finished", unchanged: 3, history_rows: 0)
  end

  [ [ "off", "full", [ [ 1, 100 ] ], [ [ 1, 200 ] ], 2 ],
    [ "off", "tracked", [ [ 1, 100 ] ], [], 1 ],
    [ "tracked", "full", [ [ 0, 100 ] ], [ [ 1, 200 ] ], 1 ] ].each do |from, to, mine_rows, other_rows, count|
    it "catches up on a level raised from #{from} to #{to}, and writes no row dated earlier", :aggregate_failures, price_history: from.to_sym do
      mine = owned(widget_entry("mine"))
      other = widget_entry("other")
      records = [ widget_quote("mine", 100), widget_quote("other", 200) ]
      use_file(records, 0)
      refresh.call
      change_price_history(to)
      use_file(records, 1)

      run = refresh.call

      expect(history_of(mine)).to eq(mine_rows.map { |days, cents| [ day + days, cents ] })
      expect(history_of(other)).to eq(other_rows.map { |days, cents| [ day + days, cents ] })
      expect(run).to have_attributes(status: "finished", unchanged: 2, history_rows: count)
    end
  end

  it "writes nothing while the day's file is already applied, and the next file's run does", :aggregate_failures, price_history: :off do
    entry = widget_entry("w-1")
    records = [ widget_quote("w-1", 100) ]
    use_file(records, 0)
    refresh.call
    change_price_history(:full)

    again = refresh.call

    expect(again).to have_attributes(status: "skipped", error: "v0 already applied", history_rows: nil)
    expect(history).to be_empty

    use_file(records, 1)
    refresh.call

    expect(history_of(entry)).to eq([ [ day + 1, 100 ] ])
  end

  %w[tracked full].each do |level|
    it "leaves a language not read, a printing the primary lacks and an undeclared series alone at #{level}", price_history: level.to_sym do
      read = owned(unrecorded("w-1"))
      retired = owned(widget_entry("retired", retired_at: 1.day.ago).tap { seed_current(it.id, 70) })
      owned(unrecorded("ja-1").tap { it.update!(language: "ja") })
      seed_current(9_999_999, 100)
      seed_current(read.id, 5, series: gold)
      use_file([ widget_quote("w-1", 100), widget_quote("retired", 70) ], 0)

      refresh.call

      expect(history).to eq([ [ read.id, series_row.id, day, 100 ], [ retired.id, series_row.id, day, 70 ] ])
    end
  end

  it "has caught up a run that breaches the removal ceiling", :aggregate_failures, price_history: :full do
    seed_candidates(10)
    fresh = unrecorded("unrecorded")
    seeded("gone-0")
    seeded("gone-1") # 2 of 13 candidates absent: over the ceiling
    use_file(keep_quotes(10) + [ widget_quote("unrecorded", 100) ], 0)

    expect { refresh.call }.to raise_error(Prices::Refresh::GuardError, /2 of 13/)

    expect(history_of(fresh)).to eq([ [ day, 100 ] ])
    expect(last_run).to have_attributes(status: "failed", history_rows: 1)
  end

  it "writes no row when the file has no quote", :aggregate_failures, price_history: :full do
    unrecorded("w-1")
    use_file([ widget_malformed ], 0)

    expect { refresh.call }.to raise_error(Prices::Refresh::GuardError, /no valid quotes/)

    expect(history).to be_empty
    expect(last_run).to have_attributes(status: "failed", history_rows: 0)
  end

  # At tracked and full alike: nothing catches up after a cut, so each row here is one a change wrote itself.
  %w[tracked full].each do |level|
    it "writes no row beyond the quotes it wrote when the file is cut short at #{level}", :aggregate_failures, price_history: level.to_sym do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      owned(unrecorded("unquoted"))
      fresh = owned(widget_entry("w-1"))
      owned(widget_entry("w-2"))
      use_file([ widget_quote("w-1", 1), widget_quote("w-2", 2), -> { raise Zlib::GzipFile::Error, "unexpected end of file" } ], 0)

      expect { refresh.call }.to raise_error(Zlib::Error)

      expect(history).to eq([ [ fresh.id, series_row.id, day, 1 ] ])
      expect(last_run).to have_attributes(status: "failed", history_rows: 1)
    end
  end

  it "leaves one blank row for a newly covered price the file removes", :aggregate_failures, price_history: :full do
    seed_candidates(9)
    gone = unrecorded("gone") # 1 of 10 candidates: at the ceiling
    use_file(keep_quotes(9), 0)

    run = refresh.call

    expect(history_of(gone)).to eq([ [ day, nil ] ])
    expect(run).to have_attributes(status: "finished", removed: 1, history_rows: 2) # written, then replaced the same day
  end

  it "writes nothing for a card added while the file is read, and the next run does", :aggregate_failures, price_history: :tracked do
    entry = widget_entry("w-1")
    use_file([ widget_quote("w-1", 100), -> { create(:lot, entry:) } ], 0)

    first = refresh.call

    expect(history_of(entry)).to be_empty
    expect(first).to have_attributes(status: "finished", history_rows: 0, tracked_printings: 0)

    use_file([ widget_quote("w-1", 100) ], 1)
    refresh.call

    expect(history_of(entry)).to eq([ [ day + 1, 100 ] ])
  end

  it "catches up every series the source declares", :aggregate_failures, price_history: :full do
    foil = Prices::Sources::Series.new(finish: "foil", currency: "USD", kind: "market")
    series = [ PriceRefreshHelpers::PLAIN, foil ]
    entry = unrecorded("w-1")
    seed_current(entry.id, 300, series: foil)
    use_widget_sources(series:, records: [ widget_quote("w-1", 100), widget_quote("w-1", 300, series: foil) ])

    run = refresh.call

    expect(history).to contain_exactly([ entry.id, series_row.id, day, 100 ], [ entry.id, series_row(foil).id, day, 300 ])
    expect(run).to have_attributes(status: "finished", unchanged: 2, history_rows: 2)
  end

  it "finishes the catch-up of a run that failed partway, writing no row twice", :aggregate_failures, price_history: :full do
    stub_const("Prices::Refresh::BATCH_SIZE", 1)
    first, second = %w[w-1 w-2].map { unrecorded(it) }
    use_file([ widget_quote("w-1", 100), widget_quote("w-2", 100) ], 0)
    PricesRecord.lease_connection.execute("CREATE TRIGGER no_second BEFORE INSERT ON price_changes WHEN NEW.catalog_entry_id = #{second.id.to_i} BEGIN SELECT RAISE(ABORT, 'injected'); END")

    expect { refresh.call }.to raise_error(ActiveRecord::StatementInvalid, /injected/)

    expect([ history_of(first), history_of(second) ]).to eq([ [ [ day, 100 ] ], [] ])
    expect(last_run).to have_attributes(status: "failed", history_rows: 1)

    PricesRecord.lease_connection.execute("DROP TRIGGER no_second")
    retried = refresh.call

    expect([ history_of(first), history_of(second) ]).to eq([ [ [ day, 100 ] ], [ [ day, 100 ] ] ])
    expect(retried).to have_attributes(status: "finished", history_rows: 1)
  end

  it "runs the retry of a failed run at the level in force then", :aggregate_failures, price_history: :off do
    entry = unrecorded("w-1")
    use_file([ widget_quote("w-1", 100), -> { raise Zlib::GzipFile::Error, "unexpected end of file" } ], 0)
    expect { refresh.call }.to raise_error(Zlib::Error)
    failed = last_run
    change_price_history(:full)
    use_file([ widget_quote("w-1", 100) ], 0)

    retried = refresh.call

    expect([ failed, retried ].map(&:history_level)).to eq(%w[off full])
    expect(history_of(entry)).to eq([ [ day, 100 ] ])
  end

  it "fails a run whose read of the tracked set finds the primary busy, with no price written and no history figure", :aggregate_failures, price_history: :tracked do
    widget_entry("w-1")
    stub_const("Prices::TrackedPrintings::PARTS", { busy: ->(_) { raise ActiveRecord::StatementTimeout, "busy" } })
    use_file([ widget_quote("w-1", 100) ], 0)

    expect { refresh.call }.to raise_error(ActiveRecord::StatementTimeout)

    expect([ CurrentPrice.count, PriceChange.count ]).to eq([ 0, 0 ])
    expect(last_run).to have_attributes(status: "failed", history_level: "tracked", history_rows: nil, tracked_printings: nil)
  end

  # A thousand tracked ids, the size of a slice: with few, SQLite picks the primary key whatever the statement says.
  %w[tracked full].each do |level|
    it "walks the catalog by its primary key at #{level}, so a slice doesn't read the whole catalog", :aggregate_failures, price_history: level.to_sym do
      unrecorded("w-1")
      stub_const("Prices::TrackedPrintings::PARTS", { many: ->(_) { (1..1_000).to_a } })
      use_file([ widget_quote("w-1", 100) ], 0)
      walks = []
      callback = ->(*, payload) { walks << payload.slice(:sql, :binds) if payload[:sql].start_with?('SELECT "catalog_entries"."id" FROM') }

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { refresh.call }
      plans = walks.map { Catalog::Entry.lease_connection.select_rows("EXPLAIN QUERY PLAN #{it[:sql]}", "plan", it[:binds]).map(&:last) }

      expect(walks).not_to be_empty
      expect(plans).to all(contain_exactly(start_with("SEARCH catalog_entries USING INTEGER PRIMARY KEY")))
    end
  end

  %w[tracked full].each do |level|
    it "samples memory at each catch-up slice at #{level}", price_history: :off do
      stub_const("Prices::Refresh::BATCH_SIZE", 2)
      seed_candidates(5).each { owned(it) }
      off, covering = counting_memory, counting_memory
      use_file(keep_quotes(5), 0)
      refresh(memory: off).call
      change_price_history(level)
      use_file(keep_quotes(5), 1)

      refresh(memory: covering).call

      expect(covering.calls - off.calls).to eq(3) # five printings in slices of two
    end

    it "catches up in short transactions and touches the run at each slice at #{level}", :aggregate_failures, price_history: level.to_sym do # rubocop:disable RSpec/ExampleLength -- one subscribed run, one set of assertions
      stub_const("Prices::Refresh::BATCH_SIZE", 2)
      entries = Array.new(5) { |index| owned(unrecorded("w-#{index}")) }
      use_file(entries.map { widget_quote(it.external_key, 100) }, 0) # unchanged: only the catch-up writes history
      prices = PricesRecord.lease_connection
      baseline = prices.open_transactions # the example's own wrapping transaction
      stack = [] # open spans on the prices connection: each a list of its statements
      events = [] # in order: the rows of a span's history write, or :touch for a span that wrote the run row
      outside = []
      primary_inside = []
      callback = lambda do |_name, _start, _finish, _id, payload|
        sql = payload[:sql].to_s
        if payload[:connection].equal?(prices)
          if sql.start_with?("SAVEPOINT") then stack.push([])
          elsif sql.start_with?("RELEASE SAVEPOINT", "ROLLBACK TO SAVEPOINT")
            statements = stack.pop
            insert = statements.grep(/\AINSERT INTO "price_changes"/).first
            events << (insert.scan(/\),\s*\(/).size + 1) if insert
            events << :touch if statements.grep(/\AUPDATE "price_refresh_runs"/).any?
          elsif stack.any? then stack.last << sql
          else outside << sql
          end
        elsif prices.open_transactions > baseline
          primary_inside << sql
        end
      end

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { refresh.call }

      expect(events.drop_while { it == :touch }.first(6)).to eq([ 2, :touch, 2, :touch, 1, :touch ])
      expect(outside.grep(/\A\s*(INSERT|UPDATE|DELETE)/)).to all(include("price_refresh_runs"))
      expect(primary_inside).to be_empty
      expect(PriceChange.count).to eq(5)
    end
  end
end
