# The printings a collector may say they got for a wish for any printing (spec 117 decision 2): the card's searchable
# printings, those that come in the wish's finish when it names one, newest first, a page at a time, with a set filter.
# Filtered, ordered, counted and paged in the database, so only the page's printings are loaded. Reads only.
#
# For a wish for any printing; a printing wish settles its own (decision 3). The card's collectible type needs a registered
# vocabulary when the wish names a finish.
class Wish::PrintingChoices
  PER_PAGE = 12 # as the card's printings page

  # @return [Catalog::Identity] the wish's card
  attr_reader :identity

  # @param wish [Wish]
  # @param set_code [String, nil] the set filter; one that isn't a set of the choices reads as no filter
  # @param page [String, nil] read as `Catalog::Pagination` reads it
  def initialize(wish:, set_code: nil, page: nil)
    @identity = wish.identity
    @finish = wish.finish
    @requested_set = set_code
    @requested_page = page
  end

  # Whether there is any choice at all, whatever the set filter. One query.
  #
  # @return [Boolean]
  def any? = choices.exists?

  # The sets the choices are in, for the Set select, whatever the filter. One query, once.
  #
  # @return [Array<Catalog::Set>] newest first
  def sets = @sets ||= Catalog::Set.where(id: choices.select(:catalog_set_id)).newest_first.to_a

  # The set filter in force.
  #
  # @return [String, nil] the code of one of {#sets}, or nil for all sets
  def set_code = sets.find { it.code == @requested_set }&.code

  # How many choices the set filter keeps, over all pages. One query, once.
  #
  # @return [Integer]
  def total_count = @total_count ||= filtered.count

  # The requested page within the filtered choices, clamped as the catalog's pages are.
  #
  # @return [Catalog::Pagination]
  def pagination
    @pagination ||= Catalog::Pagination.for(total_count:, requested_page: @requested_page, per_page: PER_PAGE)
  end

  # The requested page of the filtered choices.
  #
  # @return [Array<Catalog::Entry>] at most `PER_PAGE`, newest first, `set` loaded
  def entries
    @entries ||= filtered.newest_first.preload(:set).offset(pagination.offset).limit(PER_PAGE).to_a
  end

  # The choice a request names. One query, none for a blank key.
  #
  # @param external_key [String, nil]
  # @return [Catalog::Entry, nil] the printing when it is one of the choices, whatever the set filter
  def find(external_key)
    choices.find_by(external_key:) if external_key.present?
  end

  private
    def choices
      return identity.entries.searchable unless @finish

      Catalog.collecting_for(identity.collectible_type).searchable_entries_with(identity, @finish)
    end

    def filtered = choices.in_set(set_code)
end
