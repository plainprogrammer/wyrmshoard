require "rails_helper"

RSpec.describe Prices::TrackedPrintings, type: :model do
  it "reads only catalog_entry_id of lots, with no account" do
    entry = create(:catalog_entry, collectible_type: "widgets", external_key: "w-1")
    create(:lot, entry:)

    expect(described_class.ids("widgets")).to include(entry.id)
  end
end
