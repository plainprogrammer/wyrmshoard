require "rails_helper"
require Rails.root.join("db/migrate/20261226120000_add_loans")

# Spec 142 AC-9.1 to AC-9.3: the migration rebuilds `locations` for the loan kind and keeps every row and pointer, finishes a
# stopped run, and refuses to go down while a loan exists. It runs outside a transaction (disable_ddl_transaction!), so the
# examples commit their rows, and down and up go through the Migrator, as db:rollback does (the precedent is
# spec/migrations/add_decks_spec.rb).
RSpec.describe AddLoans, :backup, :committed, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:connection) { ActiveRecord::Base.connection }
  let(:old_checks) do
    %w[locations_kind_known locations_name_key_present locations_name_length locations_parent_matches_kind locations_zone_matches_kind]
  end
  let(:new_checks) do
    %w[locations_kind_known_with_loan locations_name_key_present locations_name_length_by_kind locations_parent_matches_kind
       locations_zone_matches_kind]
  end

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.table_exists?(:loans)
    ActiveRecord::Migration.verbose = true
  end

  def migration = described_class.new

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_26_120000)

  def up = context.run(:up, 2026_12_26_120000)

  def checks = connection.check_constraints(:locations).map(&:name).sort

  def rows(table) = connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a # Safe: a literal table name from this spec

  def everything = %w[locations lots decks deck_proxies scanner_sittings].to_h { [ it, rows(it) ] }

  def pointers
    %w[locations lots decks deck_proxies scanner_sittings].to_h do |table|
      [ table, connection.foreign_keys(table).map { [ it.to_table, it.column, it.on_delete ] }.sort_by(&:to_s) ]
    end
  end

  # Every kind of row that points at a location: a lot in a place and in a zone, an unplaced lot, a deck with its zones, a
  # proxy and a scanner sitting's place.
  def fill
    place = create(:location, account:, name: "Blue binder")
    create(:location, account:, name: "Empty box")
    create(:lot, account:, location: place, quantity: 3)
    create(:lot, account:, quantity: 2)
    deck = create(:deck, account:)
    create_lot_in_zone(deck, "main")
    create(:deck_proxy, zone: deck.zone("sideboard"))
    connection.execute("INSERT INTO scanner_sittings (account_id, user_id, created_at, updated_at, location_id) " \
                       "VALUES (#{account.id}, #{user.id}, datetime('now'), datetime('now'), #{place.id})")
  end

  # The state of a run that stopped after `create_table`: in SQLite the table and its keys are one statement, and each
  # index is one of its own after it. One old check has gone, the other not yet.
  def stop_after_the_loans_table
    connection.add_check_constraint :locations, "kind IN ('place', 'deck', 'deck_zone', 'loan')", name: "locations_kind_known_with_loan"
    connection.add_check_constraint :locations, "length(name) BETWEEN 1 AND CASE WHEN kind = 'loan' THEN 100 ELSE 60 END",
      name: "locations_name_length_by_kind"
    connection.remove_check_constraint :locations, name: "locations_kind_known"
    connection.create_table :loans do |t|
      t.references :account, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :location, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :borrower, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :zone, index: false, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.references :from_location, index: false, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.timestamps
    end
  end

  def expect_the_new_schema
    expect(checks).to eq(new_checks)
    expect(connection.table_exists?(:loans)).to be(true)
    indexes = connection.indexes(:locations).to_h { [ it.name, [ it.columns, it.unique, it.where ] ] }
    expect(indexes).to include(
      "index_locations_on_account_id_and_name_key_top_level" => [ %w[account_id name_key], true, "parent_id IS NULL" ],
      "index_locations_on_parent_id_and_name_key" => [ %w[parent_id name_key], true, "parent_id IS NOT NULL" ])
    expect(connection.select_rows("PRAGMA foreign_key_check")).to be_empty
    expect(connection.select_value("PRAGMA foreign_keys")).to eq(1)
  end

  it "turns the migration's transaction off, so the table copy runs with foreign keys off" do
    expect(described_class.disable_ddl_transaction).to be(true)
  end

  it "keeps every row and pointer on upgrade (AC-9.1)", :aggregate_failures do
    down
    fill
    before = [ everything, pointers ]

    up

    expect([ everything, pointers ]).to eq(before)
    expect(before.first.fetch("lots").filter_map { it["location_id"] }.size).to eq(2)
    expect_the_new_schema
  end

  it "keys a loan's tables as ruled: cascades from the account and the location, nulls the rest", :aggregate_failures do
    keys = connection.foreign_keys(:loans).map { [ it.column, it.to_table, it.on_delete ] }

    expect(keys).to contain_exactly([ "account_id", "accounts", :cascade ], [ "location_id", "locations", :cascade ],
      [ "borrower_id", "users", :nullify ], [ "zone_id", "locations", :nullify ], [ "from_location_id", "locations", :nullify ])
    expect(connection.indexes(:loans).map { [ it.columns, it.unique ] }).to contain_exactly(
      [ [ "account_id" ], false ], [ [ "location_id" ], true ], [ [ "borrower_id" ], false ], [ [ "zone_id" ], false ],
      [ [ "from_location_id" ], false ])
  end

  it "finishes a run that stopped part way (AC-9.2)", :aggregate_failures do
    down
    fill
    before = everything
    connection.add_check_constraint :locations, "kind IN ('place', 'deck', 'deck_zone', 'loan')", name: "locations_kind_known_with_loan"

    up

    expect(everything).to eq(before)
    expect_the_new_schema
  end

  it "finishes a run that stopped with loans made, its indexes not, and an old check gone (AC-9.2)", :aggregate_failures do
    down
    fill
    before = everything
    stop_after_the_loans_table

    up

    expect(everything).to eq(before)
    expect_the_new_schema
    expect(connection.indexes(:loans).map { [ it.columns, it.unique ] }).to contain_exactly(
      [ [ "account_id" ], false ], [ [ "location_id" ], true ], [ [ "borrower_id" ], false ], [ [ "zone_id" ], false ],
      [ [ "from_location_id" ], false ])
  end

  it "runs again with nothing left to do (AC-9.2)", :aggregate_failures do
    fill
    before = everything

    expect { migration.migrate(:up) }.not_to raise_error
    expect(everything).to eq(before)
    expect_the_new_schema
  end

  describe "going down" do
    it "refuses while a loan exists, saying how many (AC-9.3)", :aggregate_failures do
      create(:loan)

      expect { migration.migrate(:down) }.to raise_error(ActiveRecord::IrreversibleMigration,
        /1 loan exists; mark the borrowed copies returned before rolling back/)
      expect(connection.table_exists?(:loans)).to be(true)
      expect(checks).to eq(new_checks)

      create(:loan)

      expect { migration.migrate(:down) }.to raise_error(ActiveRecord::IrreversibleMigration,
        /2 loans exist; mark the borrowed copies returned before rolling back/)
    end

    it "refuses while a loan location exists with no loan row (AC-9.3)" do
      account.locations.create!(kind: "loan", loan_name: "Sam")

      expect { migration.migrate(:down) }.to raise_error(ActiveRecord::IrreversibleMigration, /1 loan exists/)
    end

    it "restores the old checks and drops loans when none exists, and comes back up (AC-9.3)", :aggregate_failures do
      fill
      before = [ everything, pointers ]

      down

      expect(checks).to eq(old_checks)
      expect(connection.table_exists?(:loans)).to be(false)
      expect([ everything, pointers ]).to eq(before)
      expect { account.locations.insert!({ name: "Sam", name_key: "x", kind: "loan" }) }.to raise_error(ActiveRecord::StatementInvalid, /locations_kind_known/)

      up

      expect([ everything, pointers ]).to eq(before)
      expect_the_new_schema
    end
  end
end
