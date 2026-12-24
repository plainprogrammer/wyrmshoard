# The printing a wish for any printing is shown with (spec 110 decision 5): the newest English searchable printing, else the
# newest searchable one, else the newest of any. "Newest" is the catalog's newest-first order (`Catalog::Entry.newest_first`),
# restated here because a window needs it inside its partition; a change to that order changes this one.
#
# The pick is made in SQL, so a card with hundreds of printings loads one of them.
#
# @see file:collection-and-lots.md
module Wish::ShownPrintings
  # The shown printing of each card.
  #
  # @param identity_ids [Array<Integer>]
  # @return [Hash{Integer => Catalog::Entry}] by card id, each with `set` loaded; no key for a card with no printing. Two
  #   statements whatever the number of cards and printings, and none for no card.
  def self.for(identity_ids)
    return {} if identity_ids.empty?

    ranked = Catalog::Entry.joins(:set).where(catalog_identity_id: identity_ids).select(:id, position)
    first = Catalog::Entry.from(ranked, :ranked).where(ranked: { position: 1 }).select("ranked.id")
    Catalog::Entry.where(id: first).preload(:set).index_by(&:catalog_identity_id)
  end

  # A printing's place among its card's printings, 1 for the one shown.
  #
  # @return [Arel::Nodes::As]
  # @api private
  def self.position
    entries = Catalog::Entry.arel_table
    searchable = entries[:retired_at].eq(nil).and(entries[:kind].eq(Catalog::Entry::PRIMARY_KIND))
    tier = Arel::Nodes::Case.new.when(searchable.and(entries[:language].eq("en"))).then(0).when(searchable).then(1).else(2)
    window = Arel::Nodes::Window.new.partition(entries[:catalog_identity_id]).order(tier.asc, entries[:released_on].desc,
      Catalog::Set.arel_table[:code].asc, Catalog::Entry::NUMBER_HAS_DIGITS_FIRST, Catalog::Entry::NUMBER_VALUE,
      entries[:number].asc, entries[:language].asc, entries[:id].asc)
    Arel::Nodes::NamedFunction.new("ROW_NUMBER", []).over(window).as("position")
  end
  private_class_method :position
end
