# Collectible-agnostic catalog: what collectibles exist, fed by source
# adapters registered per collectible type in config/initializers/catalog.rb.
module Catalog
  mattr_accessor :sources, default: {}
  # Collecting vocabulary per collectible type: the name of a module registered in config/initializers/catalog.rb and asked
  # through `collecting_for`. A vocabulary must answer:
  #
  # - `conditions`: `{ key => [label, short label] }`, best first
  # - `finish_order`: every finish key it knows, in its order
  # - `finish_label(finish)`: a finish's name for people
  # - `special_finishes`: the finishes a list marks out
  # - `finishes_for(entry)`: the finishes of one printing, in that order
  # - `finishes_across(identity)`: the finishes the card's searchable printings come in, each once, in that order, empty when
  #   there are none. One statement that reads only the finishes, not whole printings: a card can have hundreds (spec 110
  #   decision 7).
  # - `finishes_by_entry(entry_ids)`: the finishes of many printings, given their entry ids, as a Hash from entry id to that
  #   printing's finishes in `finish_order`; a printing with no record is absent. One statement that reads only the ids and
  #   the finishes, and none for no id: a page asks it once per collectible type on it (spec 124 decision 8).
  # - `known_finishes`: every finish this instance knows for the collectible (spec 116 decision 5): its own (`finish_order`)
  #   and every one any of its catalog's printings lists, retired or not, each once, its own first in their order. One
  #   statement, no printing loaded: an import asks it once, whatever the file's size.
  # - `searchable_entries_with(identity, finish)`: the card's searchable printings (`Catalog::Entry.searchable`) that come in
  #   that finish, as a `Catalog::Entry` relation that the caller can still narrow by set (`in_set`), order (`newest_first`),
  #   count and page in the database; empty when none does (spec 117 decision 2).
  # - `languages`: `{ code => [name, markup tag or nil] }`, in listing order: the names of the language codes its printings
  #   carry, for people and for a page's `lang` attribute (spec 163). Empty when the collectible names none.
  #
  # It may also answer `category_name` and `formats` (`Catalog::Formats`), `deck_card` (`Catalog::DeckCards`), `deck_shape`
  # (`Catalog::DeckShape`), `deck_rules` (`Catalog::DeckChecks`) and `deck_build` (`Catalog::DeckBuild`).
  mattr_accessor :collecting, default: {}

  # Spec 023: the operator's choice to open catalog search and card pages to visitors. Off unless
  # WYRMS_HOARD_PUBLIC_CATALOG is 1, true, yes or on (decision 1); parsed once at boot (config/initializers/public_catalog.rb).
  PUBLIC_ENV = "WYRMS_HOARD_PUBLIC_CATALOG"
  TRUE_VALUES = %w[1 true yes on].freeze

  def self.public_in?(env) = TRUE_VALUES.include?(env.fetch(PUBLIC_ENV, "").to_s.strip.downcase)
  def self.public? = Rails.configuration.x.public_catalog == true

  def self.table_name_prefix = "catalog_"

  def self.source_class(collectible_type)
    sources.fetch(collectible_type) { raise ArgumentError, "unknown collectible type: #{collectible_type}" }.constantize
  end

  def self.source_for(collectible_type) = source_class(collectible_type).new

  def self.collecting_for(collectible_type)
    collecting.fetch(collectible_type) { raise ArgumentError, "unknown collectible type: #{collectible_type}" }.constantize
  end

  # What people call a type's catalog: the source's optional .title, or the type's own name.
  def self.title_for(collectible_type)
    source = source_class(collectible_type)
    source.respond_to?(:title) ? source.title : collectible_type.to_s.humanize
  end

  # The titles of the catalog types with no applied refresh yet (spec 015 glossary, "Loaded"), in one query; only
  # those +among+ the given types when asked (spec 025: the types an import file names).
  def self.unloaded_titles(among = sources.keys)
    types = sources.keys & among
    loaded = Catalog::RefreshRun.applied.where(collectible_type: types).distinct.pluck(:collectible_type)
    (types - loaded).sort.map { |collectible_type| title_for(collectible_type) }
  end

  def self.allowed_hosts = sources.values.flat_map { |name| name.constantize::ALLOWED_HOSTS }.uniq
end
