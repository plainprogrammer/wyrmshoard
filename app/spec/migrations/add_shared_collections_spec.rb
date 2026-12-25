require "rails_helper"
require Rails.root.join("db/migrate/20261224160001_add_shared_collections")

# Spec 123 Data Model: at most one household collection per household, and a session's choice of the collection it works in.
# Neither is added or removed by a table copy: a copy of sessions run with foreign keys enforced would cascade away every
# selection and Undo record. The examples commit their rows (:committed) and go down and up through the Migrator.
RSpec.describe AddSharedCollections, :backup, :committed, type: :model do
  include ReferencingTableHelpers

  let(:connection) { ActiveRecord::Base.connection }

  def context = ActiveRecord::Base.connection_pool.migration_context

  def version = 2026_12_24_160001

  def down = context.run(:down, version)

  def up = context.run(:up, version)

  def count(table) = connection.select_value("SELECT COUNT(*) FROM #{table}") # Safe: a literal table name from this spec

  def session_tables = %w[sessions bulk_selections bulk_selection_marks bulk_removals wish_acquisitions number_entry_lines scanner_sitting_entries]

  def index = connection.indexes(:accounts).find { it.name == "index_accounts_on_household_id_shared" }

  def column = connection.columns(:sessions).find { it.name == "shared_collection" }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up # the Migrator skips a version that is recorded
    Session.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  it "adds a unique index of the shared accounts only, and a choice that is off and never null", :aggregate_failures do
    expect([ index.columns, index.unique, index.where ]).to eq([ %w[household_id], true, "kind = 'shared'" ])
    expect([ column.type, column.null, ActiveModel::Type::Boolean.new.cast(column.default) ]).to eq([ :boolean, false, false ])
  end

  it "keeps every session, selection and line when it is reversed and run again", :aggregate_failures do
    user = create(:user)
    fill_every_referencing_table(user)
    Wish::Acquisition.create!(session: user.sessions.first, account: user.account, quantity: 1, wish_data: {})
    before = session_tables.to_h { [ it, count(it) ] }
    expect(before.values).to all(be >= 1)

    down
    expect([ index, column ]).to eq([ nil, nil ])
    expect(session_tables.to_h { [ it, count(it) ] }).to eq(before)
    up

    expect(session_tables.to_h { [ it, count(it) ] }).to eq(before)
    expect(connection.select_values("SELECT DISTINCT shared_collection FROM sessions")).to eq([ 0 ])
    expect(connection.select_rows("PRAGMA foreign_key_check")).to be_empty
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
