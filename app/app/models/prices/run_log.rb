# One page of the price log: the registered price source's runs, newest first, with the days that had none (spec 132).
# Reads the prices database only, in at most three statements and at most PER_PAGE + 1 run rows, and writes nothing.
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
  def self.missed_days(later, earlier) = raise(NotImplementedError)
end
