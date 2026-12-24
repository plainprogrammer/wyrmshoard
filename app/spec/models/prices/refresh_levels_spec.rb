require "rails_helper"

# What a refresh writes to history at each level, and what its run records about it (spec 119 decisions 3, 5, 6 and 9),
# over the widget sources. Earlier prices are seeded with their history rows, so history already agrees with them.
RSpec.describe Prices::Refresh, type: :model do
  def refresh(job_id: "job-1") = described_class.new("fake_source", job_id:)
  def last_run = PriceRefreshRun.order(:id).last
  def day = PriceRefreshHelpers::DAY
  def foil = Prices::Sources::Series.new(finish: "foil", currency: "USD", kind: "market")
  def owned(entry) = entry.tap { create(:lot, entry: it) }
  def history = PriceChange.order(:catalog_entry_id, :price_series_id, :recorded_on).pluck(:catalog_entry_id, :price_series_id, :recorded_on, :cents)
  def history_of(entry) = PriceChange.where(catalog_entry_id: entry.id).order(:price_series_id, :recorded_on).pluck(:recorded_on, :cents)
  def current_of(entry) = CurrentPrice.where(catalog_entry_id: entry.id).order(:price_series_id).pluck(:cents)
  def seeded(key, cents = 100) = widget_entry(key).tap { seed_price(it, cents) }
  def seed_candidates(count) = Array.new(count) { |index| seeded("keep-#{index}") }
  def keep_quotes(count) = Array.new(count) { |index| widget_quote("keep-#{index}", 100) }

  def statements_of
    recorder = StatementRecorder.new
    ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { yield }
    recorder.statements.map(&:sql)
  end

  # Widgets whose first source prices other languages through English, read in English and Japanese.
  def use_bilingual_widgets(records:)
    use_widget_sources(languages: %w[en ja], records:).define_singleton_method(:reference_language) { Prices::Sources::Language.new(code: "en", name: "English") }
  end

  describe "at off" do
    it "writes current prices and no history at off", :aggregate_failures, price_history: :off do
      seed_candidates(10)
      moved = seeded("moved")
      gone = seeded("gone")
      fresh = widget_entry("fresh")
      owned(moved)
      use_widget_sources(records: keep_quotes(10) + [ widget_quote("moved", 150), widget_quote("fresh", 5) ])
      before = history
      run = nil

      statements = statements_of { run = refresh.call }

      expect(run).to have_attributes(status: "finished", quotes_seen: 12, unchanged: 10, repriced: 1, added: 1, removed: 1)
      expect(run).to have_attributes(history_level: "off", history_rows: 0, tracked_printings: nil)
      expect([ current_of(moved), current_of(fresh), current_of(gone) ]).to eq([ [ 150 ], [ 5 ], [] ])
      expect(history).to eq(before)
      expect(statements.grep(/\blots\b/)).to be_empty
    end
  end

  describe "at tracked", price_history: :tracked do
    it "writes history only for owned printings at tracked, in every series", :aggregate_failures do
      mine = owned(widget_entry("mine"))
      create(:lot, entry: mine) # a second account's copy: the printing is still tracked, and written, once
      other = widget_entry("other")
      series = [ PriceRefreshHelpers::PLAIN, foil ]
      use_widget_sources(series:, records: [ widget_quote("mine", 1, series: series[0]), widget_quote("mine", 2, series: series[1]),
                                             widget_quote("other", 3, series: series[0]), widget_quote("other", 4, series: series[1]) ])

      run = refresh.call

      expect([ current_of(mine), current_of(other) ].map(&:sort)).to eq([ [ 1, 2 ], [ 3, 4 ] ])
      expect(history_of(mine)).to contain_exactly([ day, 1 ], [ day, 2 ])
      expect(history_of(other)).to be_empty
      expect(run).to have_attributes(added: 4, history_rows: 2, tracked_printings: 1)
    end

    it "writes a tracked removal's blank row, and none for an untracked one", :aggregate_failures do
      seed_candidates(20)
      mine = owned(seeded("mine-gone"))
      other = seeded("other-gone") # 2 of 22 candidates absent: under the ceiling
      use_widget_sources(records: keep_quotes(20))

      run = refresh.call

      expect(run).to have_attributes(status: "finished", removed: 2, history_rows: 1)
      expect(history_of(mine)).to eq([ [ day - 1, 100 ], [ day, nil ] ])
      expect(history_of(other)).to eq([ [ day - 1, 100 ] ])
      expect([ current_of(mine), current_of(other) ]).to eq([ [], [] ])
    end

    it "writes the history of an owned printing's twin", :aggregate_failures do
      set = create(:catalog_set)
      entry = ->(number, language) { widget_entry("#{number}-#{language}", set:, number:, language:) }
      japanese, english, alone = owned(entry.call("5", "ja")), entry.call("5", "en"), owned(entry.call("6", "ja"))
      unowned = [ entry.call("7", "ja"), entry.call("7", "en") ]
      use_bilingual_widgets(records: [ japanese, english, alone, *unowned ].map { widget_quote(it.external_key, 100) })

      run = refresh.call

      expect([ japanese, english, alone ].map { history_of(it) }).to all(eq([ [ day, 100 ] ]))
      expect(unowned.map { history_of(it) }).to all(be_empty)
      expect(run).to have_attributes(history_rows: 3, tracked_printings: 3)
    end

    it "writes history for a second part's printings and their twins", :aggregate_failures do
      set = create(:catalog_set)
      entry = ->(number, language) { widget_entry("#{number}-#{language}", set:, number:, language:) }
      japanese, english, other = entry.call("5", "ja"), entry.call("5", "en"), entry.call("6", "en")
      use_bilingual_widgets(records: [ japanese, english, other ].map { widget_quote(it.external_key, 100) })
      stub_const("Prices::TrackedPrintings::PARTS", Prices::TrackedPrintings::PARTS.merge(wished: ->(_) { [ japanese.id ] }))

      run = refresh.call

      expect([ japanese, english ].map { history_of(it) }).to all(eq([ [ day, 100 ] ]))
      expect(history_of(other)).to be_empty
      expect(run.tracked_printings).to eq(2)
    end

    it "writes no row for a printing whose last copy was removed, and keeps its old rows", :aggregate_failures do
      entry = seeded("was-mine")
      create(:lot, entry:).destroy!
      use_widget_sources(records: [ widget_quote("was-mine", 150) ])
      refresh.call
      use_widget_sources(records: [ widget_quote("was-mine", 175) ], version: "v2", reported_on: day + 1)

      run = refresh.call

      expect(current_of(entry)).to eq([ 175 ])
      expect(history_of(entry)).to eq([ [ day - 1, 100 ] ])
      expect(run).to have_attributes(status: "finished", repriced: 1, history_rows: 0, tracked_printings: 0)
    end

    it "keeps a covered removal and its blank row in one transaction", :aggregate_failures do
      seed_candidates(10)
      gone = owned(seeded("gone"))
      use_widget_sources(records: keep_quotes(10))
      PricesRecord.lease_connection.execute("CREATE TRIGGER no_blank_history BEFORE INSERT ON price_changes WHEN NEW.cents IS NULL BEGIN SELECT RAISE(ABORT, 'injected'); END")

      expect { refresh.call }.to raise_error(ActiveRecord::StatementInvalid, /injected/)

      expect(current_of(gone)).to eq([ 100 ])
      expect(history_of(gone)).to eq([ [ day - 1, 100 ] ])
    end

    it "uses one level and one tracked set for the whole run", :aggregate_failures do
      mine = owned(widget_entry("mine"))
      later = widget_entry("later")
      between = lambda do
        create(:lot, entry: later)
        change_price_history(:full)
      end
      use_widget_sources(records: [ widget_quote("mine", 1), between, widget_quote("later", 2) ])

      run = refresh.call

      expect(history_of(mine)).to eq([ [ day, 1 ] ])
      expect(history_of(later)).to be_empty
      expect(run).to have_attributes(history_level: "tracked", history_rows: 1, tracked_printings: 1)
    end
  end

  %w[off tracked].each do |level|
    it "keeps earlier rows when the level is lowered to #{level}", price_history: level.to_sym do
      seed_candidates(10)
      seeded("moved")
      seeded("gone")
      use_widget_sources(records: keep_quotes(10) + [ widget_quote("moved", 150) ])
      before = history

      refresh.call

      expect(history).to eq(before) # nothing changed, nothing deleted, and no row for a printing the level doesn't cover
    end
  end

  describe "at full", price_history: :full do
    it "reads no lot at full", :aggregate_failures do
      entry = owned(widget_entry("mine"))
      other = widget_entry("other")
      use_widget_sources(records: [ widget_quote("mine", 1), widget_quote("other", 2) ])

      statements = statements_of { refresh.call }

      expect([ history_of(entry), history_of(other) ]).to eq([ [ [ day, 1 ] ], [ [ day, 2 ] ] ])
      expect(statements.grep(/\blots\b/)).to be_empty
    end
  end

  describe "what the run records" do
    it "records the level on a finished, a skipped, a failed and an already running run", :aggregate_failures, price_history: :tracked do
      widget_entry("w-1")
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      finished = refresh.call
      change_price_history(:off)
      skipped = refresh.call
      change_price_history(:full)
      use_widget_sources(version: "v2", reported_on: Prices::Sources::IntegrityError.new("no date"))
      expect { refresh.call }.to raise_error(Prices::Sources::IntegrityError)
      failed = last_run
      PriceRefreshRun.create!(price_source: price_source_row, status: "running", job_id: "other-job", started_at: 1.minute.ago)
      change_price_history(:tracked)
      running = refresh(job_id: "job-2").call

      expect([ finished, skipped, failed, running ].map(&:status)).to eq(%w[finished skipped failed skipped])
      expect(running.error).to eq("already running")
      expect([ finished, skipped, failed, running ].map(&:history_level)).to eq(%w[tracked off full tracked])
    end

    it "leaves both figures nil on a run that reads no file", :aggregate_failures, price_history: :tracked do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      empty = refresh.call
      owned(widget_entry("w-1"))
      PriceRefreshRun.create!(price_source: price_source_row, status: "finished", source_version: "v1", languages: "en", run_on: day, started_at: 1.hour.ago)
      applied = refresh.call
      use_widget_sources(version: "v2", reported_on: day - 1)
      older = refresh.call
      use_widget_sources(version: "v3", reported_on: Prices::Sources::IntegrityError.new("no date"))
      expect { refresh.call }.to raise_error(Prices::Sources::IntegrityError)

      runs = [ empty, applied, older, last_run ]
      expect(runs.map(&:status)).to eq(%w[skipped skipped skipped failed])
      expect(runs.map { [ it.history_rows, it.tracked_printings ] }).to all(eq([ nil, nil ]))
    end

    { "off" => [ 0, nil ], "tracked" => [ 2, 2 ], "full" => [ 3, nil ] }.each do |level, (rows, tracked)|
      it "counts the changes and removals it wrote to history at #{level}, and the tracked set only at tracked", :aggregate_failures, price_history: level.to_sym do
        seed_candidates(10)
        owned(seeded("moved"))
        owned(seeded("gone"))
        widget_entry("fresh")
        use_widget_sources(records: keep_quotes(10) + [ widget_quote("moved", 150), widget_quote("fresh", 5) ])

        run = refresh.call

        expect(run).to have_attributes(status: "finished", repriced: 1, added: 1, removed: 1)
        expect(run).to have_attributes(history_level: level, history_rows: rows, tracked_printings: tracked)
      end
    end

    it "keeps the count so far on a failed run", :aggregate_failures, price_history: :full do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      %w[w-1 w-2].each { widget_entry(it) }
      use_widget_sources(records: [ widget_quote("w-1", 1), widget_quote("w-2", 2), -> { raise Zlib::GzipFile::Error, "unexpected end of file" } ])

      expect { refresh.call }.to raise_error(Zlib::Error)

      expect(last_run).to have_attributes(status: "failed", history_rows: 1) # the second printing was still pending
    end

    { "tracked" => 1, "full" => nil }.each do |level, tracked|
      it "writes history_rows 0 and tracked_printings before the first flush at #{level}", price_history: level.to_sym do
        owned(widget_entry("w-1"))
        row = nil
        peek = -> { row = PriceRefreshRun.running.sole.attributes }
        use_widget_sources(records: [ peek, widget_quote("w-1", 100) ])

        refresh.call

        expect(row).to include("history_rows" => 0, "tracked_printings" => tracked)
      end
    end

    it "carries history_rows on the progress writes", price_history: :full do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      %w[w-1 w-2].each { widget_entry(it) }
      row = nil
      peek = -> { row = PriceRefreshRun.running.sole.attributes }
      use_widget_sources(records: [ widget_quote("w-1", 1), widget_quote("w-2", 2), peek ])

      refresh.call

      expect(row["history_rows"]).to eq(1)
    end
  end
end
