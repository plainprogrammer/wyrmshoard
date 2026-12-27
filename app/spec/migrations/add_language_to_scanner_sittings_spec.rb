require "rails_helper"
require Rails.root.join("db/migrate/20261226180000_add_language_to_scanner_sittings")

# Spec 163 decision 5 (Data Model): the migration changes no sitting and loses no entry, going up and down, whatever the
# sitting holds. It runs outside a transaction (disable_ddl_transaction!), so the examples commit their rows (:committed
# empties the database around them). Down and up go through the Migrator (MigrationContext#run), which wraps a migration in
# a transaction unless it turns that off, exactly as db:rollback does
# (spec/migrations/add_condition_to_scanner_sittings_spec.rb).
RSpec.describe AddLanguageToScannerSittings, :backup, :committed, type: :model do
  let(:account) { create(:user).account }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless Scanner::Sitting.connection.column_exists?(:scanner_sittings, :language)
    Scanner::Sitting.reset_column_information
    Lot.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  def migration = described_class.new

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_26_180000)

  def up = context.run(:up, 2026_12_26_180000)

  def connection = Scanner::Sitting.connection

  def sitting_rows
    connection.select_rows("SELECT id, account_id, user_id, location_id, condition, created_at, updated_at FROM scanner_sittings ORDER BY id")
  end

  def entry_rows = connection.select_rows("SELECT id, scanner_sitting_id, account_id, catalog_entry_id, lot_id, finish, reading_key, undone_at FROM scanner_sitting_entries ORDER BY id")

  # The table copy of a rollback must keep the three foreign keys (accounts cascade, locations nullify, users) and the three
  # indexes (account and member, unique; location; member).
  def expect_table_intact
    keys = connection.foreign_keys(:scanner_sittings)
    expect(keys.map(&:to_table)).to contain_exactly("accounts", "locations", "users")
    expect(keys.find { |key| key.to_table == "locations" }).to have_attributes(on_delete: :nullify)
    expect(keys.find { |key| key.to_table == "accounts" }).to have_attributes(on_delete: :cascade)
    expect(connection.index_exists?(:scanner_sittings, %i[account_id user_id], unique: true)).to be(true)
    expect(connection.index_exists?(:scanner_sittings, :location_id)).to be(true)
    expect(connection.index_exists?(:scanner_sittings, :user_id)).to be(true)
  end

  def fill
    lot = owned_printing("Opt", account:, quantity: 2, finish: "foil")
    Scanner::Sitting.add!(account:, printing: lot.entry, finish: "foil", reading_key: SecureRandom.hex(16))
    Scanner::Sitting.add!(account:, printing: lot.entry, finish: "foil", reading_key: SecureRandom.hex(16)).entry.undo!
    connection.execute("UPDATE scanner_sittings SET condition = 'near_mint', location_id = #{create(:location, account:).id}") # Safe: an integer id
  end

  it "turns the migration's transaction off, so a rollback rebuilds the sittings with foreign keys off" do
    expect(described_class.disable_ddl_transaction).to be(true)
  end

  it "keeps every sitting and entry going down and up", :aggregate_failures do
    fill
    before = [ sitting_rows, entry_rows ]
    expect(entry_rows.map { |row| row[4] }.compact).not_to be_empty
    expect(before.first.map { |row| row.values_at(3, 4) }.flatten).to all(be_present)

    down
    expect(connection.column_exists?(:scanner_sittings, :language)).to be(false)
    expect([ sitting_rows, entry_rows ]).to eq(before)
    expect_table_intact

    up
    expect(connection.column_exists?(:scanner_sittings, :language)).to be(true)
    expect([ sitting_rows, entry_rows ]).to eq(before)
    expect_table_intact
    expect(connection.select_values("SELECT language FROM scanner_sittings")).to all(be_nil)
  end

  it "goes down while a sitting holds a language", :aggregate_failures do
    fill
    connection.execute("UPDATE scanner_sittings SET language = 'ja'")
    before = [ sitting_rows, entry_rows ]

    down
    expect(connection.column_exists?(:scanner_sittings, :language)).to be(false)
    expect([ sitting_rows, entry_rows ]).to eq(before)
    expect_table_intact
  end

  it "runs twice without harm", :aggregate_failures do
    expect { migration.migrate(:up) }.not_to raise_error
    expect(connection.columns(:scanner_sittings).count { |column| column.name == "language" }).to eq(1)
  end
end
