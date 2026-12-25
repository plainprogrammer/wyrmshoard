# The market price each of a set of wishes shows, read once through `Prices::Reader` (spec 124 decisions 1 to 4 and 8).
#
# @see file:collection-and-lots.md
class Wish::MarketPrices
  # What one wish's row says: the price (a `Prices::Reading`, nil for "No market price"), whether it reads "from", and whether
  # it is tagged "At or under your price".
  Shown = Data.define(:reading, :from, :at_or_under) do
    # Whether the row reads "from".
    #
    # @return [Boolean] whether the wish leaves the printing or the finish open
    def from? = from
    # Whether the row is tagged.
    #
    # @return [Boolean] whether the price is at or under what the collector would pay
    def at_or_under? = at_or_under
  end

  # What the note under the list reads (`collections/_price_note`).
  Summary = Data.define(:notes, :loaded) do
    # Whether a date can be told for the prices.
    #
    # @return [Boolean] whether every source asked has a finished refresh
    def loaded? = loaded
  end

  # Reads every price the wishes ask for.
  #
  # @param wishes [Array<Wish>] with `identity` and `entry` loaded
  # @param currency [String] an ISO 4217 code
  # @return [Wish::MarketPrices]
  def self.read(wishes, currency:) = raise(NotImplementedError)

  # What one wish's row says about the market price.
  #
  # @param wish [Wish] one of those read
  # @return [Wish::MarketPrices::Shown, nil] nil when the wish's collectible type has no price source
  def for(wish) = raise(NotImplementedError)

  # The facts of the note under the list.
  #
  # @param wishes [Array<Wish>] the wishes a page shows
  # @return [Wish::MarketPrices::Summary, nil] the note's facts from those rows alone; nil when none has a price source
  def summary(wishes) = raise(NotImplementedError)
end
