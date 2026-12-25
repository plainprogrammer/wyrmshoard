# At most one household collection per household, and a session's choice of the collection it works in (spec 123
# decisions 1 and 2, ADR 0036). Neither step copies a table, in either direction: sessions is referenced by the bulk
# selection, its Undo and Got it's record, ON DELETE CASCADE, and a copy made inside this migration's transaction would
# run those rules. So the column goes by SQLite's own DROP COLUMN and not by `remove_column`, which copies the table.
class AddSharedCollections < ActiveRecord::Migration[8.1]
  INDEX = "index_accounts_on_household_id_shared".freeze

  def up
    add_index :accounts, :household_id, unique: true, where: "kind = 'shared'", name: INDEX, if_not_exists: true
    add_column :sessions, :shared_collection, :boolean, null: false, default: false unless column_exists?(:sessions, :shared_collection)
  end

  def down
    remove_index :accounts, name: INDEX, if_exists: true
    execute "ALTER TABLE sessions DROP COLUMN shared_collection" if column_exists?(:sessions, :shared_collection)
  end
end
