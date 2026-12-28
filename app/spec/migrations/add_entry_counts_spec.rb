require "rails_helper"
require Rails.root.join("db/migrate/20261227120000_add_entry_counts")

# Spec 174 Data Model: the migration adds one nullable column to `households` and one to `bulk_removals`, and reverses
# without copying either table, which for `households` would delete every invitation code through its cascade. The
# examples commit their rows.
RSpec.describe AddEntryCounts, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.column_exists?(:households, :entry_count)
    reset
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def reset = [ Household, BulkRemoval ].each(&:reset_column_information)

  def down = context.run(:down, 2026_12_27_120000).tap { reset }

  def up = context.run(:up, 2026_12_27_120000).tap { reset }

  def rows
    %w[households memberships accounts household_invitations bulk_removals].to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a.map { it.except("entry_count", "entries_before") } ]
    end
  end

  def column(table, name) = connection.columns(table).find { it.name == name }

  it "adds both columns and reverses without losing a row", :aggregate_failures do
    owner = create(:user)
    join_household(create(:user), of: owner)
    Household::Invitation.create_or_keep!(owner.membership.reload.household)
    create(:user)
    BulkRemoval.create!(session: owner.sessions.create!, account: owner.account, copies: 1, lots_data: [ { "quantity" => 1 } ])
    before = rows
    expect(before.transform_values(&:size))
      .to eq("households" => 2, "memberships" => 3, "accounts" => 4, "household_invitations" => 1, "bulk_removals" => 1)

    down
    expect([ column(:households, "entry_count"), column(:bulk_removals, "entries_before") ]).to eq([ nil, nil ])
    expect(rows).to eq(before)

    up
    expect([ column(:households, "entry_count"), column(:bulk_removals, "entries_before") ]).to all(have_attributes(type: :integer, null: true, default: nil))
    expect(connection.select_values("SELECT entry_count FROM households")).to eq([ nil, nil ])
    expect(rows).to eq(before)
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
