require "rails_helper"
require Rails.root.join("db/migrate/20261225120000_replace_catalog_entries_identity_index")

# Spec 137 AC-2.1 and AC-2.2 (#570): the index on the card alone gives way to one that also holds the columns the lookups
# filter by. The migration changes indexes only, going down and up, through the Migrator as db:rollback does. The examples
# commit their rows (:committed empties the database around them).
RSpec.describe ReplaceCatalogEntriesIdentityIndex, :backup, :committed, type: :model do
  let(:old_index) { "index_catalog_entries_on_catalog_identity_id" }
  let(:new_index) { "index_catalog_entries_on_identity_retired_kind_type" }
  let(:others) do
    %w[index_catalog_entries_on_catalog_set_id index_catalog_entries_on_collectible_type_and_external_key
       index_catalog_entries_on_kind_and_retired_at index_catalog_entries_on_set_number_language]
  end

  around do |example|
    ActiveRecord::Migration.verbose = false
    example.run
  ensure
    up unless index_names.include?(new_index)
    ActiveRecord::Migration.verbose = true
  end

  def context = ActiveRecord::Base.connection_pool.migration_context

  def down = context.run(:down, 2026_12_25_120000)

  def up = context.run(:up, 2026_12_25_120000)

  def connection = ActiveRecord::Base.connection

  def indexes = connection.indexes("catalog_entries")

  def index_names = indexes.map(&:name)

  def rows = connection.select_rows("SELECT * FROM catalog_entries ORDER BY id")

  it "leaves an index on the card, retirement, kind and type, none on the card alone and the others (AC-2.1)", :aggregate_failures do
    index = indexes.find { it.name == new_index }

    expect(index.columns).to eq(%w[catalog_identity_id retired_at kind collectible_type])
    expect(index.unique).to be(false)
    expect(index_names).to match_array(others + [ new_index ])
  end

  it "swaps the two indexes going down and up, and changes no row (AC-2.2)", :aggregate_failures do
    create(:catalog_entry)
    create(:catalog_entry, :retired)
    before = rows

    down
    expect(index_names).to match_array(others + [ old_index ])
    expect(rows).to eq(before)

    up
    expect(index_names).to match_array(others + [ new_index ])
    expect(rows).to eq(before)
  end
end
