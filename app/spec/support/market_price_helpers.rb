# Builders for the specs that read a market price (spec 101): a price seeded as a daily refresh would have left it, and
# the finished run that dates it. They write through `PriceSource.sync!` and the prices tables, never through the fake
# price source, so the reader finds what a real refresh would have stored. Builds on `PriceRefreshHelpers#series_row`.
#
# @api private
module MarketPriceHelpers
  # The current price of one printing in one series, and its history row; the source's row and the series' row are
  # created if they don't exist.
  #
  # @param entry [Catalog::Entry] the printing
  # @param cents [Integer] the price in minor units
  # @param finish [String]
  # @param currency [String] an ISO 4217 code
  # @param kind [String]
  # @param source [Class] a class that implements `Prices::Sources`
  # @param on [Date] the day the price was written
  # @return [CurrentPrice]
  def seed_market_price(entry, cents, finish: "nonfoil", currency: "USD", kind: "market", source: MTG::Scryfall::PriceQuotes, on: Date.new(2026, 11, 12))
    series = Prices::Sources::Series.new(finish:, currency:, kind:)
    keys = { catalog_entry_id: entry.id, price_source_id: PriceSource.sync!(source).id, price_series_id: series_row(series).id }
    CurrentPrice.insert_all!([ keys.merge(cents:, reported_on: on, changed_on: on) ])
    PriceChange.insert_all!([ keys.merge(recorded_on: on, cents:) ])
    CurrentPrice.find(keys.values_at(:catalog_entry_id, :price_source_id, :price_series_id))
  end

  # A refresh run that read the source's file of a day, which is what a price is "as of".
  #
  # @param on [Date] the day of the file
  # @param source [Class] a class that implements `Prices::Sources`
  # @param languages [String] the comma-joined language set the run read
  # @param status [String] a status of the table
  # @return [PriceRefreshRun]
  def finish_price_run(on:, source: MTG::Scryfall::PriceQuotes, languages: "en", status: "finished")
    stamp = Time.utc(on.year, on.month, on.day, 10)
    PriceRefreshRun.create!(price_source: PriceSource.sync!(source), run_on: on, source_version: "default-cards-#{on.strftime('%Y%m%d')}100000",
                            languages:, status:, started_at: stamp, finished_at: stamp)
  end

  # Takes a source out of `Prices.sources` for this example, so a page sees a type with no source; it is put back after.
  #
  # @param key [String] the key the source is registered under
  # @return [String, nil] the class name it was registered as
  def unregister_price_source(key = "scryfall")
    (@unregistered_price_sources ||= {})[key] = Prices.sources.delete(key)
  end
end

RSpec.configure do |config|
  config.include MarketPriceHelpers
  config.after do
    next unless @unregistered_price_sources

    @unregistered_price_sources.each { |key, class_name| Prices.sources[key] = class_name if class_name }
  end
end
