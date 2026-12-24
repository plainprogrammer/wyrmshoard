require "rails_helper"

# What a run records about its cost (spec 111), over the widget sources.
RSpec.describe Prices::Refresh, price_history: :full, type: :model do
  # A memory report that answers the figures in turn and repeats the last one.
  def series_memory(*figures)
    Struct.new(:figures, :calls) do
      def resident_bytes
        self.calls += 1
        figures.size > 1 ? figures.shift : figures.first
      end
    end.new(figures, 0)
  end

  def refresh(memory: series_memory(100)) = described_class.new("fake_source", job_id: "job-1", memory:)
  def last_run = PriceRefreshRun.order(:id).last
  def file_and_apply = %i[download_seconds processing_seconds file_bytes lines_read printings_matched removal_candidates start_memory_bytes peak_memory_bytes]
  def seed_candidates(count) = Array.new(count) { |index| widget_entry("keep-#{index}").tap { seed_price(it, 100) } }
  def keep_quotes(count) = Array.new(count) { |index| widget_quote("keep-#{index}", 100) }
  def sizes = %i[database_bytes page_size wal_bytes free_pages current_price_rows price_change_rows]
  def sizes_of(run) = run.attributes.values_at(*sizes.map(&:to_s))

  # A catalog source that writes the file it downloads. Call it after `use_widget_sources`.
  def write_widget_files(bytes: 123)
    stub_const("WidgetCatalog", Class.new(FakeCatalogSource) do
      define_method(:initialize) { |*| super(version: "v1", languages: [ "en" ]) }
      define_method(:download) do |version, dir:|
        dir.mkpath
        dir.join("#{version}.fake").tap { File.binwrite(it, "x" * bytes) }
      end
    end)
  end

  around do |example|
    example.run
  ensure
    FileUtils.rm_rf(Rails.configuration.x.catalog_download_dir)
  end

  describe "the file and the apply" do
    it "records the durations and the downloaded file's size (AC-1.1)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      write_widget_files(bytes: 123)
      widget_entry("w-1")

      run = refresh.call

      expect(run.download_seconds).to be >= 0
      expect(run.processing_seconds).to be > 0
      expect(run.file_bytes).to eq(123)
    end

    it "counts each matched printing once across series and batches (AC-1.2)", :aggregate_failures do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      foil = Prices::Sources::Series.new(finish: "foil", currency: "USD", kind: "market")
      records = [ widget_quote("w-1", 1), widget_quote("w-1", 2, series: foil), widget_quote("w-2", 3), widget_quote("w-2", 4, series: foil),
                  widget_quote("ghost", 5), widget_quote("w-1", 6), widget_malformed("w-3") ]
      use_widget_sources(series: [ PriceRefreshHelpers::PLAIN, foil ], records:)
      %w[w-1 w-2 w-3].each { widget_entry(it) }

      run = refresh.call

      expect(run).to have_attributes(printings_matched: 2, unknown_printings: 1)
    end

    it "takes the source's line count, and nothing from a source without one (AC-1.4)", :aggregate_failures do
      widget_entry("w-1")
      allow(Rails.logger).to receive(:warn)
      records = [ widget_quote("w-1", 100) ]
      use_widget_sources(records:, version: "v1").define_method(:lines_read) { 7 }
      counted = refresh.call
      use_widget_sources(records:, version: "v2")
      silent = refresh.call
      use_widget_sources(records:, version: "v3").define_method(:lines_read) { nil }
      unknowing = refresh.call

      expect([ counted, silent, unknowing ].map(&:status).uniq).to eq([ "finished" ])
      expect([ counted, silent, unknowing ].map(&:lines_read)).to eq([ 7, nil, nil ])
      expect(Rails.logger).not_to have_received(:warn)
    end

    { "raises" => -> { raise IOError, "gone" }, "answers a String" => -> { "7" }, "answers a negative number" => -> { -1 } }.each do |behaviour, answer|
      it "records nil and warns once for a line count that #{behaviour}, ending the run as it would have (AC-1.4)", :aggregate_failures do
        stub_const("Prices::Refresh::BATCH_SIZE", 1)
        use_widget_sources(records: [ widget_quote("w-1", 1), widget_quote("w-2", 2) ]).define_method(:lines_read) { answer.call }
        %w[w-1 w-2].each { widget_entry(it) }
        allow(Rails.logger).to receive(:warn)

        run = refresh.call

        expect(run).to have_attributes(status: "finished", lines_read: nil, quotes_seen: 2, added: 2)
        expect(Rails.logger).to have_received(:warn).with(/\Aprices\.refresh could not measure lines_read: /).once
      end
    end
  end

  describe "the removal candidates" do
    it "records the candidates only (AC-1.5)", :aggregate_failures do
      seed_candidates(10)
      seed_price(widget_entry("ja-1", language: "ja"), 100)
      seed_price(widget_entry("legacy"), 100, series: Prices::Sources::Series.new(finish: "gold", currency: "USD", kind: "market"))
      CurrentPrice.insert_all!([ { catalog_entry_id: 9_999_999, price_source_id: price_source_row.id, price_series_id: series_row.id, cents: 5,
                                   reported_on: PriceRefreshHelpers::DAY - 1, changed_on: PriceRefreshHelpers::DAY - 1 } ])
      use_widget_sources(records: keep_quotes(9))

      run = refresh.call

      expect(run).to have_attributes(status: "finished", removed: 1, removal_candidates: 10)
    end

    it "records the candidates when nothing is absent (AC-1.5)", :aggregate_failures do
      seed_candidates(10)
      use_widget_sources(records: keep_quotes(10))

      run = refresh.call

      expect(run).to have_attributes(status: "finished", removed: 0, removal_candidates: 10)
    end

    it "records the candidates on a ceiling breach (AC-1.5)", :aggregate_failures do
      seed_candidates(10)
      use_widget_sources(records: keep_quotes(8))

      expect { refresh.call }.to raise_error(Prices::Refresh::GuardError)

      expect(last_run).to have_attributes(status: "failed", removal_candidates: 10, lines_read: nil)
      expect(last_run.processing_seconds).to be > 0
    end

    it "has no candidates for a file with no quote (AC-1.5)", :aggregate_failures do
      seed_candidates(1)
      use_widget_sources(records: [ widget_malformed ])

      expect { refresh.call }.to raise_error(Prices::Refresh::GuardError, /no valid quotes/)

      expect(last_run).to have_attributes(removal_candidates: nil, printings_matched: 0)
    end
  end

  describe "a run that doesn't get to apply" do
    it "records nothing of the file or the apply for a run skipped or failed before the download (AC-1.6)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ]).define_method(:lines_read) { 7 }
      empty = refresh.call
      widget_entry("w-1")
      PriceRefreshRun.create!(price_source: price_source_row, status: "finished", source_version: "v1", languages: "en",
        run_on: PriceRefreshHelpers::DAY, started_at: 1.hour.ago)
      applied = refresh.call
      stub_const("WidgetCatalog", Class.new(FakeCatalogSource) { def current_version(languages:) = raise(IOError, "no index") })
      expect { refresh.call }.to raise_error(IOError)

      expect([ empty, applied, last_run ].map(&:status)).to eq(%w[skipped skipped failed])
      [ empty, applied, last_run ].each { |run| expect(run.attributes.values_at(*file_and_apply.map(&:to_s))).to all(be_nil) }
    end

    it "records the download of an older file and no more (AC-1.6)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      write_widget_files(bytes: 123)
      widget_entry("w-1")
      PriceRefreshRun.create!(price_source: price_source_row, status: "finished", source_version: "other", languages: "en",
        run_on: PriceRefreshHelpers::DAY + 1, started_at: 1.hour.ago)

      run = refresh.call

      expect(run).to have_attributes(status: "skipped", file_bytes: 123)
      expect(run.download_seconds).to be >= 0
      expect(run.attributes.values_at(*(file_and_apply - %i[download_seconds file_bytes]).map(&:to_s))).to all(be_nil)
    end

    it "records the time of a download that raises (AC-1.7)", :aggregate_failures do
      use_widget_sources
      stub_const("WidgetCatalog", Class.new(FakeCatalogSource) { def download(_version, dir:) = raise(IOError, "cut off") })
      widget_entry("w-1")

      expect { refresh.call }.to raise_error(IOError)

      expect(last_run).to have_attributes(status: "failed", file_bytes: nil, processing_seconds: nil)
      expect(last_run.download_seconds).to be >= 0
    end
  end

  describe "what stays on the row" do
    it "records what was measured when the file is cut short (AC-1.7)", :aggregate_failures do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      lines = 3
      records = [ widget_quote("w-1", 1), widget_quote("w-2", 2), -> { lines = 9 }, -> { raise Zlib::GzipFile::Error, "unexpected end of file" } ]
      use_widget_sources(records:).define_method(:lines_read) { lines }
      write_widget_files(bytes: 123)
      %w[w-1 w-2].each { widget_entry(it) }

      expect { refresh(memory: series_memory(100, 200)).call }.to raise_error(Zlib::Error)

      expect(last_run).to have_attributes(status: "failed", lines_read: 9, file_bytes: 123, printings_matched: 1,
        start_memory_bytes: 100, peak_memory_bytes: 200)
      expect(last_run.download_seconds).to be >= 0
      expect(last_run.processing_seconds).to be > 0
    end

    it "has the download on the row before the first batch (AC-1.8)", :aggregate_failures do
      row = nil
      peek = -> { row = PriceRefreshRun.running.sole.attributes }
      use_widget_sources(records: [ peek, widget_quote("w-1", 100) ])
      write_widget_files(bytes: 123)
      widget_entry("w-1")

      refresh.call

      expect(row["download_seconds"]).to be >= 0
      expect(row["file_bytes"]).to eq(123)
    end

    it "keeps the measurements of the last progress write on an interrupted run (AC-1.8)" do
      stub_const("Prices::Refresh::BATCH_SIZE", 1)
      row = nil
      peek = -> { row = PriceRefreshRun.running.sole.attributes }
      use_widget_sources(records: [ widget_quote("w-1", 1), widget_quote("w-2", 2), peek ]).define_method(:lines_read) { 7 }
      %w[w-1 w-2].each { widget_entry(it) }

      refresh.call

      expect(row).to include("lines_read" => 7, "printings_matched" => 1, "start_memory_bytes" => 100, "peak_memory_bytes" => 100)
    end

    it "carries the candidates on the removal walk's progress writes (AC-1.8)" do
      seed_candidates(11)
      use_widget_sources(records: keep_quotes(10))
      writes = []
      callback = ->(*, payload) { writes << payload[:sql] if payload[:sql].to_s.start_with?('UPDATE "price_refresh_runs"') }

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { refresh.call }

      expect(writes.select { it.include?('"removal_candidates"') && !it.include?('"status"') }).not_to be_empty
    end

    it "adds no write of the run row (FR-1)", :aggregate_failures, price_history: :off do
      stub_const("Prices::Refresh::BATCH_SIZE", 2)
      seed_candidates(11)
      use_widget_sources(records: keep_quotes(10))
      writes = []
      callback = ->(*, payload) { writes << payload[:sql] if payload[:sql].to_s.start_with?('UPDATE "price_refresh_runs"') }

      run = ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { refresh.call }

      expect(run).to have_attributes(status: "finished", removed: 1)
      expect(writes.size).to eq(21) # 5 flushes, 6 slices in each of the two walks, the file record, the date, the history figures and the close
    end
  end

  describe "the database's size" do
    def applied_run(version) = PriceRefreshRun.create!(price_source: price_source_row, status: "finished", source_version: version,
      languages: "en", run_on: PriceRefreshHelpers::DAY, started_at: 1.hour.ago)

    it "records the sizes after the run's writes (AC-2.1)", :aggregate_failures do
      seed_candidates(10)
      seed_price(widget_entry("moved"), 100)
      seed_price(widget_entry("gone"), 100)
      use_widget_sources(records: keep_quotes(10) + [ widget_quote("moved", 150) ])

      run = refresh.call

      expect(run).to have_attributes(status: "finished", repriced: 1, removed: 1)
      expect(sizes_of(run)).to all(be_a(Integer))
      expect(run).to have_attributes(current_price_rows: CurrentPrice.count, price_change_rows: PriceChange.count,
        page_size: PricesRecord.lease_connection.select_value("PRAGMA page_size"))
      expect([ CurrentPrice.count, PriceChange.count ]).to eq([ 11, 14 ]) # one removed; one repriced and one blank row added
      expect(run.database_bytes).to be_positive
      expect(run.database_bytes % run.page_size).to eq(0)
    end

    it "records the sizes of a skipped run and a failed one (AC-2.2)", :aggregate_failures do
      use_widget_sources
      empty = refresh.call
      seed_candidates(10)
      applied_run("v1")
      applied = refresh.call
      use_widget_sources(version: "v2", reported_on: PriceRefreshHelpers::DAY - 5)
      older = refresh.call
      use_widget_sources(version: "v3", records: keep_quotes(8))
      expect { refresh.call }.to raise_error(Prices::Refresh::GuardError)

      expect([ empty, applied, older, last_run ].map(&:status)).to eq(%w[skipped skipped skipped failed])
      [ empty, applied, older, last_run ].each { |run| expect(sizes_of(run)).to all(be_a(Integer)) }
    end

    it "leaves a run skipped as already running, and one closed as interrupted, without them (AC-2.3)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      widget_entry("w-1")
      other = PriceRefreshRun.create!(price_source: price_source_row, status: "running", job_id: "other-job", started_at: 1.minute.ago)

      skipped = refresh.call
      other.update_columns(updated_at: 1.hour.ago) # now left behind, so the next run closes it
      refresh.call

      expect(skipped).to have_attributes(status: "skipped", error: "already running")
      expect(other.reload).to have_attributes(status: "failed", error: "interrupted")
      expect([ skipped, other ].flat_map { sizes_of(it) }).to all(be_nil)
    end

    it "leaves the status, counts and original error as they were when a size can't be read (AC-2.4)", :aggregate_failures do
      allow(Prices::DatabaseSize).to receive(:read).and_raise(ActiveRecord::StatementInvalid, "database is locked")
      allow(Rails.logger).to receive(:warn)
      seed_candidates(10)
      use_widget_sources(records: keep_quotes(10))
      finished = refresh.call
      skipped = refresh.call
      use_widget_sources(version: "v2", records: keep_quotes(8))
      expect { refresh.call }.to raise_error(Prices::Refresh::GuardError, /2 of 10/)

      expect(finished).to have_attributes(status: "finished", quotes_seen: 10, unchanged: 10, error: nil)
      expect(skipped).to have_attributes(status: "skipped", error: "v1 already applied")
      expect(last_run).to have_attributes(status: "failed", removals_withheld: 2, error: a_string_starting_with("Prices::Refresh::GuardError: 2 of 10"))
      [ finished, skipped, last_run ].each { |run| expect(sizes_of(run)).to all(be_nil) }
      expect(Rails.logger).to have_received(:warn).with(/\Aprices\.refresh could not measure database_size: /).exactly(3).times
    end

    it "reads the sizes outside any price transaction and off the primary (AC-2.5)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one subscribed run, one set of assertions
      seed_candidates(10)
      use_widget_sources(records: keep_quotes(10))
      # Exactly these: Rails runs other PRAGMAs of its own inside a batch when the schema cache is cold.
      size_read = /\A(PRAGMA (page_size|page_count|freelist_count|database_list)|SELECT COUNT\(\*\) FROM "(current_prices|price_changes)")\z/
      prices = PricesRecord.lease_connection
      depth = 0 # open savepoint spans on the prices connection (spec 089 AC-4.4's method)
      outside = []
      inside = []
      elsewhere = []
      callback = lambda do |_name, _start, _finish, _id, payload|
        sql = payload[:sql].to_s
        next elsewhere << sql unless payload[:connection].equal?(prices)

        if sql.start_with?("SAVEPOINT") then depth += 1
        elsif sql.start_with?("RELEASE SAVEPOINT", "ROLLBACK TO SAVEPOINT") then depth -= 1
        else (depth.zero? ? outside : inside) << sql
        end
      end

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { refresh.call }

      expect(outside.grep(size_read).uniq.size).to eq(6)
      expect(inside.grep(size_read)).to be_empty
      expect(elsewhere.grep(size_read)).to be_empty
    end
  end

  describe "memory" do
    { "the start" => [ 1, 900 ], "a flush" => [ 3, 100 ], "a removal slice" => [ 5, 100 ] }.each do |place, (position, start)|
      it "takes the start and the largest memory sample, here the one at #{place} (AC-3.1)", :aggregate_failures, price_history: :off do
        stub_const("Prices::Refresh::BATCH_SIZE", 1)
        seed_candidates(2)
        use_widget_sources(records: keep_quotes(2))
        memory = series_memory(*Array.new(position - 1, 100), 900, 100)

        run = refresh(memory:).call

        expect(run).to have_attributes(status: "finished", start_memory_bytes: start, peak_memory_bytes: 900)
        expect(memory.calls).to eq(6) # the start, two flushes, two walk slices and the end
      end
    end

    it "has no memory figure, and no warning, on a system without one (AC-3.2)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      widget_entry("w-1")
      allow(Rails.logger).to receive(:warn)

      run = refresh(memory: Prices::ProcessMemory.new(path: "/no/such/status")).call

      expect(run).to have_attributes(status: "finished", added: 1, start_memory_bytes: nil, peak_memory_bytes: nil)
      expect(Rails.logger).not_to have_received(:warn)
    end

    it "warns once for a memory report that raises (AC-3.2)", :aggregate_failures do
      use_widget_sources(records: [ widget_quote("w-1", 100) ])
      widget_entry("w-1")
      allow(Rails.logger).to receive(:warn)

      run = refresh(memory: Class.new { def resident_bytes = raise(Errno::EACCES) }.new).call

      expect(run).to have_attributes(status: "finished", added: 1, start_memory_bytes: nil, peak_memory_bytes: nil)
      expect(Rails.logger).to have_received(:warn).with(/\Aprices\.refresh could not measure memory: Errno::EACCES: /).once
    end
  end
end
