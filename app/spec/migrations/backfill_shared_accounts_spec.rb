require "rails_helper"
require Rails.root.join("db/migrate/20261224160002_backfill_shared_accounts")

# Spec 123 decision 1, AC-1.2: a household collection for every household that already has two or more members, by SQL,
# idempotent. Going down takes away the empty ones only. The examples commit their rows (:committed).
RSpec.describe BackfillSharedAccounts, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }
  let(:owner) { create(:user, name: "Ada") }
  let(:alone) { create(:user, name: "Cy") }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    context.run(:up, version) # the Migrator skips a version that is recorded
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def version = 2026_12_24_160002

  def run_up = described_class.new.migrate(:up)

  # A household of two with no collection, as a volume of the last build holds one.
  def two_member_household
    join_household(create(:user, name: "Sam"), of: owner)
    connection.execute("DELETE FROM accounts WHERE kind = 'shared'")
    owner.membership.reload.household
  end

  def shared_accounts = connection.select_rows("SELECT household_id, currency FROM accounts WHERE kind = 'shared' ORDER BY id")

  def snapshot
    (connection.tables - %w[schema_migrations ar_internal_metadata]).sort.to_h do |table|
      [ table, connection.select_rows("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY 1") ]
    end
  end

  it "turns the migration's transaction off, so each batch is its own short write" do
    expect(described_class.disable_ddl_transaction).to be(true)
  end

  it "makes one for a household of two or more only, once, and changes no other row (AC-1.2)", :aggregate_failures do
    allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR"))
    alone.sessions.create!
    household = two_member_household
    owner.sessions.create!
    before = snapshot

    run_up
    run_up

    expect(shared_accounts).to eq([ [ household.id, "EUR" ] ])
    after = snapshot
    expect(after.except("accounts")).to eq(before.except("accounts"))
    expect(after.fetch("accounts") - before.fetch("accounts")).to have_attributes(size: 1)
    expect(before.fetch("accounts") - after.fetch("accounts")).to be_empty
    expect_household_invariants!
  end

  it "resets its members' sessions, so a choice never means a collection made after it (spec 123 decision 2)" do
    two_member_household
    session = owner.sessions.create!(shared_collection: true)

    run_up

    expect(session.reload.shared_collection).to be(false)
  end

  it "works in batches" do
    stub_const("#{described_class.name}::BATCH", 1)
    two_member_household
    join_household(create(:user), of: alone)
    connection.execute("DELETE FROM accounts WHERE kind = 'shared'")

    described_class.name.constantize.new.migrate(:up)

    expect(shared_accounts.size).to eq(2)
  end

  it "reversing removes a collection that holds nothing, and a stored upload's attachment with it", :aggregate_failures do
    two_member_household
    run_up
    account = Account.shared.sole
    ImportUpload.store!(account:, user: owner, bytes: "{}", plan: ImportHelpers::FakePlan.new("fingerprint"))

    context.run(:down, version)

    expect(shared_accounts).to be_empty
    expect(connection.select_value("SELECT COUNT(*) FROM import_uploads")).to eq(0)
    expect(connection.select_value("SELECT COUNT(*) FROM active_storage_attachments")).to eq(0)
    expect(connection.select_rows("PRAGMA foreign_key_check")).to be_empty
  end

  { "a copy" => ->(account) { FactoryBot.create(:lot, account:) },
    "a place" => ->(account) { FactoryBot.create(:location, account:) },
    "a wish" => ->(account) { FactoryBot.create(:wish, account:) } }.each do |holding, fill|
    it "reversing stops, naming the household, when a collection holds #{holding}", :aggregate_failures do
      two_member_household
      run_up
      fill.call(Account.shared.sole)

      expect { context.run(:down, version) }.to raise_error(StandardError, /Ada's household/)
      expect(shared_accounts.size).to eq(1)
    end
  end
end
