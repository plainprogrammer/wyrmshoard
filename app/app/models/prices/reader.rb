# Reads the market prices a page shows, from the prices database by printing id and from the primary database for the
# twins of printings, in a fixed number of statements whatever the page holds (spec 101 decision 1, FR-1). A controller
# builds it with `.read` from the page's `[entry, finish]` pairs; a view only looks readings up and runs no statement.
#
# It takes the currency to show as an argument and never reads `Current.account`, so a job or another page can use it.
# It writes nothing, joins nothing across the two files and makes no network call.
#
# This is the interface only: every public method raises `NotImplementedError` until the reader's own task fills it in.
#
# @see file:prices.md
class Prices::Reader
  # One source line of a page: which series it names, who says so, as of when, and the currency shown and asked for. The
  # `label` is the series label alone; the helper writes "<label> via <source name>" and the currency sentence.
  Note = Data.define(:label, :source_name, :source_url, :attribution, :as_of, :currency, :asked_currency)

  # Loads every reading the pairs ask for.
  #
  # @param wants [Enumerable<Array(Catalog::Entry, String, nil)>] the page's entry and finish pairs; a nil finish is
  #   asked about and given no reading
  # @param currency [String] the ISO 4217 code of the currency to show
  # @return [Prices::Reader] with at most five statements run, and none for an empty `wants`
  # @raise [NotImplementedError] until the reader is built
  def self.read(wants, currency:) = raise(NotImplementedError)

  # The price of one asked pair.
  #
  # @param entry [Catalog::Entry]
  # @param finish [String, nil]
  # @return [Prices::Reading, nil] nil for a pair that was not asked or has no price; runs no statement
  # @raise [NotImplementedError] until the reader is built
  def reading(entry, finish) = raise(NotImplementedError)

  # Whether some asked pair's collectible type has a registered price source.
  #
  # @return [Boolean]
  # @raise [NotImplementedError] until the reader is built
  def offered? = raise(NotImplementedError)

  # Whether every offering source has a finished refresh, so a date can be told.
  #
  # @return [Boolean]
  # @raise [NotImplementedError] until the reader is built
  def loaded? = raise(NotImplementedError)

  # The page's source lines.
  #
  # @return [Array<Prices::Reader::Note>] distinct, in the order the pairs were asked
  # @raise [NotImplementedError] until the reader is built
  def notes = raise(NotImplementedError)
end
