# The Got it record (spec 117 "Data Model", #492): what is kept so that one Got it can be undone. Additive: one new table,
# nothing else changes (AC-5.3).
#
# It goes with its session and its account. Its lot and wish are only pointed at, so a deleted one leaves the reference
# empty rather than the record pointing at nothing. The partial unique index keeps one usable record to a session, as a bulk
# removal's does; a spent record has no `wish_data`. Guarded, so a run that stopped part way is finished by the next boot.
class CreateWishAcquisitions < ActiveRecord::Migration[8.1]
  def change
    create_table :wish_acquisitions, if_not_exists: true do |t|
      t.references :session, null: false, foreign_key: { on_delete: :cascade }
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :lot, null: true, foreign_key: { on_delete: :nullify }
      t.references :wish, null: true, foreign_key: { on_delete: :nullify }
      t.integer :quantity, null: false
      t.json :wish_data
      t.timestamps
      t.check_constraint "quantity BETWEEN 1 AND 9999", name: "wish_acquisitions_quantity_range"
    end
    add_index :wish_acquisitions, :session_id, unique: true, where: "wish_data IS NOT NULL",
      name: "index_wish_acquisitions_usable_per_session", if_not_exists: true
  end
end
