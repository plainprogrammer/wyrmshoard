require "rails_helper"
require Rails.root.join("db/migrate/20261224150120_create_household_invitations")

# Spec 120 AC-4.4: the migration creates one empty table and reverses. The examples commit their rows (:committed empties the
# database around them) and go down and up through the Migrator, as db:rollback does (the precedent is
# spec/migrations/add_decks_spec.rb).
RSpec.describe CreateHouseholdInvitations, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.table_exists?(:household_invitations)
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_24_150120)

  def up = context.run(:up, 2026_12_24_150120)

  def columns = connection.columns(:household_invitations).map { [ it.name, it.sql_type, it.null ] }

  def indexes = connection.indexes(:household_invitations).map { [ it.name, it.columns, it.unique ] }.sort_by(&:first)

  def foreign_keys = connection.foreign_keys(:household_invitations).map { [ it.to_table, it.column, it.on_delete ] }

  it "creates the table and reverses", :aggregate_failures do
    household = create(:household)
    before = [ columns, indexes, foreign_keys ] # the test database is loaded from db/schema.rb

    expect(before[0].map { [ it.first, it.last ] }).to eq([ [ "id", false ], [ "household_id", false ], [ "invitation_code", false ],
      [ "expires_at", false ], [ "created_at", false ], [ "updated_at", false ] ])
    expect(before[1].map { it.drop(1) }).to eq([ [ %w[household_id], true ], [ %w[invitation_code], true ] ])
    expect(before[2]).to eq([ [ "households", "household_id", :cascade ] ])

    down
    expect(connection.table_exists?(:household_invitations)).to be(false)
    expect(Household.exists?(household.id)).to be(true)

    up
    expect([ columns, indexes, foreign_keys ]).to eq(before)
    expect(connection.select_value("SELECT COUNT(*) FROM household_invitations")).to eq(0)
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
