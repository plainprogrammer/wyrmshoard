# The name of the household a user was removed from, kept until they are told (spec 122, #382). Additive: one nullable column
# on `users`, and no existing value changes. It is on `users` because the signed-in user is loaded on every request anyway, and
# the notice must outlive a sign-out. Guarded, so a run that stopped part way is finished by the next boot.
#
# Going down is SQLite's own DROP COLUMN and never Rails' `remove_column`: that copies `users` to a new table and drops the old
# one, and inside the migration's transaction, where foreign keys stay enforced, the drop runs `ON DELETE CASCADE` and deletes
# every membership.
class AddRemovedFromHouseholdToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :removed_from_household, :string, if_not_exists: true
  end

  def down
    execute "ALTER TABLE users DROP COLUMN removed_from_household"
  end
end
