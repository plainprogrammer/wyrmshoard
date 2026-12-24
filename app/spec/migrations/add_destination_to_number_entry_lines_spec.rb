require "rails_helper"
require Rails.root.join("db/migrate/20261224120001_add_destination_to_number_entry_lines")

# Spec 118 AC-3.9: the migration only adds, so the lines written before it read as collection lines, keep their lots and can
# still be undone, going down and up. Down and up go through the Migrator, as db:rollback does (see
# add_location_to_lots_spec.rb); SQLite copies the table for the foreign key and the check, so the table's rules are read back
# too. The examples commit their rows (:committed empties the database around them). Between down and up the rows are read with
# SQL, since NumberEntry::Line's enum can't load without its column.
RSpec.describe AddDestinationToNumberEntryLines, :backup, :committed, type: :model do
  let(:account) { create(:user).account }
  let(:rules_after) do
    [
      { "account_id" => [ "accounts", :cascade ], "catalog_entry_id" => [ "catalog_entries", nil ], "lot_id" => [ "lots", :nullify ],
        "number_entry_id" => [ "number_entries", :cascade ], "wish_id" => [ "wishes", :nullify ] },
      %w[number_entry_lines_destination_known number_entry_lines_quantity_range], [ %w[number_entry_id line_key] ], true
    ]
  end

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.column_exists?(:number_entry_lines, :destination)
    NumberEntry::Line.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_24_120001)

  def up = context.run(:up, 2026_12_24_120001)

  def connection = ActiveRecord::Base.connection

  def rows
    connection.select_rows("SELECT id, number_entry_id, account_id, catalog_entry_id, lot_id, quantity, finish, line_key, " \
      "undone_at, created_at, updated_at FROM number_entry_lines ORDER BY id")
  end

  def foreign_keys = connection.foreign_keys(:number_entry_lines).to_h { [ it.column, [ it.to_table, it.on_delete ] ] }

  def checks = connection.check_constraints(:number_entry_lines).map(&:name)

  def unique_keys = connection.indexes(:number_entry_lines).select(&:unique).map(&:columns)

  def add_collection_line
    entry = create(:mtg_printing, finishes: %w[nonfoil foil]).entry
    NumberEntry.add!(account:, entry:, quantity: 2, finish: "foil", line_key: NumberEntry.new_line_key).line
  end

  def destinations = connection.select_rows("SELECT destination, wish_id FROM number_entry_lines")

  def sequence = connection.select_value("SELECT seq FROM main.sqlite_sequence WHERE name = 'number_entry_lines'")

  # Down and up, reading the table's id sequence after each, then a line added under the new code.
  def across_the_migration
    down
    after_down = sequence
    up
    NumberEntry::Line.reset_column_information
    [ after_down, sequence, add_collection_line.id ]
  end

  def table_rules = [ foreign_keys, checks.sort, unique_keys, connection.index_exists?(:number_entry_lines, :wish_id) ]

  it "keeps every line and its lot going down and up", :aggregate_failures do
    line = add_collection_line
    before = rows
    expect(before.map { it[4] }).to eq([ line.lot_id ])

    down
    expect(connection.column_exists?(:number_entry_lines, :destination)).to be(false)
    expect(rows).to eq(before)

    up
    expect(rows).to eq(before)
    expect(destinations).to eq([ [ "collection", nil ] ])
    NumberEntry::Line.reset_column_information
    expect(NumberEntry::Line.find(line.id).undo!).to be(true)
    expect(account.lots).to be_empty
  end

  # AC-3.6: a tab left open asks to undo a line by its id, so a deleted line's id must not be issued to another line.
  it "never issues a deleted line's id again, going down and up", :aggregate_failures do
    add_collection_line
    gone = add_collection_line.tap(&:destroy!)

    after_down, after_up, next_id = across_the_migration

    expect([ after_down, after_up ]).to eq([ gone.id, gone.id ])
    expect(next_id).to be > gone.id
  end

  it "keeps the sequence of a table with no lines left, going down and up", :aggregate_failures do
    gone = add_collection_line.tap(&:destroy!)

    after_down, after_up, next_id = across_the_migration

    expect([ after_down, after_up ]).to eq([ gone.id, gone.id ])
    expect(next_id).to be > gone.id
  end

  it "keeps the table's rules going down and up", :aggregate_failures do
    add_collection_line

    down
    expect(foreign_keys.keys).to contain_exactly("account_id", "catalog_entry_id", "lot_id", "number_entry_id")
    expect([ checks, unique_keys ]).to eq([ %w[number_entry_lines_quantity_range], [ %w[number_entry_id line_key] ] ])

    up
    expect(table_rules).to eq(rules_after)
    expect { connection.execute("UPDATE number_entry_lines SET destination = 'elsewhere'") }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint failed/)
  end
end
