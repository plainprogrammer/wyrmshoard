# The plan a household is on (spec 162, #393): a key of `Household::Plan`, "free" until the operator of a hosted instance
# sets another. Additive: no existing value changes, and a self-hosted instance never reads it. No check constraint, so a
# new plan needs no migration.
#
# Going down is SQLite's own DROP COLUMN and never Rails' `remove_column`: that copies `households` to a new table and drops
# the old one, and inside the migration's transaction, where foreign keys stay enforced, the drop runs `ON DELETE CASCADE`
# and deletes every invitation code.
class AddPlanKeyToHouseholds < ActiveRecord::Migration[8.1]
  def up
    add_column :households, :plan_key, :string, null: false, default: "free", if_not_exists: true
  end

  def down
    execute "ALTER TABLE households DROP COLUMN plan_key"
  end
end
