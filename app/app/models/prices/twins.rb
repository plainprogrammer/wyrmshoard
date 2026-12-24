# The twin rule (spec 101 decision 5): which printing a price of another language is read through. Its one home, so the
# price a page shows and the history that is recorded are for the same printing (spec 119 decision 7).
#
# A twin is the printing of the reference language with the same set, number and kind, retired or not; an active one
# comes first, then the lowest id. The reference language is that of the first source of the printing's collectible type.
#
# @see file:prices.md
module Prices::Twins
  # All the rule reads of a candidate, and `retired_at` to prefer an active one, for a caller that doesn't need whole
  # records (spec 119 decision 7).
  COLUMNS = %i[id collectible_type catalog_set_id number kind language retired_at].freeze

  # The language a type's prices are read through another printing for, from its first source.
  #
  # @param collectible_type [String] a key of `Catalog.sources`
  # @return [Prices::Sources::Language, nil] nil when that source prices each language itself, or the type has no source;
  #   runs no query
  def self.reference_language(collectible_type) = Prices.sources_for(collectible_type).first&.reference_language

  # The twin of each printing that has one. It reads the primary database, so never call it inside a transaction on the
  # prices database. Needs no `Current.account` and writes nothing.
  #
  # Runs one statement however many printings are asked, and none when no printing needs a twin. That statement's bound
  # values grow with the printings, so a caller with many of them slices them.
  #
  # @param entries [Array<#id, #collectible_type, #catalog_set_id, #number, #kind, #language>] printings, such as
  #   `Catalog::Entry` records
  # @param columns [Array<Symbol>, nil] what to select of a twin, such as `COLUMNS`; nil loads whole records
  # @return [Hash{Integer => Catalog::Entry}] the twin by the asked printing's id; a printing of the reference language,
  #   of a type with no reference, or with no twin is left out
  def self.find(entries, columns: nil)
    references = entries.map(&:collectible_type).uniq.index_with { reference_language(it) }
    needing = entries.select { |entry| (reference = references[entry.collectible_type]) && reference.code != entry.language }
    return {} if needing.empty?

    # The statement asks for the sets, numbers and languages together (an `OR` of exact pairs would grow with the page
    # and lose the index), so its rows are a cross product that is narrowed here to the exact set, number, kind and language.
    candidates = Catalog::Entry.where(catalog_set_id: needing.map(&:catalog_set_id).uniq, number: needing.map(&:number).uniq,
                                      language: needing.map { references.fetch(it.collectible_type).code }.uniq)
    candidates = candidates.select(*columns) if columns
    by_identity = candidates.group_by { |twin| [ twin.catalog_set_id, twin.number, twin.kind, twin.language ] }
    needing.filter_map do |entry|
      twin = by_identity[[ entry.catalog_set_id, entry.number, entry.kind, references.fetch(entry.collectible_type).code ]]&.min_by { [ it.retired? ? 1 : 0, it.id ] }
      [ entry.id, twin ] if twin
    end.to_h
  end
end
