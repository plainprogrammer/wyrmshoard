# Wishes (spec 110, #489): the cards a collector wants, one row each, naming a card and optionally one of its printings and a
# finish. Additive: one new table, nothing else changes. An account's deletion removes its wishes through the foreign key.
#
# The unique rule is two partial indexes (spec 110 decision 9): a printing wish is unique per account, printing and finish,
# leaving the card out because a catalog refresh may move a printing to another card; an any-printing wish is unique per
# account, card and finish. COALESCE makes a wish with no finish unique too: SQLite treats two NULLs as different in a plain
# unique index. Guarded, so a run that stopped part way is finished by the next boot.
class CreateWishes < ActiveRecord::Migration[8.1]
  def change
    create_table :wishes, if_not_exists: true do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :catalog_identity, null: false, foreign_key: true
      t.references :catalog_entry, null: true, foreign_key: true
      t.string :finish
      t.integer :quantity, null: false
      t.integer :max_price_cents
      t.string :note
      t.timestamps
      t.check_constraint "quantity BETWEEN 1 AND 9999", name: "wishes_quantity_range"
      t.check_constraint "max_price_cents BETWEEN 0 AND 9999999999", name: "wishes_max_price_cents_range"
      t.check_constraint "length(note) <= 200", name: "wishes_note_length"
    end
    add_index :wishes, "account_id, catalog_entry_id, COALESCE(finish, '')", unique: true, where: "catalog_entry_id IS NOT NULL",
      name: "index_wishes_on_account_entry_and_finish", if_not_exists: true
    add_index :wishes, "account_id, catalog_identity_id, COALESCE(finish, '')", unique: true, where: "catalog_entry_id IS NULL",
      name: "index_wishes_on_account_identity_and_finish", if_not_exists: true
  end
end
