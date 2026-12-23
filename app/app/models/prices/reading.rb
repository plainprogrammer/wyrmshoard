# One price as a page shows it: what it costs, in which currency, what it is and who says so (spec 101 decision 1).
#
# Built by `Prices::Reader` from the stored rows and the registered source, never by a view. `cents` is whole minor
# units of `currency`; nothing here converts a price (spec 101 decision 4). `label` is the series label alone, and
# `source_name`, `source_url` and `attribution` come from the stored source row. `as_of` is a Date. `twin` is the entry
# the price is of when it isn't the printing asked about, else nil, and `twin_name` is then the reference language's
# name (spec 101 decision 5).
#
# @see file:prices.md
class Prices::Reading < Data.define(:cents, :currency, :asked_currency, :label, :source_name, :source_url, :attribution, :as_of, :twin, :twin_name)
  # Whether the price is in another currency than the one asked for, so a page writes the code and says so.
  #
  # @return [Boolean]
  def fallback? = currency != asked_currency
end
