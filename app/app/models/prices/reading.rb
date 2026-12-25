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

  # The source line this price is under: what a page's note says about it, for a caller that builds its note from the
  # readings it shows rather than from every one read (spec 124 decision 6).
  #
  # @return [Prices::Reader::Note] equal for readings of one series, source and day; runs no statement
  def note = Prices::Reader::Note.new(**to_h.slice(*Prices::Reader::Note.members))
end
