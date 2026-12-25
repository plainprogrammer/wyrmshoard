# The member a number-entry list, a scanner sitting and a stored import upload belong to: one of each per account and member,
# since the household collection is one account that every member works in (spec 123 decision 9, its Q6 pending). The column
# is nullable and the models require it: making it NOT NULL would rebuild a table whose rows cascade to lines and entries.
# Its key restricts, so a path that deletes a user without removing their rows through the models fails rather than leaving a
# stored file behind. The next migration fills it.
class AddMemberToWorkingState < ActiveRecord::Migration[8.1]
  # Going down, SQLite copies each table to remove the column, and with foreign keys enforced the copy's DROP TABLE would
  # cascade-delete the list's lines and the sitting's entries. Rails turns enforcement off for the copy only outside a
  # transaction, so this migration runs without one, and each step is guarded so a run that stopped between them is finished
  # by the next (db/migrate/20261105100001_add_location_to_scanner_sittings.rb).
  disable_ddl_transaction!

  TABLES = %i[number_entries scanner_sittings import_uploads].freeze

  def up
    TABLES.each do |table|
      # ADD COLUMN copies no table; SQLite accepts REFERENCES on it when the default is NULL.
      execute "ALTER TABLE #{table} ADD COLUMN user_id integer REFERENCES users (id)" unless column_exists?(table, :user_id)
      add_index table, :user_id unless index_exists?(table, :user_id)
      # The new unique index first, so no moment allows two rows where neither index holds.
      add_index table, %i[account_id user_id], unique: true unless index_exists?(table, %i[account_id user_id])
      remove_index table, :account_id if index_exists?(table, :account_id)
    end
  end

  # The working state is the collector's in their own collection and goes back to one per account there. In a household
  # collection there is one row per member and no way to keep one, so all of it goes, working state being nothing a
  # collector keeps; so does a row with no member that stands beside its account's own, which an old container can write
  # during a deploy and which nothing reads. The column, and with it each account's single row's member, goes after.
  def down
    remove_the_working_state_an_account_can_not_keep
    TABLES.each do |table|
      next unless column_exists?(table, :user_id)

      add_index table, :account_id, unique: true unless index_exists?(table, :account_id)
      remove_index table, %i[account_id user_id] if index_exists?(table, %i[account_id user_id])
      remove_index table, :user_id if index_exists?(table, :user_id)
      remove_column table, :user_id
    end
  end

  private
    # One transaction with foreign keys enforced, so the lines and entries go with their rows. An upload's attachment has no
    # key to it, so it goes first, and its blob, marked, is left for the sweep to release with its file.
    def remove_the_working_state_an_account_can_not_keep
      transaction do
        execute "DELETE FROM active_storage_attachments WHERE record_type = 'ImportUpload' AND record_id IN " \
          "(SELECT id FROM import_uploads WHERE #{not_kept("import_uploads")})"
        TABLES.each { execute "DELETE FROM #{it} WHERE #{not_kept(it)}" } # Safe: a constant table name
      end
    end

    # A column that is already gone, on a run that stopped part way, leaves no row without a member to look for.
    def not_kept(table)
      shared = "account_id IN (SELECT id FROM accounts WHERE kind = 'shared')"
      return shared unless column_exists?(table, :user_id)

      "#{shared} OR (user_id IS NULL AND EXISTS (SELECT 1 FROM #{table} AS other " \
        "WHERE other.account_id = #{table}.account_id AND other.user_id IS NOT NULL))"
    end
end
