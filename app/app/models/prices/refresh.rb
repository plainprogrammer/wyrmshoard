# One run of the daily price refresh for one price source (spec 089): asks the collectible's catalog source for the bulk
# file it already downloads, judges each quote against the current price and writes only what changed, and records the
# run (`PriceRefreshRun`). It makes no request outside that catalog source, never joins the prices database with the
# primary, and holds no network call or primary read inside a transaction on the prices database.
#
# Current prices are written for every printing at every history level; history rows only for the printings the level
# covers (spec 119 decision 5): none at off, the tracked set (`Prices::TrackedPrintings`, which reads what is owned
# or wished for across accounts) at tracked, every printing at full. The level is read once, when the refresh is built, so one run
# has one level. A price that changes or goes away writes its row with it. Every other row a covered printing is owed is
# written by catching up (`Prices::HistoryCatchUp`), once the file has been read to its end and before the removals.
#
# Side effects: rows of `current_prices`, `price_changes`, `price_sources`, `price_series` and `price_refresh_runs`;
# the catalog source's download directory. It needs no `Current.account` (prices are global). Safe to run twice on one
# file: the second run is skipped as already applied (`PriceRefreshRun.current_run`), and a rerun of a failed run, or a
# file read again after another, records no price change twice.
#
# @see file:prices.md
class Prices::Refresh
  # Printings per write transaction, and printings (their current prices) per removal slice and transaction: a few
  # thousand rows each, so the database is held briefly (spec 089 decision 7).
  BATCH_SIZE = 1_000

  # The largest share of the source's candidate current prices a run may remove in one day (spec 089 decision 4, ruled
  # by the maintainer on 2026-11-13). Still a GUESS: a file that loses a tenth of the market in a day is far more likely
  # truncated or damaged than a market event. A real drop above it is refused, every day, until this constant moves.
  # The run records hold the real daily share of prices that disappear (`removed / removal_candidates`, spec 111
  # decision 3), and #542 sets the constant from them.
  MAX_REMOVED_SHARE = Rational(1, 10)

  # The file can't be trusted to say prices are gone (decision 4, items 2 and 5); the run fails and nothing is removed.
  class GuardError < StandardError; end

  # @param source_key [String] a key of `Prices.sources`
  # @param job_id [String, nil] the Active Job id, so a re-run after a restart closes its own left-behind run
  # @param memory [#resident_bytes] the process's memory report
  def initialize(source_key, job_id: nil, memory: Prices::ProcessMemory.new)
    @source_key = source_key
    @job_id = job_id
    @level = Prices::HistoryLevel.current
    @counts = Hash.new(0)
    @history = {} # `history_rows` and `tracked_printings`, empty until the run starts on a file's quotes
    @measurements = Prices::RunMeasurements.new(memory:)
  end

  # Runs the refresh. The source is looked up and synced before any run exists (a run's source row is required), so an
  # unregistered key or a source that fails verification raises with no run recorded; every later failure ends the run
  # `failed` with its error and re-raises it for the job's retry rules.
  #
  # @return [PriceRefreshRun] finished, skipped or (when another run works) skipped as already running
  # @raise [ArgumentError, Prices::Sources::ConfigurationError] before a run exists
  # @raise [GuardError, Prices::Sources::IntegrityError, Zlib::Error, Catalog::Sources::Error, StandardError] after the run is recorded failed
  def call
    @source_class = Prices.source_class(@source_key)
    @source = PriceSource.sync!(@source_class)
    @series = PriceSeries.ensure!(@source_class.series)
    @run = PriceRefreshRun.start!(@source, job_id: @job_id, history_level: @level)
    return @run unless @run.running?

    perform
    @run
  rescue StandardError => error
    @run.fail!(error, closing_values) if @run&.running?
    raise
  end

  private
    def collectible_type = @source_class.collectible_type

    # What every write of the run row carries: the counts, what has been measured and the history figures so far, so
    # measuring adds no write (spec 111 FR-1) and a run that ends any way keeps them all.
    def recorded = @counts.merge(@measurements.values, @history)

    # What a closing write carries: `recorded` with the database's sizes. They are read before the write, which stores
    # them, so nothing writes a row after it closes (spec 111 FR-1).
    def closing_values
      @measurements.database
      recorded
    end

    def skip(reason, run_on: nil) = @run.skip!(reason, run_on:, values: closing_values)

    def perform
      return skip("the catalog has no printing of the type #{collectible_type} yet") unless Catalog::Entry.exists?(collectible_type:)

      catalog = Catalog.source_for(collectible_type)
      @languages = catalog.languages
      version = catalog.current_version(languages: @languages)
      @run.record_file!(version:, languages: @languages.join(","))
      current = PriceRefreshRun.current_run(@source, version, @run.languages)
      return skip("#{version} already applied", run_on: current.run_on) if current

      catalog.progress = @run.method(:heartbeat) if catalog.respond_to?(:progress=)
      path = @measurements.time(:download_seconds) { catalog.download(version, dir: Rails.configuration.x.catalog_download_dir.join(collectible_type)) }
      @measurements.file_size(path)
      reader = @source_class.new
      @run_on = reader.reported_on(path)
      @run.update!(run_on: @run_on, **@measurements.values)
      latest = PriceRefreshRun.latest_run_on(@source)
      return skip("a later file (#{latest}) was already read; this one is dated #{@run_on}") if latest && @run_on < latest

      measured_apply(reader, path)
      @run.finish!(closing_values)
    end

    # Applies the file and keeps its figures however it ends: a file cut short still says how long it took and how far
    # it was read (spec 111 AC-1.7). `@reader` and `@matched` are set first, so the `ensure` never reads them unset.
    def measured_apply(reader, path)
      @reader = reader
      @matched = Set.new # the ids of the catalog's printings the file quoted
      @measurements.time(:processing_seconds) do
        @measurements.memory_at_start
        start_history
        apply(reader, path)
      ensure
        measure_reading
      end
    end

    # Reads the tracked set where the level has one, then puts `history_rows` 0 and the set's size on the run row, before
    # the first quote, so the whole run judges one set (spec 119 decisions 6 and 9). It reads the primary, so it stays
    # outside any transaction on the prices database.
    def start_history
      @tracked = Prices::TrackedPrintings.ids(collectible_type) if @level == "tracked"
      @history = { history_rows: 0, tracked_printings: @tracked&.size }
      @run.progress!(recorded)
    end

    # Whether the run's level records this printing's history.
    def covers?(entry_id)
      case @level
      when "full" then true
      when "tracked" then @tracked.include?(entry_id)
      else false
      end
    end

    # How far the file has been read, what it matched and the memory in use, as of now.
    def measure_reading
      @measurements[:printings_matched] = @matched.size
      @measurements.lines_read(@reader)
      @measurements.sample_memory
    end

    # Reads the file once, flushing a batch of printings at a time (spec 089 decision 6). A file that yielded no quote
    # stops here; otherwise history catches up and then absences are handled (spec 089 decision 4). Catching up comes
    # before the removals so that a run that breaches the removal ceiling has still caught up (spec 119 decision 5); a
    # reader's error leaves before both.
    def apply(reader, path)
      @seen = Set.new # [entry id, series id] judged this run: a duplicate quote is ignored, an unseen candidate is absent
      @unknown = Set.new
      @held_entries = Set.new
      @held_series = Set.new
      @untrusted = false
      @quotes_yielded = 0
      @pending = {}
      @pending_malformed = []

      reader.each_quote(path, languages: @languages) do |record|
        case record
        when Prices::Sources::Quote then queue_quote(record)
        when Prices::Sources::Malformed then queue_malformed(record)
        end
      end
      flush
      raise GuardError, "the file yielded no valid quotes (#{@counts[:malformed]} malformed), so nothing was written or removed" if @quotes_yielded.zero?

      catch_up unless @level == "off"
      remove_absent
    end

    # Writes the history rows the covered printings are owed (`Prices::HistoryCatchUp`), a slice at a time: each slice
    # writes in its own transaction and touches the run as progress.
    def catch_up
      writer = Prices::HistoryCatchUp.new(source: @source, series_ids: @series.values.map(&:id), on: @run_on)
      each_covered_slice do |entry_ids|
        @history[:history_rows] += writer.write!(entry_ids)
        @measurements.sample_memory
        @run.progress!(recorded)
      end
    end

    # Yields the ids of the covered printings the run speaks for, BATCH_SIZE at a time: catalog entries of this type in a
    # language it read, retired or not, all of them at full and the tracked set's at tracked. The primary is read outside
    # any transaction.
    #
    # `NOT INDEXED` leaves SQLite only the primary key. Left to itself it takes the index on the type and reads every
    # printing of it for each slice, so a full walk would grow with the square of the catalog.
    def each_covered_slice
      read = Catalog::Entry.from("catalog_entries NOT INDEXED").where(collectible_type:, language: @languages)
      if @level == "tracked"
        @tracked.sort.each_slice(BATCH_SIZE) { |ids| yield read.where(id: ids).pluck(:id) }
      else
        last = 0
        loop do
          ids = read.where("catalog_entries.id > ?", last).order(:id).limit(BATCH_SIZE).pluck(:id)
          break if ids.empty?

          last = ids.last
          yield ids
        end
      end
    end

    def queue_quote(quote)
      @quotes_yielded += 1
      flush if !@pending.key?(quote.external_key) && pending_size >= BATCH_SIZE # earlier batches stand when the next raises
      @series.fetch(quote.series) do
        raise Prices::Sources::ConfigurationError, "#{@source_class} yielded a quote of #{quote.series.inspect}, which it did not declare"
      end
      # A repeat of a pending printing and series is ignored on arrival (the first is judged, AC-2.10): the batch counts
      # printings, so a file repeating one key would otherwise grow its list without limit.
      return if @pending[quote.external_key]&.any? { |queued| queued.series == quote.series }

      (@pending[quote.external_key] ||= []) << quote
    end

    def queue_malformed(record)
      @counts[:malformed] += 1
      Rails.logger.warn("prices.refresh skipped malformed #{record.external_key.inspect}: #{record.error}")
      flush if pending_size >= BATCH_SIZE
      @pending_malformed << record
    end

    # Printings and unreadable records waiting for the next flush. Both count toward BATCH_SIZE: a file of mostly
    # unreadable lines would otherwise pile up in memory and in one huge `IN` lookup of keys.
    def pending_size = @pending.size + @pending_malformed.size

    # Judges and writes the pending printings. The primary is read here, outside any transaction; the prices database
    # is read and written in one short transaction; the counts are tallied after it commits.
    def flush
      return if @pending.empty? && @pending_malformed.empty?

      keys = (@pending.keys + @pending_malformed.filter_map(&:external_key)).uniq
      ids = Catalog::Entry.where(collectible_type:, external_key: keys).pluck(:external_key, :id).to_h
      hold_malformed(ids)
      judged = []
      @pending.each do |key, quotes|
        id = ids[key]
        next @unknown << key unless id

        @matched << id # not from `ids`, which also holds the printings of unreadable records
        quotes.each do |quote|
          series_id = @series.fetch(quote.series).id
          judged << [ id, series_id, quote.cents ] if @seen.add?([ id, series_id ])
        end
      end
      write_judged(judged)
      @pending = {}
      @pending_malformed = []
      @counts[:unknown_printings] = @unknown.size
      measure_reading
      @run.progress!(recorded)
    end

    # What a Malformed holds back from removal (decision 4, items 3 and 4): no key, the whole run; a key and no series (or
    # a series the source didn't declare), every series of the printing; a key and a series, that series.
    def hold_malformed(ids)
      @pending_malformed.each do |record|
        entry_id = ids[record.external_key]
        if record.external_key.nil? then @untrusted = true
        elsif entry_id.nil? then next
        elsif record.series.nil? || @series[record.series].nil? then @held_entries << entry_id
        else @held_series << [ entry_id, @series[record.series].id ]
        end
      end
    end

    def write_judged(judged)
      return if judged.empty?

      tally = Hash.new(0)
      changes = []
      PricesRecord.transaction do
        existing = CurrentPrice.where(price_source_id: @source.id, catalog_entry_id: judged.map(&:first).uniq)
          .pluck(:catalog_entry_id, :price_series_id, :cents).to_h { |entry_id, series_id, cents| [ [ entry_id, series_id ], cents ] }
        currents = []
        judged.each do |entry_id, series_id, cents|
          had = existing[[ entry_id, series_id ]]
          next tally[:unchanged] += 1 if had == cents

          tally[had ? :repriced : :added] += 1
          keys = { catalog_entry_id: entry_id, price_source_id: @source.id, price_series_id: series_id }
          currents << keys.merge(cents:, reported_on: @run_on, changed_on: @run_on)
          changes << keys.merge(recorded_on: @run_on, cents:) if covers?(entry_id)
        end
        CurrentPrice.upsert_all(currents, unique_by: CurrentPrice.primary_key) if currents.any?
        PriceChange.upsert_all(changes, unique_by: PriceChange.primary_key) if changes.any?
      end
      tally.each { |name, count| @counts[name] += count }
      @counts[:quotes_seen] += judged.size
      @history[:history_rows] += changes.size
    end

    # Absence is trusted only as far as the file is (spec 089 decision 4). The file has been read to the end here and
    # yielded a quote (a reader's error, or a file with none, would have left `#apply` already). Two walks over the
    # source's candidate current prices by printing id: the first counts the candidates and the absences, so the ceiling
    # is judged on the whole; the second removes.
    def remove_absent
      candidates = absent_clear = absent_held = 0
      each_candidate_slice do |rows|
        rows.each do |entry_id, series_id|
          candidates += 1
          next if @seen.include?([ entry_id, series_id ])

          held?(entry_id, series_id) ? absent_held += 1 : absent_clear += 1
        end
      end
      @counts[:removals_withheld] = absent_held
      @measurements[:removal_candidates] = candidates # before the return: the share is 0 then, not unknown
      return if absent_clear.zero?

      if absent_clear > candidates * MAX_REMOVED_SHARE
        @counts[:removals_withheld] += absent_clear
        raise GuardError, "#{absent_clear} of #{candidates} current prices are missing from the file, more than the #{(MAX_REMOVED_SHARE * 100).to_i} percent " \
                          "a day may lose, so nothing was removed. A file that loses that much in a day is usually truncated or damaged; a real, " \
                          "lasting drop is refused until Prices::Refresh::MAX_REMOVED_SHARE is raised."
      end

      each_candidate_slice { |rows| remove(rows.reject { |entry_id, series_id| @seen.include?([ entry_id, series_id ]) || held?(entry_id, series_id) }) }
    end

    def held?(entry_id, series_id) = @untrusted || @held_entries.include?(entry_id) || @held_series.include?([ entry_id, series_id ])

    # Yields the source's candidate current prices as [entry id, series id], a slice of BATCH_SIZE printings at a time,
    # by keyset on the printing id. A candidate's printing is a catalog entry of this type in a language of the run,
    # retired or not; one the primary lacks, or in a language not read, isn't asked about and is left out. So is a price
    # of a series the source doesn't declare today: the file can't speak for a series the source no longer reads, so its
    # absence says nothing (spec 089 v0.5.0, AC-3.7). The primary is read outside any transaction, and each slice
    # touches the run as progress.
    #
    # `NOT INDEXED` leaves SQLite only the primary key, as in `#each_covered_slice` (#551).
    def each_candidate_slice
      last = 0
      declared = @series.values.map(&:id)
      read = Catalog::Entry.from("catalog_entries NOT INDEXED").where(collectible_type:)
      loop do
        ids = CurrentPrice.where(price_source_id: @source.id).where("catalog_entry_id > ?", last).distinct.order(:catalog_entry_id).limit(BATCH_SIZE).pluck(:catalog_entry_id)
        break if ids.empty?

        last = ids.last
        languages = read.where(id: ids).pluck(:id, :language).to_h
        rows = CurrentPrice.where(price_source_id: @source.id, catalog_entry_id: ids, price_series_id: declared).pluck(:catalog_entry_id, :price_series_id)
        yield rows.select { |entry_id, _series_id| @languages.include?(languages[entry_id]) }
        @measurements.sample_memory
        @run.progress!(recorded)
      end
    end

    # Deletes the current prices and records the blank history rows of the covered ones in ONE transaction: a price
    # deleted without its row would no longer be a candidate, and the removal would be lost for good. `delete_all` is bulk
    # maintenance of global rows by key; no callbacks or validations apply.
    def remove(rows)
      return if rows.empty?

      blanks = rows.filter_map do |entry_id, series_id|
        { catalog_entry_id: entry_id, price_source_id: @source.id, price_series_id: series_id, recorded_on: @run_on, cents: nil } if covers?(entry_id)
      end
      PricesRecord.transaction do
        rows.group_by(&:first).each do |entry_id, pairs|
          CurrentPrice.where(price_source_id: @source.id, catalog_entry_id: entry_id, price_series_id: pairs.map(&:last)).delete_all
        end
        PriceChange.upsert_all(blanks, unique_by: PriceChange.primary_key) if blanks.any?
      end
      @counts[:removed] += rows.size
      @history[:history_rows] += blanks.size
    end
end
