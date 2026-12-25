require "rails_helper"
require Rails.root.join("db/migrate/20261224180001_add_member_to_working_state")
require Rails.root.join("db/migrate/20261224180002_backfill_working_state_members")

# Spec 123 decision 9 and Data Model: a number-entry list, a scanner sitting and a stored upload each belong to a member, one
# per account and member. Existing rows get their account's user. The column is added without copying a table and removed
# with foreign keys off, so no line or entry is lost either way. The examples commit their rows (:committed) and go down and up
# through the Migrator, as db:rollback does.
RSpec.describe AddMemberToWorkingState, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }
  let(:tables) { %w[number_entries scanner_sittings import_uploads] }
  let(:plan) { ImportHelpers::FakePlan.new("fingerprint") }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up # the Migrator skips a version that is recorded
    reset_columns
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def reset_columns = [ NumberEntry, Scanner::Sitting, ImportUpload ].each(&:reset_column_information)

  def down
    [ 2026_12_24_180002, 2026_12_24_180001 ].each { context.run(:down, it) }
    reset_columns
  end

  def up
    [ 2026_12_24_180001, 2026_12_24_180002 ].each { context.run(:up, it) }
    reset_columns
  end

  def count(table) = connection.select_value("SELECT COUNT(*) FROM #{table}") # Safe: a literal table name from this spec

  # Every row of the working state and of what hangs from it, without the column under test.
  def rows
    (tables + %w[number_entry_lines scanner_sitting_entries]).to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a.map { it.except("user_id") } ]
    end
  end

  def members(table) = connection.select_rows("SELECT account_id, user_id FROM #{table} ORDER BY id") # Safe: as above

  def unique_indexes(table) = connection.indexes(table).select(&:unique).map(&:columns)

  # A list with a line, a sitting with an entry, and a stored upload, for +member+ in +account+.
  def fill(account, member, entry)
    NumberEntry.add!(account:, user: member, entry:, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
    Scanner::Sitting.add!(account:, user: member, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
    ImportUpload.store!(account:, user: member, bytes: "{}", plan:)
  end

  def fill_own(user, entry = import_printing) = fill(user.account, user, entry)

  it "turns the migration's transaction off, so a rollback rebuilds the tables with foreign keys off" do
    expect(described_class.disable_ddl_transaction).to be(true)
  end

  it "gives each table a member that restricts the user's delete, one row per account and member", :aggregate_failures do
    tables.each do |table|
      expect(connection.columns(table).find { it.name == "user_id" }).to have_attributes(type: :integer, null: true), table
      key = connection.foreign_keys(table).find { it.column == "user_id" }
      expect([ key.to_table, key.on_delete ]).to eq([ "users", nil ]), table
      expect(unique_indexes(table)).to eq([ %w[account_id user_id] ]), table
      expect(connection.index_exists?(table, :user_id)).to be(true), table
    end
  end

  it "gives existing rows their account's user, and reversing keeps every line and entry", :aggregate_failures do
    entry = import_printing
    people = [ create(:user), create(:user) ]
    people.each { fill_own(it, entry) }
    before = rows
    expect(before.values.map(&:size)).to all(eq(2))

    down
    expect(tables.map { connection.column_exists?(it, :user_id) }).to all(be(false))
    expect(tables.map { unique_indexes(it) }).to all(eq([ %w[account_id] ]))
    expect(rows).to eq(before)
    up

    expect(rows).to eq(before)
    tables.each { expect(members(it)).to match_array(people.map { [ it.account_id, it.id ] }), it }
    expect(connection.select_rows("PRAGMA foreign_key_check")).to be_empty
  end

  it "removes the household collections' working state when reversed, and leaves their files to the sweep", :aggregate_failures do
    ada, sam = household_of_two
    shared = household_collection_of(ada)
    entry = import_printing
    fill_own(ada, entry)
    before = rows
    [ ada, sam ].each { fill(shared, it, entry) }
    blobs = ImportUpload.where(account_id: shared.id).map { it.file.blob }
    expect(count("active_storage_attachments")).to eq(3)

    down

    expect(rows).to eq(before)
    expect(count("active_storage_attachments")).to eq(1)
    expect(connection.select_rows("PRAGMA foreign_key_check")).to be_empty
    travel_to(ImportUpload::ORPHAN_GRACE.from_now + 1.minute) { ImportUpload.sweep! }
    expect(blobs.map { [ ActiveStorage::Blob.exists?(it.id), it.service.exist?(it.key) ] }).to eq([ [ false, false ] ] * 2)
  end

  # An old container can write a row with no member between the migration and the switch of containers (docs/releasing.md).
  it "reverses past a row with no member beside the account's own, which it removes", :aggregate_failures do
    user = create(:user)
    fill_own(user)
    before = rows
    [ NumberEntry, Scanner::Sitting ].each { it.insert!({ account_id: user.account_id, created_at: Time.current, updated_at: Time.current }) }

    down

    expect(rows.slice("number_entries", "scanner_sittings")).to eq(before.slice("number_entries", "scanner_sittings"))
    expect(rows.slice("number_entry_lines", "scanner_sitting_entries")).to eq(before.slice("number_entry_lines", "scanner_sitting_entries"))
  end

  it "keeps the sitting's place and the account's keys going down and up", :aggregate_failures do
    user = create(:user)
    fill_own(user)
    connection.execute("UPDATE scanner_sittings SET location_id = #{create(:location, account: user.account).id}") # Safe: an integer id
    keys = -> { tables.to_h { |table| [ table, connection.foreign_keys(table).map { [ it.to_table, it.on_delete ] }.sort_by(&:to_s) ] } }
    before = keys.call

    down
    expect(connection.select_value("SELECT location_id FROM scanner_sittings")).to be_present
    up

    expect(keys.call).to eq(before)
  end

  it "finishes a run that stopped part way, and runs again with nothing left to do", :aggregate_failures do
    connection.remove_index :number_entries, %i[account_id user_id]
    connection.remove_index :scanner_sittings, :user_id

    expect { described_class.new.migrate(:up) }.not_to raise_error
    expect { BackfillWorkingStateMembers.new.migrate(:up) }.not_to raise_error

    expect(unique_indexes(:number_entries)).to eq([ %w[account_id user_id] ])
    expect(connection.index_exists?(:scanner_sittings, :user_id)).to be(true)
  end
end
