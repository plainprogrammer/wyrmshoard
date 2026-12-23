# Reads the market prices a page shows, from the prices database by printing id, in a fixed number of statements whatever
# the page holds (spec 101 decision 1, FR-1). A controller builds it with `.read` from the page's `[entry, finish]`
# pairs; a view only looks readings up and runs no statement.
#
# `.read` runs at most five statements: (1) the twins of the printings, from the primary database (spec 101 decision 5),
# one `catalog_set_id IN … AND number IN … AND language IN …` statement on the composite index, narrowed in Ruby to the
# exact set, number and kind, and left out when no printing needs a twin; then, in the prices database, (2) the `CurrentPrice` rows of the printings by `catalog_entry_id`, (3) the `PriceSource`
# rows of the sources the pairs' collectible types offer, (4) the `PriceSeries` rows and (5) the latest finished run of
# each source, in one statement. It runs none for an empty `wants` or for pages whose types offer no source, and a
# statement whose input is empty (no source row, so no run to look for) is left out. No statement joins, attaches or
# subqueries across the two files: printing ids travel as plain values, and a price row naming a printing the page didn't
# ask about is never read. Nothing is read once `.read` returns: `#reading`, `#offered?`, `#loaded?` and `#notes` are
# lookups.
#
# It takes the currency to show as an argument and never reads `Current.account`, so a job or another page can use it.
# It writes nothing and makes no network call. Which price a pair shows: the entry's collectible type's sources in key
# order (`Prices.sources_for`), the first with a price wins and two are never blended; a price row of a source this build
# doesn't register, or of a series the source's class no longer declares, is never read; the currency shown is the asked
# one when some series the source declares has it, else the source's first declared currency (nothing is converted, and
# a missing price in the asked currency is not replaced by one in another when the source has the asked one). A printing
# of a language other than its type's first source's `reference_language` reads the price of its twin, the printing of
# that language with the same set, number and kind (retired or not; an active one first, then the lowest id), or its own
# price when it has none; the twin's price replaces the printing's, whatever the printing's own row holds. A price
# is current as of the source's latest finished run, so a source with no finished run, an entry whose language that run
# didn't read, a price of 0 cents and a pair with no finish have no reading (spec 101 decisions 2, 4, 6 and 7).
#
# @see file:prices.md
class Prices::Reader
  # One source line of a page: which series it names, who says so, as of when, and the currency shown and asked for. The
  # `label` is the series label alone; the helper writes "<label> via <source name>" and the currency sentence.
  Note = Data.define(:label, :source_name, :source_url, :attribution, :as_of, :currency, :asked_currency)

  # Loads every reading the pairs ask for.
  #
  # Runs at most five statements (the class's comment says which) and none for an empty `wants`. Needs no
  # `Current.account`, writes nothing and is safe to call twice.
  #
  # @param wants [Enumerable<Array(Catalog::Entry, String, nil)>] the page's entry and finish pairs; a nil finish is
  #   asked about and given no reading
  # @param currency [String] the ISO 4217 code of the currency to show
  # @return [Prices::Reader] with at most five statements run, and none for an empty `wants`
  def self.read(wants, currency:) = new(wants, currency)

  private_class_method :new

  # The price of one asked pair.
  #
  # @param entry [Catalog::Entry]
  # @param finish [String, nil]
  # @return [Prices::Reading, nil] nil for a pair that was not asked or has no price; runs no statement
  def reading(entry, finish) = @readings[[ entry.id, finish ]]

  # Whether some asked pair's collectible type has a registered price source.
  #
  # @return [Boolean]
  def offered? = @offering.any?

  # Whether every offering source has a finished refresh, so a date can be told. A page that offers no source has nothing
  # waiting to be loaded, so it answers true: ask `#offered?` first. A page that mixes types answers false unless every
  # offering source has a finished run.
  #
  # @return [Boolean]
  def loaded? = @loaded

  # The page's source lines.
  #
  # @return [Array<Prices::Reader::Note>] distinct, in the order the pairs were asked
  attr_reader :notes

  private
    # @param wants [Enumerable<Array(Catalog::Entry, String, nil)>]
    # @param currency [String]
    def initialize(wants, currency)
      @currency = currency
      @readings = {}
      @notes = []
      pairs = wants.to_a.select { |entry, _finish| entry.id }
      @sources_by_type = pairs.map { |entry, _finish| entry.collectible_type }.uniq.index_with { |type| Prices.sources_for(type) }
      @offering = @sources_by_type.values.flatten.uniq
      @loaded = true
      return if @offering.empty?

      load_stored_rows(pairs)
      @loaded = @offering.all? { |source| @runs.key?(source_row(source)&.id) }
      read_pairs(pairs.select { |entry, _finish| @sources_by_type.fetch(entry.collectible_type).any? })
    end

    # Statements 1 to 5.
    def load_stored_rows(pairs)
      @twins = find_twins(pairs.map(&:first).uniq(&:id))
      entry_ids = (pairs.map { |entry, _finish| entry.id } + @twins.values.map(&:id)).uniq
      @prices = CurrentPrice.where(catalog_entry_id: entry_ids).pluck(:catalog_entry_id, :price_source_id, :price_series_id, :cents)
        .to_h { |entry_id, source_id, series_id, cents| [ [ entry_id, source_id, series_id ], cents ] }
      @source_rows = PriceSource.where(key: @offering.map(&:key)).index_by(&:key)
      @series_ids = PriceSeries.pluck(:id, :finish, :currency, :kind).to_h { |id, finish, currency, kind| [ [ finish, currency, kind ], id ] }
      @runs = @source_rows.empty? ? {} : PriceRefreshRun.latest_finished(@source_rows.values.map(&:id))
    end

    def read_pairs(pairs)
      pairs.each do |entry, finish|
        next if finish.nil?

        @readings[[ entry.id, finish ]] ||= @sources_by_type.fetch(entry.collectible_type).lazy.filter_map { |source| reading_from(source, entry, finish) }.first
      end
      @notes = @readings.values.compact.map { |reading| Note.new(**reading.to_h.slice(*Note.members)) }.uniq
    end

    # The language an entry type's prices are read through another printing for, from its first source (spec 101
    # decision 5), or nil when that source prices each language itself.
    def reference_language(collectible_type) = @sources_by_type.fetch(collectible_type).first&.reference_language

    # Statement 1: the twin of each entry that needs one, by entry id. The statement asks for the sets, numbers and
    # languages together (an `OR` of exact pairs would grow with the page and lose the index), so its rows are a cross
    # product that is narrowed here to the exact set, number, kind and language.
    def find_twins(entries)
      needing = entries.select { |entry| (reference = reference_language(entry.collectible_type)) && reference.code != entry.language }
      return {} if needing.empty?

      candidates = Catalog::Entry.where(catalog_set_id: needing.map(&:catalog_set_id).uniq, number: needing.map(&:number).uniq,
                                        language: needing.map { |entry| reference_language(entry.collectible_type).code }.uniq)
      by_identity = candidates.group_by { |twin| [ twin.catalog_set_id, twin.number, twin.kind, twin.language ] }
      needing.filter_map do |entry|
        twin = by_identity[[ entry.catalog_set_id, entry.number, entry.kind, reference_language(entry.collectible_type).code ]]&.min_by { |candidate| [ candidate.retired? ? 1 : 0, candidate.id ] }
        [ entry.id, share_set(twin, entry) ] if twin
      end.to_h
    end

    # The twin shares the entry's set, so a page that already holds the set reads the twin's with no statement. Never loads it.
    def share_set(twin, entry)
      twin.association(:set).target = entry.association(:set).target if entry.association(:set).loaded?
      twin
    end

    def source_row(source) = @source_rows[source.key]

    # The reading one source gives a pair, or nil when its stored rows say none.
    def reading_from(source, entry, finish)
      row = source_row(source)
      run = row && @runs[row.id]
      twin = @twins[entry.id] if source.reference_language == reference_language(entry.collectible_type)
      priced = twin || entry
      return unless run&.run_on && run.languages.to_s.split(",").include?(priced.language)

      shown = shown_currency(source)
      source.series.each do |series|
        next unless series.finish == finish && series.currency == shown

        cents = @prices[[ priced.id, row.id, @series_ids[[ series.finish, series.currency, series.kind ]] ]]
        return build_reading(source, row, run, series, cents, twin) if cents&.positive?
      end
      nil
    end

    def build_reading(source, row, run, series, cents, twin)
      Prices::Reading.new(cents:, currency: series.currency, asked_currency: @currency, label: source.series_label(series), source_name: row.name,
                          source_url: https_address(row.attribution_url), attribution: row.attribution, as_of: run.run_on, twin:, twin_name: twin && source.reference_language.name)
    end

    # The currency a source answers in: the asked one when a series it declares has it, else its first declared one.
    def shown_currency(source)
      declared = source.series.map(&:currency)
      declared.include?(@currency) ? @currency : declared.first
    end

    # The address only when it is an https one, so a page never links to another scheme.
    def https_address(address)
      uri = URI.parse(address.to_s)
      address if uri.is_a?(URI::HTTPS) && uri.host.present?
    rescue URI::InvalidURIError
      nil
    end
end
