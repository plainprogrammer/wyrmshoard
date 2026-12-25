# Where an account uses one card in its decks: a row per deck zone that holds a copy, borrowed or owned, or a proxy of the
# card, summed across the card's printings (spec 073 decisions 4 and 6, spec 142 AC-3.5). Behind the card page's "In decks" section and the "in N decks" line of its
# stats.
#
# "In a deck" is not decided here: the caller passes the card's lots that are in deck zones (`Catalog::CardOverview#deck_lots`,
# the complement of `Lot::FreeCopies`), so `Lot.free` stays the one definition. Proxies are read here, by the card's identity,
# because they are never lots, and so are the household's copies borrowed into the account's zones, because they are another
# account's lots. Five statements however many zones there are: the proxies summed by zone, the borrowed copies summed by
# zone, the zones, a preload of the zones' parents and a preload of the parents' decks rows. Two for a card with no copy in a
# deck and no proxy (the two sums, which are read before the zones are known); the borrowed one is left out of both counts
# for a household collection and when the caller says households don't show; none for a nil account.
#
# Takes the account explicitly and never reads `Current.account`. Collectible-agnostic.
# @see file:collection-and-lots.md
class Deck::CardUses
  # The zones' parent, the deck's location, for the order of the rows; a deck's zones have one.
  PARENT_JOIN = "INNER JOIN locations parents ON parents.id = locations.parent_id".freeze

  # One zone that holds a copy or a proxy of the card: its `deck` (a `Deck`), the `zone` (a `Location`), the copies of the card
  # in it (`owned`), the household's copies borrowed into it (`borrowed`) and the proxies of the card in it (`proxy`), each
  # summed across printings.
  Row = Data.define(:deck, :zone, :owned, :borrowed, :proxy)

  # @param account [Account, nil] whose decks are read; nil (a visitor) reads nothing
  # @param entry [Catalog::Entry] the shown printing; its identity is the card
  # @param lots [Array<Lot>] the card's lots that are in deck zones (all of them are counted in `owned`)
  # @param households [Boolean] false when the caller knows households don't show (`Current.households_show?`), which spares
  #   the statement that reads the borrowed copies; true reads them, and finds none where there are none
  def initialize(account:, entry:, lots:, households: true)
    @account, @entry, @lots, @households = account, entry, lots, households
  end

  # The zones with a copy or a proxy of the card, decks by comparison key then name (the order `Deck.listing_order` uses) and a
  # deck's zones by id (the deck's own order).
  #
  # @return [Array<Row>]
  def rows = @rows ||= build_rows

  # The copies of the card in deck zones.
  #
  # @return [Integer]
  def owned = rows.sum(&:owned)

  # The household's copies of the card borrowed into deck zones; never counted as owned.
  #
  # @return [Integer]
  def borrowed = rows.sum(&:borrowed)

  # The proxies of the card, in every zone.
  #
  # @return [Integer]
  def proxy = rows.sum(&:proxy)

  # The decks that hold at least one owned copy of the card; a deck with only a proxy or a borrowed copy of it is not counted
  # (neither is owned).
  #
  # @return [Integer]
  def deck_count = rows.select { it.owned.positive? }.map { it.deck.id }.uniq.size

  private
    def build_rows
      return [] unless @account

      owned = @lots.group_by(&:location_id).transform_values { |group| group.sum(&:quantity) }
      proxies = proxies_by_zone
      borrowed = borrowed_by_zone
      ids = owned.keys | proxies.keys | borrowed.keys
      return [] if ids.empty?

      zones = @account.locations.zones_of_decks.where(id: ids).joins(PARENT_JOIN)
        .order("parents.name_key", "parents.name", "locations.id").preload(parent: :deck)
      zones.map do |zone|
        Row.new(deck: zone.parent.deck, zone:, owned: owned.fetch(zone.id, 0), borrowed: borrowed.fetch(zone.id, 0),
          proxy: proxies.fetch(zone.id, 0))
      end
    end

    # One statement, or none: the household's copies of any printing of the card in the loans linked to the account's zones
    # (spec 142 FR-3), summed by zone. A household collection borrows nothing.
    def borrowed_by_zone
      return {} unless @households && @account.personal?

      Loan.linked(owner: @account, zones: @account.locations.zones_of_decks.select(:id))
        .joins("INNER JOIN lots ON lots.location_id = loans.location_id INNER JOIN catalog_entries ON catalog_entries.id = lots.catalog_entry_id")
        .where(catalog_entries: { catalog_identity_id: @entry.catalog_identity_id }).group(:zone_id).sum("lots.quantity")
    end

    # One statement: the account's proxies of any printing of the card, summed by zone.
    def proxies_by_zone
      Deck::Proxy.where(account_id: @account.id).joins(:entry)
        .where(catalog_entries: { catalog_identity_id: @entry.catalog_identity_id }).group(:location_id).sum(:quantity)
    end
end
