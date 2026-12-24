# Brings one source's history up to its current prices (spec 119 decision 5): for every printing and series asked, the
# latest history row of this source must say what the current price says, and where it doesn't, one row is written for
# the given day with the current price's cents, or none when there is no current price. Where there is neither a current
# price nor a history row, or they already agree, nothing is written; a price of 0 is a price, not a missing one.
#
# That one rule writes the first row of a newly covered printing, the row of one covered again after its price moved
# unrecorded, and repairs any day that recorded nothing. It reads and writes the prices database only, so which
# printings are covered is the caller's question (`Prices::Refresh`).
#
# @see file:prices.md
class Prices::HistoryCatchUp
  # The latest history row of each asked printing and series of one source, found through the table's primary key one
  # key at a time: the two lists are each one bound value, crossed in that order (`CROSS JOIN` holds SQLite to it), and
  # each key's latest day is one step into the key. Grouping the history instead would cost more every day it grows.
  LATEST = <<~SQL
    SELECT latest.catalog_entry_id, latest.price_series_id, latest.cents
    FROM json_each(?) AS entry
    CROSS JOIN json_each(?) AS series
    CROSS JOIN price_changes AS latest
    WHERE latest.catalog_entry_id = entry.value AND latest.price_source_id = ? AND latest.price_series_id = series.value
      AND latest.recorded_on = (SELECT MAX(recorded_on) FROM price_changes
                                WHERE catalog_entry_id = entry.value AND price_source_id = ? AND price_series_id = series.value)
  SQL
  private_constant :LATEST

  # @param source [PriceSource] whose current prices and history are compared; another source's are neither read nor
  #   written
  # @param series_ids [Array<Integer>] ids of `price_series`, the ones the source declares
  # @param on [Date] the day of the rows written; it must not be earlier than the source's latest history row, so that no
  #   row of an earlier day is rewritten (the refresh skips an older file)
  def initialize(source:, series_ids:, on:)
    @source = source
    @series_ids = series_ids
    @on = on
  end

  # Writes the rows the printings are owed, in one short transaction on the prices database: it reads the current prices
  # and the latest rows, and upserts on the history's key, so a row of the same day is replaced and a second call writes
  # nothing. It reads nothing of the primary and needs no `Current.account`. Its cost grows with the printings asked, so
  # a caller with many of them slices them.
  #
  # @param entry_ids [Array<Integer>] catalog entry ids
  # @return [Integer] the rows written
  def write!(entry_ids)
    return 0 if entry_ids.empty?

    PricesRecord.transaction do
      rows = owed(entry_ids)
      PriceChange.upsert_all(rows, unique_by: PriceChange.primary_key) if rows.any?
      rows.size
    end
  end

  private
    # The history rows to write: one for each key whose latest row disagrees with its current price. A key with no
    # history row agrees only with no current price; a latest row with no cents agrees only with no current price too.
    def owed(entry_ids)
      current = current_cents(entry_ids)
      latest = latest_cents(entry_ids)
      entry_ids.product(@series_ids).filter_map do |key|
        cents = current[key]
        next if latest.key?(key) ? latest[key] == cents : cents.nil?

        entry_id, series_id = key
        { catalog_entry_id: entry_id, price_source_id: @source.id, price_series_id: series_id, recorded_on: @on, cents: }
      end
    end

    def current_cents(entry_ids)
      by_key(CurrentPrice.where(price_source_id: @source.id, catalog_entry_id: entry_ids, price_series_id: @series_ids)
        .pluck(:catalog_entry_id, :price_series_id, :cents))
    end

    def latest_cents(entry_ids)
      by_key(PricesRecord.lease_connection.select_rows(LATEST, "PriceChange latest", [ entry_ids.to_json, @series_ids.to_json, @source.id, @source.id ]))
    end

    # [entry id, series id, cents] rows as cents by [entry id, series id].
    def by_key(rows) = rows.to_h { |entry_id, series_id, cents| [ [ entry_id, series_id ], cents ] }
end
