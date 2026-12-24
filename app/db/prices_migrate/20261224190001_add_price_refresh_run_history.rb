# What a run says about history (spec 119 decision 9), on its own row: the level in force, the rows it wrote and the size
# of the tracked set. Nullable with no default, so a run from before this change reads as "not recorded" and never as 0.
class AddPriceRefreshRunHistory < ActiveRecord::Migration[8.1]
  def change
    add_column :price_refresh_runs, :history_level, :string
    add_column :price_refresh_runs, :history_rows, :integer
    add_column :price_refresh_runs, :tracked_printings, :integer
  end
end
