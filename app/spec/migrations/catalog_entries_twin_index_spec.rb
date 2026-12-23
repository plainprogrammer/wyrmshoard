require "rails_helper"

# Spec 101 data model, AC-6.7: the twin lookup (the same set, number and language) reads catalog_entries by an index that
# holds all three, so a table page's up to 120 sets are not each filtered entry by entry. The migration only adds.
RSpec.describe "The composite index for the twin lookup", type: :model do
  def indexes = ActiveRecord::Base.connection.indexes("catalog_entries")

  def twin_index = indexes.find { |index| index.name == "index_catalog_entries_on_set_number_language" }

  it "exists on the set, number and language, in that order and not unique", :aggregate_failures do
    expect(twin_index).not_to be_nil
    expect(twin_index.columns).to eq(%w[catalog_set_id number language])
    expect(twin_index.unique).to be(false)
  end

  it "leaves the catalog_set_id index in place" do
    expect(indexes.map(&:name)).to include("index_catalog_entries_on_catalog_set_id")
  end

  it "is what a lookup by set, number and language plans to use", :aggregate_failures do
    sql = Catalog::Entry.where(catalog_set_id: [ 1, 2 ], number: %w[1 2], language: "en").to_sql
    plan = ActiveRecord::Base.connection.select_rows("EXPLAIN QUERY PLAN #{sql}").flatten.join(" ")

    expect(plan).to include("index_catalog_entries_on_set_number_language")
  end
end
