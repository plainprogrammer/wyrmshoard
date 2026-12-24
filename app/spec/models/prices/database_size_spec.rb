require "rails_helper"

# How large the prices database is, by its pages and the rows of its two large tables (spec 111 decision 8).
RSpec.describe Prices::DatabaseSize, type: :model do
  def pragma(name) = PricesRecord.lease_connection.select_value("PRAGMA #{name}")

  def insert_prices(current:, history:)
    keys = { price_source_id: PriceSource.sync!(FakePriceSource).id, price_series_id: PriceSeries.ensure!(FakePriceSource.series).values.first.id }
    day = Date.new(2026, 11, 13)
    CurrentPrice.insert_all!((1..current).map { keys.merge(catalog_entry_id: it, cents: 5, reported_on: day, changed_on: day) })
    PriceChange.insert_all!((1..history).map { keys.merge(catalog_entry_id: it, recorded_on: day, cents: 5) })
  end

  describe ".read" do
    it "answers the six sizes (AC-2.1)", :aggregate_failures do
      insert_prices(current: 2, history: 3)

      sizes = described_class.read

      expect(sizes.keys).to contain_exactly(:page_size, :database_bytes, :wal_bytes, :free_pages, :current_price_rows, :price_change_rows)
      expect(sizes).to include(current_price_rows: 2, price_change_rows: 3, page_size: pragma("page_size"), free_pages: pragma("freelist_count"))
      expect(sizes[:database_bytes]).to eq(pragma("page_count") * pragma("page_size"))
      expect(sizes[:wal_bytes]).to be >= 0
    end

    it "takes the log's size from beside the file the connection opened (AC-2.1)" do
      database = File.realpath(PricesRecord.connection_db_config.database, Rails.root)
      allow(File).to receive(:size?).and_call_original
      allow(File).to receive(:size?).with("#{database}-wal").and_return(12)

      expect(described_class.read[:wal_bytes]).to eq(12)
    end
  end

  describe ".wal_bytes" do
    let(:dir) { Pathname(Dir.mktmpdir) }

    after { FileUtils.rm_rf(dir) }

    it "takes the log file's size, 0 without one, nil without a database file", :aggregate_failures do
      logged = dir.join("logged").to_s
      File.binwrite("#{logged}-wal", "x" * 12)

      expect(described_class.wal_bytes(logged)).to eq(12)
      expect(described_class.wal_bytes(dir.join("unlogged").to_s)).to eq(0)
      expect([ described_class.wal_bytes(nil), described_class.wal_bytes("") ]).to eq([ nil, nil ])
    end
  end
end
