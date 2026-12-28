# Spec 173 FR-4: the sitting of build mode, working state of one member building one deck in one collection.
class AddDeckBuildSittings < ActiveRecord::Migration[8.1]
  def change
    create_table :deck_build_sittings do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: true
      t.references :location, null: false, foreign_key: { on_delete: :cascade } # the deck
      t.references :cuts_location, null: true, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.json :last_action
      t.integer :action_number, null: false, default: 0
      t.timestamps
    end
    add_index :deck_build_sittings, %i[account_id user_id location_id], unique: true, name: "index_deck_build_sittings_on_member_and_deck"
  end
end
