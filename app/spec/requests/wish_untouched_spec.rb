require "rails_helper"

# Spec 110 AC-6.2: only the collector changes a wish. Every way copies reach the collection, or move in it, leaves it alone.
RSpec.describe "A wish, while copies are added", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:set) { create(:catalog_set, code: "mh3") }
  let(:entry) do
    create(:catalog_entry, set:, number: "1", identity: create(:catalog_identity, name: "Lightning Bolt"), name: "Lightning Bolt").tap do
      create(:mtg_printing, entry: it, finishes: %w[nonfoil foil])
    end
  end

  before do
    sign_in_as(user)
    create(:wish, account:, identity: entry.identity, quantity: 4)
    create(:wish, account:, entry:, finish: "nonfoil", quantity: 2, max_price_cents: 100, note: "cube")
  end

  def stored = account.wishes.order(:id).map(&:attributes)

  # The block must add to or change the account's lots, so an example can't pass on a request that did nothing.
  def expect_untouched
    before = stored
    lots = -> { account.lots.order(:id).map { it.attributes.values_at("quantity", "location_id") } }
    held = lots.()

    yield

    expect(lots.()).not_to eq(held), "the collection didn't change: #{response.status}"
    expect(stored).to eq(before)
  end

  it "stays when a copy is added from the card page" do
    expect_untouched do
      post catalog_entry_lots_path(entry), params: { lot: { quantity: "2", finish: "nonfoil", condition: "near_mint", price_paid: "", location_id: "" } }
    end
  end

  it "stays through a quick add" do
    expect_untouched { post catalog_entry_quick_add_path(entry) }
  end

  it "stays through number entry" do
    expect_untouched do
      post collection_number_entry_lines_path, params: { type: entry.collectible_type, set: set.code, language: "en",
        line: { number: "1", quantity: "2", finish: "nonfoil", line_key: SecureRandom.hex(16) } }
    end
  end

  it "stays through a scanner sitting" do
    expect_untouched do
      post scanner_sitting_entries_path, params: { entry: { printing: entry.external_key, finish: "nonfoil", reading_key: "a" * 32 } },
        headers: { "Accept" => "text/vnd.turbo-stream.html" }
    end
  end

  it "stays when copies move" do
    lot = create(:lot, account:, entry:, finish: "nonfoil", quantity: 2)
    place = create(:location, account:)

    expect_untouched { post lot_move_path(lot), params: { move: { copies: "1", location_id: place.id.to_s } } }
  end

  it "stays when an import is applied" do
    upload = store_import!(account:, data: import_file(user, [ import_row(entry, quantity: 3, finish: "nonfoil") ]))

    expect_untouched { post collection_import_path, params: { fingerprint: upload.fingerprint, confirm_removal: "1" } }
  end
end
