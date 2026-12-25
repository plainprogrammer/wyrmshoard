# One page of an account's wish list, filtered and sorted (spec 110 decisions 5, 6 and 11). Sorting, filtering and paging are
# SQL; the page's printings, owned counts and market prices (`Wish::MarketPrices`, spec 124 decision 8) are each read once, so
# the statements don't grow with the rows.
#
# @see file:collection-and-lots.md
class Wish::List
  PER_PAGE = 120 # as the collection's pages (spec 110 decision 11)
  SORTS = %w[name newest].freeze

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
  # @return [String] "name" or "newest"
  attr_reader :sort

  # @param account [Account] whose list it is
  # @param currency [String] the ISO 4217 code prices are read in (spec 124 FR-1)
  # @param query [String, nil]
  # @param sort [String, nil] "newest", anything else for the name order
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

  # The requested page's rows in the chosen order, each with the wish's card, printing, set and market price.
  #
  # @return [Array<Row>] at most `PER_PAGE`
  def rows
    @rows ||= begin
      wishes = ordered.preload(:identity, entry: :set).offset(pagination.offset).limit(PER_PAGE).to_a
      shown = Wish::ShownPrintings.for(wishes.reject(&:catalog_entry_id).map(&:catalog_identity_id))
      owned = Wish::OwnedCounts.for(@account, wishes)
      @prices = Wish::MarketPrices.read(wishes, currency: @currency)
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

    # Name: any printing before a printing of one name, then set code, collector number by value and then text, language,
    # finish ("any" is NULL, which sorts first), the oldest and the id.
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
