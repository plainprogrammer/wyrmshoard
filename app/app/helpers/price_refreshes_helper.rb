# The words and formats of the price refresh log (spec 132). Nothing here reads a database: each answer comes from the
# run it is given.
module PriceRefreshesHelper
  # A run's status in a word, so it never depends on colour.
  #
  # @param run [PriceRefreshRun]
  # @return [String] "Finished", "Failed", "Skipped" or "Running"
  def price_run_status(run) = run.status.capitalize

  # A run's start to the second, which tells apart runs that started in one minute, as a retry can.
  #
  # @param run [PriceRefreshRun]
  # @return [String] such as "23 Dec 2026 03:15:07 UTC"
  def price_run_moment(run) = run.started_at.getutc.strftime("%-d %b %Y %H:%M:%S UTC")

  # What happened to a run that didn't simply finish, in words.
  #
  # @param run [PriceRefreshRun]
  # @param collectible_type [String] the type of the run's price source, whose catalog source words its own errors
  # @return [String, nil] the failure sentence, "Skipped:" with the stored reason, or for a running run that is left
  #   behind how long it has made no progress; nil for a finished run and one still working
  # @raise [ArgumentError] as `Prices::FailureReason.sentence`
  def price_run_reason(run, collectible_type)
    case run.status
    when "failed" then Prices::FailureReason.sentence(run.error, collectible_type)
    when "skipped" then "Skipped: #{run.error}"
    when "running"
      # Asked without a job: the page starts none, so only the age of the last progress counts.
      return unless run.left_behind?(job_id: nil)

      minutes = ((Time.current - run.updated_at) / 1.minute).floor
      "No progress for #{number_with_delimiter(minutes)} minutes. The next refresh closes it as interrupted."
    end
  end

  # What a run changed, one phrase a count (spec 132 AC-1.4).
  #
  # @param run [PriceRefreshRun]
  # @return [Array<String>] empty for a skipped run, and for a failed or running run that counted nothing (AC-2.5)
  def price_run_counts(run)
    return [] unless price_run_counted?(run)

    counts = { "changed" => run.repriced, "newly priced" => run.added, "removed" => run.removed, "unchanged" => run.unchanged }
    withheld = run.removals_withheld
    counts["removal".pluralize(withheld) + " withheld"] = withheld if withheld.positive?
    counts.map { |words, count| "#{number_with_delimiter(count)} #{words}" }
  end

  # The size of the prices database after a run, in binary units.
  #
  # @param run [PriceRefreshRun]
  # @return [String, nil] "Not measured" for a closed run with no size recorded, nil for a running run, which has none yet
  def price_run_database_size(run)
    return if run.running?

    run.database_bytes ? number_to_human_size(run.database_bytes) : "Not measured"
  end

  # The "Run details" of a run: each figure it has, with its label, in the order of spec 132's table. A figure the run
  # doesn't have is left out (spec 132 decision 6).
  #
  # @param run [PriceRefreshRun]
  # @return [Array<Array(String, String)>] label and value pairs; a time's value is the `<time>` element of `utc_time`,
  #   and the stored error is plain text for the view to escape
  def price_run_figures(run)
    [
      [ "Closed at", run.finished_at && utc_time(run.finished_at) ],
      [ "File date", run.run_on&.strftime("%-d %b %Y") ],
      [ "File", run.source_version.presence ],
      [ "Languages", run.languages.presence&.split(",")&.join(", ") ],
      [ "Download time", price_run_seconds(run.download_seconds) ],
      [ "Processing time", price_run_seconds(run.processing_seconds) ],
      [ "File size", price_run_size(run.file_bytes) ],
      [ "Lines read", price_run_number(run.lines_read) ],
      [ "Prices seen", (price_run_number(run.quotes_seen) if price_run_counted?(run)) ],
      [ "Printings matched", price_run_number(run.printings_matched) ],
      [ "Unknown printings skipped", (price_run_number(run.unknown_printings) if run.unknown_printings.positive?) ],
      [ "Unreadable records", (price_run_number(run.malformed) if run.malformed.positive?) ],
      [ "Prices checked for removal", price_run_number(run.removal_candidates) ],
      [ "History level", run.history_level.presence ],
      [ "History rows written", price_run_number(run.history_rows) ],
      [ "Tracked printings", price_run_number(run.tracked_printings) ],
      [ "Current prices stored", price_run_number(run.current_price_rows) ],
      [ "Price changes stored", price_run_number(run.price_change_rows) ],
      [ "Free space in the database", price_run_size(run.free_pages && run.page_size && run.free_pages * run.page_size) ],
      [ "Write-ahead log", price_run_size(run.wal_bytes) ],
      [ "Memory at start", price_run_size(run.start_memory_bytes) ],
      [ "Peak memory", price_run_size(run.peak_memory_bytes) ],
      [ "Technical detail", (run.error.presence if %w[failed finished].include?(run.status)) ]
    ].reject { |_label, value| value.nil? }
  end

  # The sentence for days on which no run started.
  #
  # @param range [Range<Date>] the missed days, first to last
  # @return [String]
  def missed_days_sentence(range)
    first, last = [ range.first, range.last ].map { it.strftime("%-d %b %Y") }
    return "No run on #{first}." if range.first == range.last

    "No run for #{number_with_delimiter(range.count)} days, #{first} to #{last}."
  end

  private
    # Whether the run's counts say something: a finished run's always do, a skipped run's never, and those of a failed or
    # running run only when one of the five listed counts is above 0.
    def price_run_counted?(run)
      return false if run.status == "skipped"

      run.status == "finished" || [ run.repriced, run.added, run.removed, run.unchanged, run.removals_withheld ].any?(&:positive?)
    end

    def price_run_number(value) = value && number_with_delimiter(value)

    def price_run_size(bytes) = bytes && number_to_human_size(bytes)

    def price_run_seconds(seconds) = seconds && "#{number_with_precision(seconds, precision: 1, delimiter: ",")} s"
end
