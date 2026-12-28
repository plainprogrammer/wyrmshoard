# Spec 174: a household's count of its different printings, kept for showing, and the count before a bulk removal, which
# its Undo is judged against. Both nullable: nothing means not counted. Going down is SQLite's DROP COLUMN, never Rails'
# `remove_column`, which would copy `households` and fire the cascade on every invitation code.
class AddEntryCounts < ActiveRecord::Migration[8.1]
  def up
    add_column :households, :entry_count, :integer, if_not_exists: true
    add_column :bulk_removals, :entries_before, :integer, if_not_exists: true
  end

  def down
    execute "ALTER TABLE households DROP COLUMN entry_count"
    execute "ALTER TABLE bulk_removals DROP COLUMN entries_before"
  end
end
