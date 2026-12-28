# One run of the daily price refresh, in the prices database (spec 089 decision 2): its identity (source, the file's
# day, version and languages), its times, its status and the counts of what it did to rows. The run is also the guard
# against overlap and against a run left behind (decision 7). It also holds what the run cost and how large the database
# was afterwards (spec 111, `MEASUREMENTS`); there nil means "not measured", never 0. And it says what it did about
# history (spec 119 decision 9): the level it ran at in `history_level`, and the figures of `HISTORY`; nil means "not
# recorded".
#
# `run_on` is nil until the file's date is known; `error` holds why a run failed or was skipped.
#
# @see file:prices.md
class PriceRefreshRun < PricesRecord
  # What a run counts (spec 089 decision 2); the columns have these names and default to 0.
  COUNTS = %i[quotes_seen unchanged repriced added removed removals_withheld unknown_printings malformed].freeze
  # What a run measures (spec 111): nullable columns with these names, nil meaning "not measured", never 0.
  MEASUREMENTS = %i[download_seconds processing_seconds file_bytes lines_read printings_matched removal_candidates
                    start_memory_bytes peak_memory_bytes database_bytes page_size wal_bytes free_pages current_price_rows
                    price_change_rows].freeze
  # What a run says about the history it wrote (spec 119 decision 9): nullable columns with these names, nil meaning "not
  # recorded". Neither counts nor measurements: `tracked_printings` is nil at two of the levels by design.
  HISTORY = %i[history_rows tracked_printings].freeze
  # A running run with no progress for this long is left behind. The catalog refresh's own threshold (spec 089 decision 7).
  STALL_AFTER = 15.minutes
  # The most often the run row is touched while a download reports progress, so a long download never reads as stalled.
  HEARTBEAT_EVERY = 30.seconds

  belongs_to :price_source

  scope :running, -> { where(status: "running") }
  scope :finished, -> { where(status: "finished") }

  # Opens a run for the source, or records that none could be opened. In one transaction it closes each running run that
  # was left behind (`#left_behind?`) as `failed` with `interrupted`; then, if a run still runs, it records the new run
  # as `skipped` with `already running` (nothing else is touched), otherwise as `running`.
  #
  # @param source [PriceSource]
  # @param job_id [String, nil] the starting job's Active Job id
  # @param history_level [String, nil] the price history level in force, stored on the new run whichever status it gets
  # @param now [Time]
  # @return [PriceRefreshRun] `running`, or `skipped` when another run is working
  def self.start!(source, job_id:, history_level: nil, now: Time.current)
    transaction do
      running.where(price_source: source).select { it.left_behind?(job_id:, now:) }
        .each { it.update!(status: "failed", error: "interrupted", finished_at: now) }
      if running.exists?(price_source_id: source.id)
        create!(price_source: source, status: "skipped", error: "already running", job_id:, history_level:, started_at: now, finished_at: now)
      else
        create!(price_source: source, status: "running", job_id:, history_level:, started_at: now)
      end
    end
  end

  # The run that says the source's prices are as applying this version and these languages left them: the latest run that
  # could have written them, when it finished and read exactly these. Those runs are the finished ones and the failed ones
  # that had the file's date (`run_on` is stored before anything is written, so one without it wrote nothing; a run closed
  # as interrupted is a failed one); skipped and running runs are passed over. An earlier matching run doesn't count: a
  # later one may have read other languages, which is what `.latest_finished` then dates prices by, or written part of
  # another file (#632). By `id`, as `.latest_finished`. One statement on each call.
  #
  # @param source [PriceSource]
  # @param version [String] the catalog source's version
  # @param languages [String] the sorted language set, comma-joined, as a run stores it
  # @return [PriceRefreshRun, nil] nil when the file has to be applied
  # @see file:prices.md
  def self.current_run(source, version, languages)
    runs = where(price_source: source)
    last = runs.finished.or(runs.where(status: "failed").where.not(run_on: nil)).order(:id).last
    last if last && last.status == "finished" && last.source_version == version && last.languages == languages
  end

  # The latest finished run of each given source, for a page that dates its prices (spec 101 decision 6): the greatest `id`
  # among the source's finished runs, which is also its greatest `run_on` (an older file is skipped, never finished) and,
  # of two finished runs of one day, the later one, whose `languages` are the ones a price must have been read in. Failed,
  # skipped and running runs never count. One statement for every source, with its subquery inside the prices database.
  #
  # @param source_ids [Array<Integer>] ids of `price_sources`
  # @return [Hash{Integer => PriceRefreshRun}] by source id; a source with no finished run has no key
  def self.latest_finished(source_ids)
    latest = finished.where(price_source_id: source_ids).group(:price_source_id).select(arel_table[:id].maximum)
    where(id: latest).index_by(&:price_source_id)
  end

  # The latest day a finished or failed run of the source read a file for (a failed run may have written rows); skipped
  # and running runs don't count (spec 089 decision 3).
  #
  # @return [Date, nil]
  def self.latest_run_on(source) = where(price_source: source, status: %w[finished failed]).maximum(:run_on)

  # Whether nothing works on this running run any more: its last progress is older than STALL_AFTER, or it carries the
  # starting job's own id (the queue re-ran it after a restart).
  #
  # @param job_id [String, nil] the Active Job id of the job now starting a run
  # @param now [Time] the time the stall is measured against
  # @return [Boolean]
  def left_behind?(job_id:, now: Time.current) = updated_at < now - STALL_AFTER || (job_id.present? && self.job_id == job_id)

  # Whether the run is still open (not finished, skipped or failed).
  #
  # @return [Boolean]
  def running? = status == "running"

  # Records the file this run is for.
  #
  # @param version [String] the catalog source's version (the file's name without its extension)
  # @param languages [String] the sorted language set, comma-joined
  # @return [true]
  def record_file!(version:, languages:) = update!(source_version: version, languages:)

  # Ends the run as skipped, with the reason in `error`; `run_on` when it is known. It stores what the run had counted and
  # measured by then, with its history figures, so a skip after the download keeps the download's figures (spec 111 decision 1).
  #
  # @param reason [String]
  # @param run_on [Date, nil]
  # @param values [Hash{Symbol => Numeric, nil}] counts, measurements and history figures by column name; other keys are
  #   ignored
  # @return [true]
  def skip!(reason, run_on: nil, values: {}) = update!(status: "skipped", error: reason, run_on: run_on || self.run_on, finished_at: Time.current, **recorded(values))

  # Ends the run as finished with its counts, measurements and history figures.
  #
  # @param values [Hash{Symbol => Numeric, nil}] by `COUNTS`, `MEASUREMENTS` or `HISTORY` name; other keys are ignored
  # @return [true]
  def finish!(values) = update!(status: "finished", finished_at: Time.current, **recorded(values))

  # Ends the run as failed with `"<class>: <message>"` and what it counted, measured and wrote to history so far.
  #
  # @param error [StandardError]
  # @param values [Hash{Symbol => Numeric, nil}] by `COUNTS`, `MEASUREMENTS` or `HISTORY` name; other keys are ignored
  # @return [true]
  def fail!(error, values) = update!(status: "failed", error: "#{error.class}: #{error.message}", finished_at: Time.current, **recorded(values))

  # Stores the counts, measurements and history figures so far and counts as progress (the stall rule reads `updated_at`), so a run later
  # closed as interrupted keeps them. Written outside any batch's transaction.
  #
  # @param values [Hash{Symbol => Numeric, nil}] by `COUNTS`, `MEASUREMENTS` or `HISTORY` name; other keys are ignored
  # @return [true]
  def progress!(values) = update!(**recorded(values), updated_at: Time.current)

  # A progress callback for a download: touches the run at most once per HEARTBEAT_EVERY. It ignores its arguments (a
  # download's progress callback passes the bytes done and the total).
  #
  # @return [Boolean, nil] true when it touched the run, nil when it was too soon to touch it again
  def heartbeat(*)
    now = Time.current
    return if @last_beat && now - @last_beat < HEARTBEAT_EVERY

    @last_beat = now
    touch
  end

  private
    # nil values are kept: a measurement that couldn't be taken is stored as nil.
    def recorded(values) = values.slice(*COUNTS, *MEASUREMENTS, *HISTORY)
end
