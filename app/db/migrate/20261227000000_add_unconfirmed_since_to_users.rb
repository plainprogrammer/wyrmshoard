# Spec 175: when an account made by public sign-up, whose address isn't confirmed yet, was made. Empty means confirmed, so
# every user that exists at the upgrade is confirmed and nothing is backfilled.
class AddUnconfirmedSinceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :unconfirmed_since, :datetime
  end
end
