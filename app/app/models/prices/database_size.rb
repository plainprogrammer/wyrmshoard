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
    raise NotImplementedError
  end

  # @api private
  # @param file [String, nil] the database's file, nil or blank when it has none
  # @return [Integer, nil] the write-ahead log file's size, 0 when there is none, nil when the database has no file
  def self.wal_bytes(file)
    raise NotImplementedError
  end
end
