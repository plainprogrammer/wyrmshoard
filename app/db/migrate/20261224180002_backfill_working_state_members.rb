# Gives each number-entry list, scanner sitting and stored upload that predates the column its account's user (spec 123
# Data Model): until now only a person's own collection could hold one. Plain SQL and no application model
# (.claude/rules/sqlite-and-migrations.md), idempotent, since it reads only rows that name no member. A household
# collection has no user, so a row there is left naming none and nobody is shown it; only a build between two releases
# can hold one.
class BackfillWorkingStateMembers < ActiveRecord::Migration[8.1]
  def up
    %w[number_entries scanner_sittings import_uploads].each do |table|
      execute "UPDATE #{table} SET user_id = (SELECT users.id FROM users WHERE users.account_id = #{table}.account_id) WHERE user_id IS NULL" # Safe: a literal table name
    end
  end

  # The members go with the column, which the previous migration removes.
  def down
  end
end
