# A line of number entry goes to the collection or to the wish list (spec 118). The list is working state, so existing
# lines take the default and nothing is backfilled. SQLite copies the table for the foreign key and the check, going down
# as well, inside the migration's transaction, which is safe for the rows because nothing references number_entry_lines.
# A copy does lose the table's id sequence, so each direction keeps it: an Undo from a tab left open names its line by id,
# and must answer "not found" for a deleted line, not take back a newer one that was given the same id.
class AddDestinationToNumberEntryLines < ActiveRecord::Migration[8.1]
  def up
    keeping_sequence do
      add_column :number_entry_lines, :destination, :string, null: false, default: "collection"
      add_reference :number_entry_lines, :wish, foreign_key: { on_delete: :nullify }
      add_check_constraint :number_entry_lines, "destination IN ('collection', 'wishlist')", name: "number_entry_lines_destination_known"
    end
  end

  def down
    keeping_sequence do
      remove_check_constraint :number_entry_lines, name: "number_entry_lines_destination_known"
      remove_reference :number_entry_lines, :wish, foreign_key: true
      remove_column :number_entry_lines, :destination
    end
  end

  private
    # A table copy drops and recreates number_entry_lines, which resets its row of sqlite_sequence to the highest id present.
    # The sequence is read before and restored after, never lowered, and the row is made when the copy left none (an empty
    # table has none). The table is always `main.sqlite_sequence`: the copy builds a TEMP table with AUTOINCREMENT, which
    # gives the connection a `temp.sqlite_sequence` that a bare name then resolves to.
    def keeping_sequence
      seq = connection.select_value("SELECT seq FROM main.sqlite_sequence WHERE name = 'number_entry_lines'")
      yield
      return unless seq

      connection.execute "UPDATE main.sqlite_sequence SET seq = #{seq.to_i} WHERE name = 'number_entry_lines' AND seq < #{seq.to_i}"
      connection.execute "INSERT INTO main.sqlite_sequence (name, seq) SELECT 'number_entry_lines', #{seq.to_i} WHERE NOT EXISTS (SELECT 1 FROM main.sqlite_sequence WHERE name = 'number_entry_lines')"
    end
end
