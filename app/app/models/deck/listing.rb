# The Decks page's rows (spec 062 FR-4, spec 068 FR-2, spec 142): an account's decks in comparison-key order, each with the
# copies owned in all its zones, the household's copies borrowed into them and the proxies in them, in a bounded number of
# statements however many decks there are (one for the decks and their locations, one grouped read of the copies, owned and
# borrowed, and one of the proxies). Needs the account, not `Current.account`.
class Deck::Listing
  # One row of the page: the deck (its location loaded), the copies owned in all its zones, the copies borrowed into them and
  # the proxies in them, Considering included.
  Row = Data.define(:deck, :owned, :borrowed, :proxy) do
    # The deck's cards: owned plus borrowed plus proxy (spec 060 decision 12, spec 142 AC-3.2).
    def cards = owned + borrowed + proxy
  end

  # @param account [Account] whose decks are listed
  def initialize(account)
    @account = account
  end

  # The page's rows, read once per listing so the page and its count agree. The copies and the proxies are each summed per deck
  # in one grouped statement ({Loan.deck_lots} gives the owned and the borrowed together) and the decks' locations preloaded, so the cost doesn't grow with the number of decks.
  # @return [Array<Row>] the decks by comparison key, then name; a deck with no copies and no proxies has 0 of each
  def rows
    @rows ||= begin
      copies = copies_by_deck
      proxies = @account.deck_proxies.joins(:zone).group("locations.parent_id").sum(:quantity)
      @account.decks.listing_order.preload(:location).map do |deck|
        Row.new(deck:, owned: copies.fetch([ deck.location_id, 0 ], 0), borrowed: copies.fetch([ deck.location_id, 1 ], 0),
          proxy: proxies.fetch(deck.location_id, 0))
      end
    end
  end

  # How many decks the account has, from the rows already read, for the page's heading and empty state.
  # @return [Integer] how many decks the account has
  def count = rows.size

  # The borrowed copies in all the decks, from the rows already read: the page has its Borrowed column while there is one.
  #
  # @return [Integer]
  def borrowed = rows.sum(&:borrowed)

  private
    # { [deck's location id, 0 for owned or 1 for borrowed] => copies }, one statement.
    def copies_by_deck
      Loan.deck_lots(owner: @account.id, zones: @account.locations.zones_of_decks.select(:id))
        .joins("INNER JOIN locations zones ON zones.id = #{Loan::ZONE_ID}")
        .group("zones.parent_id", Loan::BORROWED).sum("lots.quantity")
    end
end
