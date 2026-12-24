# A line of number entry goes to the collection or to the wish list (spec 118). The list is working state, so existing
# lines take the default and nothing is backfilled. SQLite copies the table for the foreign key and the check inside the
# migration's transaction, which is safe because nothing references number_entry_lines.
class AddDestinationToNumberEntryLines < ActiveRecord::Migration[8.1]
  def change
    add_column :number_entry_lines, :destination, :string, null: false, default: "collection"
    add_reference :number_entry_lines, :wish, foreign_key: { on_delete: :nullify }
    add_check_constraint :number_entry_lines, "destination IN ('collection', 'wishlist')", name: "number_entry_lines_destination_known"
  end
end
