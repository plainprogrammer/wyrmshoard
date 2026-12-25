# The printings whose history the tracked level records (spec 119 decision 6, spec 125): what the named parts of `PARTS` answer,
# and each of those printings' twin (`Prices::Twins`), so history exists for the price a collector is shown. A printing
# stays in the set beside its twin.
#
# A part is one reason to track: a name, and a callable that is given a collectible type and answers the catalog entry
# ids of that type it wants tracked. It may answer an id another part answers, and it may expand a card into several
# printings. It reads the primary database and writes nothing. To add a part, add its name and callable to `PARTS`;
# twins of what it answers follow with no other change.
#
# @see file:prices.md
module Prices::TrackedPrintings
  # The named parts of the tracked set, each answering catalog entry ids of one collectible type.
  PARTS = {
    owned: ->(collectible_type) do
      # Crosses accounts on purpose (spec 119 decision 8): the refresh has no `Current.account`, and what is owned by
      # anybody is what's tracked. Only the distinct printing of a lot is read, a key of the global catalog.
      Lot.where(catalog_entry_id: Catalog::Entry.where(collectible_type:).select(:id)).distinct.pluck(:catalog_entry_id)
    end,
    # The printings wishes name, and for a wish for any printing every searchable printing of its card, whatever finish
    # the wish names (spec 125).
    wished: ->(collectible_type) do
      # Crosses accounts on purpose, as `owned` does (spec 125, beside spec 119 decision 8). Only the printing and the card
      # of a wish are read, keys of the global catalog, and both as subqueries, so no list of them is bound.
      entries = Catalog::Entry.where(collectible_type:)
      named = Wish.where(catalog_entry_id: entries.select(:id)).distinct.pluck(:catalog_entry_id)
      cards = Wish.where(catalog_entry_id: nil).select(:catalog_identity_id)
      # A search for each wished card, through the catalog's index by card (spec 137), so the read grows with the wishes.
      # No index is named in the statement: a rename would then break every run (spec 125, Gate A).
      named + entries.searchable.where(catalog_identity_id: cards).pluck(:id)
    end
  }.freeze

  # The tracked set of one collectible type, as it is now. It reads the primary database across every account, so never
  # call it inside a transaction on the prices database. Needs no `Current.account`, writes and stores nothing, and its
  # cost grows with what the parts answer: the twins are looked up in slices of `Prices::Refresh::BATCH_SIZE` printings.
  #
  # @param collectible_type [String] a key of `Catalog.sources`
  # @return [Set<Integer>] catalog entry ids
  def self.ids(collectible_type)
    members = PARTS.values.flat_map { it.call(collectible_type) }.to_set
    members | twin_ids(collectible_type, members)
  end

  # The members are ordered by set before they are sliced for `Prices::Twins.find`, whose one statement has a cross
  # product of the sets and numbers asked: few sets to a slice keep it small.
  #
  # `NOT INDEXED` leaves SQLite only the primary key, as in `Prices::Refresh#each_covered_slice`. Left to itself it takes
  # the index on the type and reads every printing of it for each slice of members.
  def self.twin_ids(collectible_type, members)
    reference = Prices::Twins.reference_language(collectible_type)
    return [] unless reference

    read = Catalog::Entry.from("catalog_entries NOT INDEXED").where(collectible_type:).where.not(language: reference.code).select(*Prices::Twins::COLUMNS)
    foreign = members.each_slice(Prices::Refresh::BATCH_SIZE).flat_map { |ids| read.where(id: ids).to_a }
    foreign.sort_by(&:catalog_set_id).each_slice(Prices::Refresh::BATCH_SIZE).flat_map do |entries|
      Prices::Twins.find(entries, columns: Prices::Twins::COLUMNS).values.map(&:id)
    end
  end
  private_class_method :twin_ids
end
