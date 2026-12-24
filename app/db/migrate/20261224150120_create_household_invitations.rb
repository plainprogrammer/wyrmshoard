# A household's invitation code (spec 120, #381): the short secret a manager passes on so that another person can join.
# Additive: one new, empty table, nothing else changes. It is the household's, not a collector's, so it has no `account_id`.
# One row per household and one household per code; a household's deletion removes its code through the foreign key.
# Guarded, so a run that stopped part way is finished by the next boot.
class CreateHouseholdInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :household_invitations, if_not_exists: true do |t|
      t.references :household, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :invitation_code, null: false
      t.datetime :expires_at, null: false
      t.timestamps
      t.index :invitation_code, unique: true
    end
  end
end
