require "rails_helper"
require Rails.root.join("db/migrate/20261224170000_add_removed_from_household_to_users")

# Spec 122 AC-4.4: the migration adds one empty column to `users` and reverses without copying the table, which inside the
# migration's transaction would delete every membership through its cascade. Down and up go through the Migrator, as
# db:rollback does (see add_location_to_lots_spec.rb). The examples commit their rows (:committed empties the database around
# them). Between down and up the rows are read with SQL, since User was loaded with the column.
RSpec.describe AddRemovedFromHouseholdToUsers, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.column_exists?(:users, :removed_from_household)
    User.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_24_170000).tap { User.reset_column_information }

  def up = context.run(:up, 2026_12_24_170000).tap { User.reset_column_information }

  def rows
    %w[users memberships sessions].to_h { [ it, connection.select_all("SELECT * FROM #{it} ORDER BY id").to_a ] }
  end

  def rows_without_the_column = rows.tap { |all| all["users"].each { it.delete("removed_from_household") } }

  it "reverses without copying users", :aggregate_failures do
    2.times { create(:user).sessions.create! }
    before = rows_without_the_column
    expect(before.transform_values(&:size)).to eq("users" => 2, "memberships" => 2, "sessions" => 2)

    down
    expect(connection.column_exists?(:users, :removed_from_household)).to be(false)
    expect(rows).to eq(before)

    up
    expect(connection.columns(:users).find { it.name == "removed_from_household" }).to have_attributes(type: :string, null: true)
    expect(connection.select_values("SELECT removed_from_household FROM users")).to eq([ nil, nil ])
    expect(rows_without_the_column).to eq(before)
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
