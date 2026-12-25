# The words of the price refresh log (spec 132). Nothing here reads a database: each answer comes from what it is given.
module PriceRefreshesHelper
  # A run's status in a word, so it never depends on colour.
  #
  # @param run [PriceRefreshRun]
  # @return [String] "Finished", "Failed", "Skipped" or "Running"
  def price_run_status(run) = run.status.capitalize

  # The sentence for days on which no run started.
  #
  # @param range [Range<Date>] the missed days, first to last
  # @return [String]
  def missed_days_sentence(range)
    first, last = [ range.first, range.last ].map { it.strftime("%-d %b %Y") }
    return "No run on #{first}." if range.first == range.last

    "No run for #{number_with_delimiter(range.count)} days, #{first} to #{last}."
  end
end
