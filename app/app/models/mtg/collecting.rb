# How Magic cards are collected: finishes, conditions, the category name (spec 004 FR-6) and the deck formats with their zones
# (spec 062 decision 2, the extension side of `Catalog::Formats`).
module MTG::Collecting
  CATEGORY_NAME = "Magic: The Gathering"
  CONDITIONS = {
    "near_mint" => [ "Near mint", "NM" ], "lightly_played" => [ "Lightly played", "LP" ],
    "moderately_played" => [ "Moderately played", "MP" ], "heavily_played" => [ "Heavily played", "HP" ],
    "damaged" => [ "Damaged", "DMG" ]
  }.freeze
  SPECIAL_FINISHES = %w[foil etched].freeze
  FINISH_ORDER = %w[nonfoil foil etched].freeze

  # code => [name, markup tag, the code printed on a collector line], in the order of `MTG::Scryfall::Source::LANGUAGES`,
  # which is the order they are listed in (spec 163). Phyrexian has no markup tag; a language with no printed code is one
  # the collector line parser doesn't read.
  LANGUAGE_TABLE = {
    "en" => [ "English", "en", "EN" ], "es" => [ "Spanish", "es", "ES" ], "fr" => [ "French", "fr", "FR" ],
    "de" => [ "German", "de", "DE" ], "it" => [ "Italian", "it", "IT" ], "pt" => [ "Portuguese", "pt", "PT" ],
    "ja" => [ "Japanese", "ja", "JP" ], "ko" => [ "Korean", "ko", "KO" ], "ru" => [ "Russian", "ru", "RU" ],
    "zhs" => [ "Simplified Chinese", "zh-Hans", "CS" ], "zht" => [ "Traditional Chinese", "zh-Hant", "CT" ],
    "he" => [ "Hebrew", "he", nil ], "la" => [ "Latin", "la", nil ], "grc" => [ "Ancient Greek", "grc", nil ],
    "ar" => [ "Arabic", "ar", nil ], "sa" => [ "Sanskrit", "sa", nil ], "ph" => [ "Phyrexian", nil, nil ],
    "qya" => [ "Quenya", "qya", nil ]
  }.freeze
  # The codes printed on a collector line, to the catalog's: the one table `MTG::CollectorLine` reads them from.
  PRINTED_LANGUAGES = LANGUAGE_TABLE.filter_map { |code, (_, _, printed)| [ printed, code ] if printed }.to_h.freeze

  def self.category_name = CATEGORY_NAME
  def self.conditions = CONDITIONS
  def self.special_finishes = SPECIAL_FINISHES
  def self.finish_order = FINISH_ORDER
  def self.finish_label(finish) = finish.to_s.humanize

  # The languages' names and markup tags (spec 163; the contract is `Catalog.collecting`'s).
  #
  # @return [Hash{String => Array(String, String)}] code => [name, markup tag or nil], in listing order
  def self.languages = LANGUAGE_TABLE.transform_values { |row| row.first(2) }

  # The finishes one printing comes in (the contract is `Catalog.collecting`'s). Loads the printing's extension record when
  # the entry has none yet, one query.
  #
  # @param entry [Catalog::Entry]
  # @return [Array<String>] in {FINISH_ORDER}; empty when the printing lists none
  def self.finishes_for(entry)
    Catalog::Entry.preload_extensions([ entry ]) if entry.extension.nil?
    in_order(Array(entry.extension&.finishes))
  end

  # The finishes a card's searchable printings come in (spec 110 decision 7; the contract is `Catalog.collecting`'s). Plucks
  # the finishes only: a basic land has hundreds of printings.
  #
  # @param identity [Catalog::Identity]
  # @return [Array<String>] each once, in {FINISH_ORDER}; empty with no searchable printing
  def self.finishes_across(identity)
    searchable = Catalog::Entry.searchable.where(catalog_identity_id: identity.id)
    in_order(MTG::Printing.joins(:entry).merge(searchable).pluck(:finishes).flatten.uniq)
  end

  # The finishes of many printings, by entry id (spec 124 decision 8; the contract is `Catalog.collecting`'s). Plucks the id
  # and the finishes only: the wish list asks about every printing of its any-printing wishes, so whole records are too much.
  #
  # @param entry_ids [Array<Integer>]
  # @return [Hash{Integer => Array<String>}] each list in {FINISH_ORDER}; a printing with no extension record is absent
  def self.finishes_by_entry(entry_ids)
    return {} if entry_ids.empty?

    MTG::Printing.where(catalog_entry_id: entry_ids).pluck(:catalog_entry_id, :finishes)
      .to_h { |entry_id, finishes| [ entry_id, in_order(Array(finishes)) ] }
  end

  # The finishes this instance knows for Magic (spec 116 decision 5; the contract is `Catalog.collecting`'s). One statement
  # over every printing, retired or not: a stored wish is never revalidated, so a finish a printing lost is still known while
  # any printing lists it.
  #
  # @return [Array<String>] each once, {FINISH_ORDER} first, then any other by name
  def self.known_finishes = in_order(FINISH_ORDER | MTG::Printing.distinct.pluck(:finishes).flatten.compact)

  # Whether a printing comes in the bound finish. Correlated on the entry, so only the rows the relation already narrowed to
  # one card are visited.
  HAS_FINISH = "EXISTS (SELECT 1 FROM mtg_printings, json_each(mtg_printings.finishes) AS printed " \
    "WHERE mtg_printings.catalog_entry_id = catalog_entries.id AND printed.value = ?)"

  # A card's searchable printings that come in a finish (spec 117 decision 2; the contract is `Catalog.collecting`'s). Runs
  # no query until the relation is read.
  #
  # @param identity [Catalog::Identity]
  # @param finish [String] a finish key
  # @return [ActiveRecord::Relation<Catalog::Entry>]
  def self.searchable_entries_with(identity, finish)
    Catalog::Entry.searchable.where(catalog_identity_id: identity.id).where(HAS_FINISH, finish)
  end

  # @api private
  def self.in_order(finishes) = finishes.sort_by { |finish| [ FINISH_ORDER.index(finish) || FINISH_ORDER.size, finish ] }
  private_class_method :in_order

  # The deck formats, in the order the New deck page lists them. Casual is the default. Every format has the Considering zone the
  # core asks for (`Catalog::Formats::CONSIDERING`); Commander's own zone comes first.
  FORMATS = begin
    zone = ->(key, name) { Catalog::Formats::Zone.new(key:, name:) }
    constructed = [ zone.("main", "Main"), zone.("sideboard", "Sideboard"), zone.("considering", "Considering") ].freeze
    commander = [ zone.("commander", "Commander"), zone.("main", "Main"), zone.("considering", "Considering") ].freeze
    [
      [ "casual", "Casual", constructed, true ], [ "standard", "Standard", constructed, false ], [ "pioneer", "Pioneer", constructed, false ],
      [ "modern", "Modern", constructed, false ], [ "legacy", "Legacy", constructed, false ], [ "vintage", "Vintage", constructed, false ],
      [ "pauper", "Pauper", constructed, false ], [ "commander", "Commander", commander, false ]
    ].map { |key, name, zones, default| Catalog::Formats::Format.new(key:, name:, zones:, default:) }.freeze
  end

  # The deck formats this collectible registers with the core's seam, with each format's zones in order.
  #
  # @return [Array<Catalog::Formats::Format>]
  def self.formats = FORMATS

  # The deck formats whose rules the catalog stores a legality for: Scryfall's legality key is the format's own key, so the
  # deck's key reads the printing's `legalities` directly. Casual has no rules, so it has no entry here and no marker.
  LEGALITY_FORMATS = %w[standard pioneer modern legacy vintage pauper commander].freeze

  # The deck page's answer for one card (spec 066, the extension side of `Catalog::DeckCards`): the group of its first face's
  # type line, the marker word for the deck's format and whether the `deck_cost` partial draws its cost. Reads the loaded
  # extension record only, so no query runs per card.
  #
  # @param entry [Catalog::Entry] a printing with `extension` loaded (`Catalog::Entry.preload_extensions`)
  # @param format_key [String] the deck's stored format key
  # @return [Catalog::DeckCards::Answer]
  def self.deck_card(entry, format_key)
    printing = entry.extension
    face = printing&.faces&.first
    position = MTG::DeckGroups.position(face&.dig("type_line"))
    Catalog::DeckCards::Answer.new(group: MTG::DeckGroups.group_name(position), position:,
      legality: deck_legality(printing, face, format_key), costed: !printing.nil?)
  end

  # The deck page's shape panel for Magic (spec 069, the extension side of `Catalog::DeckShape`): the figures of the Commander
  # and Main zones and the partial that draws them. See {MTG::DeckShape} for the rules and the one statement it runs.
  #
  # @param zones [Array<Deck::Page::Zone>] `Deck::Page#zones`
  # @return [Catalog::DeckShape::Answer, nil] nil when the deck has no Commander or Main zone
  def self.deck_shape(zones)
    figures = MTG::DeckShape.build(zones) or return

    Catalog::DeckShape::Answer.new(partial: "mtg/deck_shapes/parts", figures:, scope: figures.scope, facts: figures.facts,
      mini: "mtg/deck_shapes/mini", average: figures.average_text)
  end

  # Build mode's counted zone and targets (spec 173, the extension side of `Catalog::DeckBuild`). See `MTG::DeckBuild`.
  #
  # @param format_key [String] the deck's stored format key
  # @param zone_counts [Hash{String => Integer}] the cards of each zone
  # @return [Catalog::DeckBuild::Answer]
  def self.deck_build(format_key, zone_counts) = MTG::DeckBuild.for(format_key.to_s, zone_counts)

  # The deck checks' rules for one format (spec 079, the extension side of `Catalog::DeckChecks`): size and copy limits.
  # See `MTG::DeckRules`.
  #
  # @param format_key [String] the deck's stored format key
  # @return [Catalog::DeckChecks::Rules, nil] nil for casual and for a key with no rules
  def self.deck_rules(format_key) = MTG::DeckRules.for(format_key.to_s)

  # A printing with no extension record or no face data is not judged: it has no card data to be a legal or a banned card,
  # so it gets no marker (spec 066 AC-6.6).
  # @api private
  def self.deck_legality(printing, face, format_key)
    return unless printing && face && LEGALITY_FORMATS.include?(format_key)

    status = printing.legalities.fetch(format_key, "not_legal")
    MTG::Legality.word(status) unless status == "legal"
  end
  private_class_method :deck_legality
end
