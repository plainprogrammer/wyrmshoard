# What a run measures (spec 111), on its own row: nullable with no default, so a run from before this change, or one that
# never reached a measurement, reads as "not measured" and never as 0. The names are written out here because a migration
# uses no application model.
class AddPriceRefreshRunMeasurements < ActiveRecord::Migration[8.1]
  def change
    add_column :price_refresh_runs, :download_seconds, :float
    add_column :price_refresh_runs, :processing_seconds, :float
    add_column :price_refresh_runs, :file_bytes, :integer
    add_column :price_refresh_runs, :lines_read, :integer
    add_column :price_refresh_runs, :printings_matched, :integer
    add_column :price_refresh_runs, :removal_candidates, :integer
    add_column :price_refresh_runs, :start_memory_bytes, :integer
    add_column :price_refresh_runs, :peak_memory_bytes, :integer
    add_column :price_refresh_runs, :database_bytes, :integer
    add_column :price_refresh_runs, :page_size, :integer
    add_column :price_refresh_runs, :wal_bytes, :integer
    add_column :price_refresh_runs, :free_pages, :integer
    add_column :price_refresh_runs, :current_price_rows, :integer
    add_column :price_refresh_runs, :price_change_rows, :integer
  end
end
