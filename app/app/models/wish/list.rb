# One page of an account's wish list, filtered and sorted (spec 110 decisions 5, 6 and 11). Filtering, and the Name and Newest
# orders with their paging, are SQL; the page's printings, owned counts and market prices (`Wish::MarketPrices`, spec 124
# decision 8) are each read once, so the statements don't grow with the rows.
#
# The market price order can't be SQL: the price lives in another database file. It reads every wish the filter keeps with its
# price, orders them here and takes the page, so it has a limit (`PRICE_SORT_LIMIT`, spec 124 decision 7).
#
# @see file:collection-and-lots.md
class Wish::List
  PER_PAGE = 120 # as the collection's pages (spec 110 decision 11)
  SORTS = %w[name market newest].freeze
  # The most wishes the filter may keep for the market price order, ten pages: each request reads the price of every one of
  # them (spec 124 decision 7). Above it the list is in the name order.
  PRICE_SORT_LIMIT = 1_200
  # 1 orders by market price cheapest first, -1 dearest first; wishes with no price are last either way (spec 124 decision 7,
  # Open Question 2).
  PRICE_DIRECTION = 1

  # A wish as the page shows it: the printing whose image and card page the row uses (the wish's own, or
  # `Wish::ShownPrintings`', nil when the card has none), with `set` loaded; the card name (the printing's display name for a
  # printing wish, the card's for any printing); the copies owned (`Wish::OwnedCounts`); and what the row says about the market
  # price (`Wish::MarketPrices::Shown`, nil when the wish's collectible type has no price source).
  Row = Data.define(:wish, :printing, :name, :owned, :market)

  # The card name in SQL, without regard to the case of ASCII letters, as `Row#name` reads it.
  CARD_NAME = Arel.sql("LOWER(CASE WHEN wishes.catalog_entry_id IS NULL THEN catalog_identities.name " \
                       "ELSE (#{Catalog::Entry::DISPLAY_NAME_SQL}) END)")

  # @return [String] the name filter, trimmed and cut as the collection's is; "" for none
  attr_reader :query
  # @return [String] one of `SORTS`
  attr_reader :sort

  # @param account [Account] whose list it is
  # @param currency [String] the ISO 4217 code prices are read in (spec 124 FR-1)
  # @param query [String, nil]
  # @param sort [String, nil] one of `SORTS`, anything else for the name order
  # @param page [String, nil] read as `Catalog::Pagination` reads it
  def initialize(account:, currency:, query: nil, sort: nil, page: nil)
    @account = account
    @currency = currency
    @query = CollectionFilter.normalize(query)
    @sort = SORTS.include?(sort) ? sort : SORTS.first
    @requested_page = page
  end

  # The number the page head shows as "N cards". One query, once.
  #
  # @return [Integer] every wish the account has, whatever the filter
  def total_count = @total_count ||= @account.wishes.count

  # How many wishes the name filter keeps, which the pages count over. One query, once.
  #
  # @return [Integer] the wishes the filter keeps
  def matching_count = @matching_count ||= matching.count

  # Says whether the rows are narrowed by name.
  #
  # @return [Boolean] whether a name filter is on
  def filtered? = query.present?

  # Says whether the market price order was asked for and the filter keeps too many wishes for it, so the rows are in the
  # name order instead (spec 124 AC-2.6). At most one query, the count.
  #
  # @return [Boolean]
  def over_price_sort_limit? = sort == "market" && matching_count > PRICE_SORT_LIMIT

  # The requested page within the matching wishes, clamped as the catalog's pages are.
  #
  # @return [Catalog::Pagination] of the matching wishes
  def pagination
    @pagination ||= Catalog::Pagination.for(total_count: matching_count, requested_page: @requested_page, per_page: PER_PAGE)
  end

  # Reads the rows and their prices now, so that a controller can leave nothing to read on the prices database while the page
  # renders (spec 124 decision 8). A filter that keeps no wish reads neither (AC-1.12).
  #
  # @return [Wish::List] itself
  def load
    rows if matching_count.positive?
    self
  end

  # The facts of the note under the list, from the prices of the rows shown alone (spec 124 decision 6). Reads the rows if they
  # aren't read yet; after that it runs no statement.
  #
  # @return [Wish::MarketPrices::Summary, nil] nil with no row, or none of a type with a price source
  def price_summary
    shown = rows.map(&:wish)
    @prices.summary(shown)
  end

  # The requested page's rows in the chosen order, each with the wish's card, printing, set and market price. In the market
  # price order, while the filter keeps at most `PRICE_SORT_LIMIT` wishes, this loads every one of them and reads their
  # prices; otherwise it loads and prices one page. Printings and owned counts are read for the page alone either way.
  #
  # @return [Array<Row>] at most `PER_PAGE`
  def rows
    @rows ||= begin
      wishes = sort == "market" && !over_price_sort_limit? ? page_by_price : page_in_sql_order
      shown = Wish::ShownPrintings.for(wishes.reject(&:catalog_entry_id).map(&:catalog_identity_id))
      owned = Wish::OwnedCounts.for(@account, wishes)
      wishes.map { row(it, shown, owned) }
    end
  end

  private
    def matching
      scope = @account.wishes.joins(:identity).left_joins(entry: :set)
      return scope if query.blank?

      pattern = "%#{Wish.sanitize_sql_like(query)}%"
      entries = Catalog::Entry.arel_table
      scope.where(Catalog::Identity.arel_table[:name].matches(pattern, "\\")
        .or(entries[:name].matches(pattern, "\\")).or(entries[:localized_name].matches(pattern, "\\")))
    end

    # Both set `@prices` to what was read for them, so that every wish of the page is among its wishes.
    def page_in_sql_order
      wishes = loaded(ordered.offset(pagination.offset).limit(PER_PAGE))
      @prices = Wish::MarketPrices.read(wishes, currency: @currency)
      wishes
    end

    # The sort keeps each wish's place in the name order, which orders equal prices and the wishes with none (AC-2.2).
    def page_by_price
      wishes = loaded(ordered)
      @prices = Wish::MarketPrices.read(wishes, currency: @currency)
      sorted = wishes.each_with_index.sort_by { |wish, place| [ price_key(@prices.for(wish)&.reading), place ] }.map(&:first)
      sorted.drop(pagination.offset).first(PER_PAGE)
    end

    # The order of spec 124 decision 3 without its twin flag, so that equal amounts keep the name order; no price is last.
    def price_key(reading)
      return [ 1 ] unless reading

      [ 0, reading.fallback? ? 1 : 0, reading.currency, PRICE_DIRECTION * reading.cents ]
    end

    def loaded(scope) = scope.preload(:identity, entry: :set).to_a

    # Newest, else by name, which the market price order starts from: any printing before a printing of one name, then set code,
    # collector number by value and then text, language, finish ("any" is NULL, which sorts first), the oldest and the id.
    def ordered
      wishes = Wish.arel_table
      return matching.order(wishes[:created_at].desc, wishes[:id].desc) if sort == "newest"

      entries = Catalog::Entry.arel_table
      matching.order(CARD_NAME.asc, Arel.sql("wishes.catalog_entry_id IS NOT NULL"), Catalog::Set.arel_table[:code].asc,
        Catalog::Entry::NUMBER_HAS_DIGITS_FIRST, Catalog::Entry::NUMBER_VALUE, entries[:number].asc, entries[:language].asc,
        wishes[:finish].asc, wishes[:created_at].asc, wishes[:id].asc)
    end

    def row(wish, shown, owned)
      printing = wish.entry || shown[wish.catalog_identity_id]
      Row.new(wish:, printing:, name: wish.card_name, owned: owned.fetch(wish.id), market: @prices.for(wish))
    end
end
