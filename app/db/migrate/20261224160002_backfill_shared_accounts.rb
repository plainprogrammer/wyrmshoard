# Makes the household collection of every household that already has two or more members (spec 123 decision 1; only builds
# between two releases can hold one, as a join makes it from now on). Plain SQL and no application model
# (.claude/rules/sqlite-and-migrations.md), shaped as BackfillHouseholds: without a transaction, so each batch is its own
# short write, and idempotent, since it reads only households that have none. The currency is the instance's default, as a
# new account's is (spec 038 decision 2). It resets its members' sessions, as every write that makes a household collection
# does (spec 123 decision 2). Going down removes the collections that hold nothing and stops, naming the household, at one
# that holds a copy, a place, a deck (a deck is a location) or a wish.
class BackfillSharedAccounts < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  BATCH = 500

  def up
    now = connection.quote(Time.current.utc.strftime("%Y-%m-%d %H:%M:%S.%6N"))
    currency = connection.quote(Rails.configuration.x.default_currency.code) # validated at boot
    loop do
      households = connection.select_values("SELECT household_id FROM memberships WHERE NOT EXISTS (SELECT 1 FROM accounts WHERE accounts.household_id = memberships.household_id AND accounts.kind = 'shared') GROUP BY household_id HAVING COUNT(*) > 1 ORDER BY household_id LIMIT #{BATCH.to_i}") # Safe: an integer constant
      break if households.empty?

      connection.transaction do
        households.each do |household_id|
          connection.execute "UPDATE sessions SET shared_collection = 0 WHERE shared_collection <> 0 AND user_id IN (SELECT user_id FROM memberships WHERE household_id = #{household_id.to_i})" # Safe: an integer id from the query above
          connection.execute "INSERT INTO accounts (household_id, kind, currency, created_at, updated_at) VALUES (#{household_id.to_i}, 'shared', #{currency}, #{now}, #{now})" # Safe: an integer id and quoted strings
        end
      end
    end
  end

  # One transaction, so the check and the delete see the same rows. The delete's cascades take the collection's working
  # state with it; an upload's attachment has no key to it, so it goes first, and its blob, marked, is left for the sweep.
  def down
    connection.transaction do
      refuse_while_one_holds_something
      connection.execute "DELETE FROM active_storage_attachments WHERE record_type = 'ImportUpload' AND record_id IN (SELECT import_uploads.id FROM import_uploads JOIN accounts ON accounts.id = import_uploads.account_id WHERE accounts.kind = 'shared')"
      connection.execute "DELETE FROM accounts WHERE kind = 'shared'"
    end
  end

  private
    def refuse_while_one_holds_something
      held = connection.select_rows("SELECT households.id, households.name FROM accounts JOIN households ON households.id = accounts.household_id WHERE accounts.kind = 'shared' AND (EXISTS (SELECT 1 FROM lots WHERE lots.account_id = accounts.id) OR EXISTS (SELECT 1 FROM locations WHERE locations.account_id = accounts.id) OR EXISTS (SELECT 1 FROM wishes WHERE wishes.account_id = accounts.id)) ORDER BY households.id LIMIT 3")
      return if held.empty?

      names = held.map { |id, name| "#{name} (household #{id})" }.join(", ")
      raise ActiveRecord::IrreversibleMigration,
        "the household collection of #{names} holds copies, places, decks or wishes; move or remove them before rolling back"
    end
end
