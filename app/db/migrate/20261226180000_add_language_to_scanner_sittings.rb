# Lets a scanner sitting hold a language for the printings it offers and adds (spec 163). The sitting is working state, so
# every existing sitting has none.
class AddLanguageToScannerSittings < ActiveRecord::Migration[8.1]
  # SQLite copies a table to remove a column from it, and with foreign keys enforced the copy's DROP TABLE would cascade-delete
  # the sitting's entries. Rails turns enforcement off for the copy only outside a transaction, so this migration runs without
  # one, and each step is guarded so a run that stopped between steps is finished by the next
  # (db/migrate/20261106200001_add_condition_to_scanner_sittings.rb).
  disable_ddl_transaction!

  def up
    add_column :scanner_sittings, :language, :string unless column_exists?(:scanner_sittings, :language) # a nullable ADD COLUMN copies no table
  end

  # The language is working state, so a rollback drops it whatever it holds.
  def down
    remove_column :scanner_sittings, :language if column_exists?(:scanner_sittings, :language)
  end
end
