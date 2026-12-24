# How large the prices database is, for a run's record (spec 111 decision 8). Sizes are by pages as the connection sees
# them, because the main file lags behind committed pages until the write-ahead log is checkpointed.
#
# @see file:prices.md
module Prices::DatabaseSize
  # Reads the sizes. It counts the rows of the two large tables, which reads them whole; call it outside a transaction.
  #
  # @return [Hash{Symbol => Integer, nil}] page_size, database_bytes, wal_bytes, free_pages, current_price_rows and
  #   price_change_rows
  def self.read
    connection = PricesRecord.lease_connection
    page_size = connection.select_value("PRAGMA page_size")
    # The file the connection really opened, which an operator's database URL can move from the configured path.
    file = connection.select_rows("PRAGMA database_list").find { |_number, name, _file| name == "main" }&.last

    { page_size:, database_bytes: connection.select_value("PRAGMA page_count") * page_size, wal_bytes: wal_bytes(file),
      free_pages: connection.select_value("PRAGMA freelist_count"), current_price_rows: CurrentPrice.count,
      price_change_rows: PriceChange.count }
  end

  # @api private
  # @param file [String, nil] the database's file, nil or blank when it has none
  # @return [Integer, nil] the write-ahead log file's size, 0 when there is none, nil when the database has no file
  def self.wal_bytes(file)
    return if file.blank?

    File.size?("#{file}-wal") || 0
  end
end
