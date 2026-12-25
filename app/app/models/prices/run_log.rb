# One page of the price log: the registered price source's runs, newest first, with the days that had none (spec 132).
# Reads the prices database only, in at most three statements and at most PER_PAGE + 1 run rows, and writes nothing.
# Each answer is read once and kept, so one log is one request's view of the runs.
#
# @see file:prices.md
class Prices::RunLog
  # About a month of days with one run each (spec 132 decision 3).
  PER_PAGE = 30

  # One run of the page, with the days missed above it (only the page's newest run, against today) and below it (against
  # the next older run); each a range of dates or nil.
  Entry = Data.define(:run, :missed_above, :missed_below)

  # The calendar days strictly between two days.
  #
  # @param later [Date]
  # @param earlier [Date]
  # @return [Range<Date>, nil] nil when there is no day between them, or `later` isn't after `earlier`
  def self.missed_days(later, earlier)
    (earlier + 1)..(later - 1) if later - earlier > 1
  end

  # @param page [String, Integer, nil] the page asked for, as a request gives it; anything that isn't a page is clamped
  # @param now [Time] the moment whose UTC date is today, which is never a missed day
  def initialize(page: nil, now: Time.current)
    @requested_page = page
    @now = now
  end

  # The stored row of the price source whose runs are listed. A build registers one (spec 132 decision 2).
  #
  # @return [PriceSource, nil] nil when no source is registered, or the registered one has no row yet
  def source
    return @source if defined?(@source)

    key = Prices.sources.keys.min
    @source = key && PriceSource.find_by(key:)
  end

  # The type of the source's prices, as its registered class says. It runs no statement beyond `#source`'s.
  #
  # @return [String, nil] nil without a source
  def collectible_type = source && Prices.source_class(source.key).collectible_type

  # How many runs the source has, on every page.
  #
  # @return [Integer] 0 without a source
  def total
    @total ||= source ? runs.count : 0
  end

  # Where the asked page lies among all of them.
  #
  # @return [Catalog::Pagination]
  def pagination
    @pagination ||= Catalog::Pagination.for(total_count: total, requested_page: @requested_page, per_page: PER_PAGE)
  end

  # The page's runs, newest first by the order they were opened.
  #
  # @return [Array<Prices::RunLog::Entry>] empty without a source or a run
  def entries
    @entries ||= source ? read_entries : []
  end

  private
    def runs = PriceRefreshRun.where(price_source_id: source.id)

    # One row more than the page holds, only to judge the days below the page's last run.
    def read_entries
      rows = runs.order(id: :desc).offset(pagination.offset).limit(PER_PAGE + 1).to_a
      rows.first(PER_PAGE).each_with_index.map do |run, index|
        older = rows[index + 1]
        # A gap between two pages is told below the newer page's last run, so only page 1 looks above its first.
        missed_above = self.class.missed_days(@now.getutc.to_date, day(run)) if index.zero? && pagination.page == 1
        Entry.new(run:, missed_above:, missed_below: older && self.class.missed_days(day(run), day(older)))
      end
    end

    # By `started_at`, not `run_on`: a run skipped early has no file date.
    def day(run) = run.started_at.getutc.to_date
end
