require "rails_helper"
require Rails.root.join("db/migrate/20261226130000_add_plan_key_to_households")

# Spec 162 AC-3.1: the migration adds one column to `households` and reverses without copying the table, which inside the
# migration's transaction would delete every invitation code through its cascade. The examples commit their rows.
RSpec.describe AddPlanKeyToHouseholds, :backup, :committed, type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless connection.column_exists?(:households, :plan_key)
    Household.reset_column_information
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_26_130000).tap { Household.reset_column_information }

  def up = context.run(:up, 2026_12_26_130000).tap { Household.reset_column_information }

  def rows
    %w[households memberships accounts household_invitations].to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{table} ORDER BY id").to_a.map { it.except("plan_key") } ]
    end
  end

  it "adds free to every household and reverses without losing a row", :aggregate_failures do
    owner = create(:user)
    join_household(create(:user), of: owner)
    Household::Invitation.create_or_keep!(owner.membership.reload.household)
    create(:user)
    before = rows
    expect(before.transform_values(&:size)).to eq("households" => 2, "memberships" => 3, "accounts" => 4, "household_invitations" => 1)

    down
    expect(connection.column_exists?(:households, :plan_key)).to be(false)
    expect(rows).to eq(before)

    up
    expect(connection.columns(:households).find { it.name == "plan_key" }).to have_attributes(type: :string, null: false, default: "free")
    expect(connection.select_values("SELECT plan_key FROM households")).to eq(%w[free free])
    expect(rows).to eq(before)
  end

  it "runs again with nothing left to do" do
    expect { described_class.new.migrate(:up) }.not_to raise_error
  end
end
