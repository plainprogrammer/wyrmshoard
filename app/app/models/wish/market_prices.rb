# The market price each of a set of wishes shows, read once through `Prices::Reader` (spec 124 decisions 1 to 4 and 8).
#
# A controller's object builds it before the page renders. It takes the currency as an argument and never reads
# `Current.account`, and it reads whatever wishes it is handed, so the caller scopes them to an account. It runs a fixed
# number of statements however many wishes or printings there are: the searchable printings of the any-printing wishes, the
# finishes of the printings that need them (one statement for each collectible type) and the reader's own. No statement
# reaches across the two database files, and only a printing's finishes are read of its extension record. It writes nothing
# and makes no network call.
#
# @see file:collection-and-lots.md
class Wish::MarketPrices
  # What one wish's row says: the price (a `Prices::Reading`, nil for "No market price"), whether it reads "from", and whether
  # it is tagged "At or under your price".
  Shown = Data.define(:reading, :from, :at_or_under) do
    # Whether the row reads "from".
    #
    # @return [Boolean] whether the wish leaves the printing or the finish open
    def from? = from
    # Whether the row is tagged.
    #
    # @return [Boolean] whether the price is at or under what the collector would pay
    def at_or_under? = at_or_under
  end

  # What the note under the list reads (`collections/_price_note`).
  Summary = Data.define(:notes, :loaded) do
    # Whether a date can be told for the prices.
    #
    # @return [Boolean] whether every source asked has a finished refresh
    def loaded? = loaded
  end

  # Reads every price the wishes ask for.
  #
  # @param wishes [Array<Wish>] with `identity` and `entry` loaded
  # @param currency [String] an ISO 4217 code
  # @return [Wish::MarketPrices] with every statement run, and none for no wish of a type with a price source
  def self.read(wishes, currency:) = new(wishes, currency)

  private_class_method :new

  # What one wish's row says about the market price. A lookup: it runs no statement.
  #
  # @param wish [Wish] one of those read
  # @return [Wish::MarketPrices::Shown, nil] nil when the wish's collectible type has no price source
  def for(wish) = @shown[wish.id]

  # The facts of the note under the list. It runs no statement.
  #
  # @param wishes [Array<Wish>] the wishes a page shows, among those read
  # @return [Wish::MarketPrices::Summary, nil] the note's facts from those rows alone, since a price read for another row is
  #   not on the page (spec 124 decision 6); nil when none has a price source
  def summary(wishes)
    shown = wishes.filter_map { self.for(it) }
    return if shown.empty?

    Summary.new(notes: shown.filter_map { it.reading&.note }.uniq, loaded: @reader.loaded?)
  end

  private
    # @param wishes [Array<Wish>]
    # @param currency [String]
    def initialize(wishes, currency)
      priced = priced_types(wishes)
      wishes = wishes.select { priced.include?(it.identity.collectible_type) }
      printings = searchable_printings(wishes)
      finishes = finishes_of(wishes, printings)
      asked = printings_to_ask(printings, finishes)
      pairs = wishes.to_h { [ it, pairs_of(it, asked, finishes) ] }
      @reader = Prices::Reader.read(pairs.values.flatten(1).uniq, currency:)
      @shown = pairs.to_h { |wish, its| [ wish.id, shown_for(wish, its) ] }
    end

    def priced_types(wishes) = wishes.map { it.identity.collectible_type }.uniq.select { Prices.sources_for(it).any? }

    # The searchable printings of the cards wished in any printing, one statement, each with only what the twin rule reads.
    def searchable_printings(wishes)
      identity_ids = wishes.reject(&:catalog_entry_id).map(&:catalog_identity_id).uniq
      return [] if identity_ids.empty?

      Catalog::Entry.searchable.where(catalog_identity_id: identity_ids).select(*Prices::Twins::COLUMNS, :catalog_identity_id).to_a
    end

    # The finishes of the printings that decision 1 needs them for, by entry id: one statement for each collectible type.
    def finishes_of(wishes, printings)
      needed = wishes.select { it.catalog_entry_id && it.finish.nil? }.map(&:entry) + printings
      needed.group_by(&:collectible_type).reduce({}) do |found, (type, entries)|
        found.merge(Catalog.collecting_for(type).finishes_by_entry(entries.map(&:id).uniq))
      end
    end

    # The printings an any-printing wish of each card asks, each with the finishes to ask it for, by card id.
    def printings_to_ask(printings, finishes)
      printings.group_by(&:catalog_identity_id).transform_values do |of_card|
        of_card.group_by { [ it.catalog_set_id, it.number, it.kind ] }.values.flat_map { asked_of(it, finishes) }
      end
    end

    # Of the printings of one card, set, number and kind. Where the type's prices are read through a reference language, a
    # printing of another language beside one of that language is left out, since it would only read that printing's price,
    # and the one of the reference language is asked for the finishes of all of them (spec 124 decision 2).
    def asked_of(same, finishes)
      reference = Prices::Twins.reference_language(same.first.collectible_type)
      kept = reference ? same.select { it.language == reference.code } : []
      return same.map { [ it, finishes.fetch(it.id, []) ] } if kept.empty?

      every = same.flat_map { finishes.fetch(it.id, []) }.uniq
      kept.map { [ it, every ] }
    end

    # The `[entry, finish]` pairs one wish asks about (spec 124 decision 1). A named printing's named finish is asked whether
    # the printing still lists it or not; an any-printing wish asks only listed finishes.
    def pairs_of(wish, asked, finishes)
      return (wish.finish ? [ wish.finish ] : finishes.fetch(wish.catalog_entry_id, [])).map { [ wish.entry, it ] } if wish.catalog_entry_id

      asked.fetch(wish.catalog_identity_id, []).flat_map do |entry, listed|
        (wish.finish ? listed & [ wish.finish ] : listed).map { [ entry, it ] }
      end
    end

    def shown_for(wish, pairs)
      lowest = pairs.filter_map { |entry, finish| @reader.reading(entry, finish) }.min_by { order_of(it) }
      Shown.new(reading: lowest, from: wish.catalog_entry_id.nil? || wish.finish.nil?, at_or_under: at_or_under?(wish, lowest))
    end

    # Spec 124 decision 3: the currency asked for first, then by currency code, so amounts of two currencies are never
    # compared; then the amount; then a printing's own price before a twin's, so the twin's tag shows only when the price is
    # really another printing's.
    def order_of(reading) = [ reading.fallback? ? 1 : 0, reading.currency, reading.cents, reading.twin ? 1 : 0 ]

    # A price in another currency than the one asked for never tags: nothing is converted (spec 124 decision 4).
    def at_or_under?(wish, reading)
      return false if reading.nil? || reading.fallback? || wish.max_price_cents.nil?

      reading.cents <= wish.max_price_cents
    end
end
