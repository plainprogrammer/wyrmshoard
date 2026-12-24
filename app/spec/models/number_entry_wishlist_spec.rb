require "rails_helper"

# Spec 118: a line that goes to the wish list, added and taken back.
RSpec.describe NumberEntry do
  let(:account) { create(:user).account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def add(quantity: 1, finish: "nonfoil", to: entry, line_key: SecureRandom.hex(16))
    described_class.add!(account:, entry: to, quantity:, finish:, line_key:, destination: "wishlist").line
  end

  it "a wish line writes a wish and no lot", :aggregate_failures do
    line = add(quantity: 2)
    expect(account.wishes.sole).to have_attributes(entry:, finish: "nonfoil", quantity: 2, max_price_cents: nil, note: nil)
    expect(account.lots).to be_empty
    expect(line).to have_attributes(wish: account.wishes.sole, lot: nil, to_wishlist?: true)
  end

  it "undoing it removes the wish", :aggregate_failures do
    line = add
    expect(line.undo!).to be(false)
    expect(account.wishes).to be_empty
    expect(line.reload.undone_at).to be_present
  end
end
