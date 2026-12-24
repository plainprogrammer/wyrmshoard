require "rails_helper"

RSpec.describe Wish, type: :model do
  let(:account) { create(:user).account }
  let(:printing) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:identity) { printing.identity }

  describe ".add!" do
    it "merges a wish for the same card and finish", :aggregate_failures do
      first = described_class.add!(account:, identity:, quantity: 2, max_price_cents: 400, note: "cube")
      merged = described_class.add!(account:, identity:, quantity: 1)

      expect(merged.id).to eq(first.id)
      expect([ merged.quantity, merged.max_price_cents, merged.note, merged.previously_new_record? ]).to eq([ 3, 400, "cube", false ])
    end

    it "keeps a printing wish and an any-printing wish of one card apart" do
      described_class.add!(account:, identity:)
      described_class.add!(account:, identity:, entry: printing)

      expect(account.wishes.count).to eq(2)
    end

    it "refuses a sum over 9,999", :aggregate_failures do
      wish = described_class.add!(account:, identity:, quantity: 9_000)

      expect { described_class.add!(account:, identity:, quantity: 1_000) }
        .to raise_error(ActiveRecord::RecordInvalid, /A wish can hold at most 9,999\. You already want 9,000\./)
      expect(wish.reload.quantity).to eq(9_000)
    end

    it "merges into a printing wish whose card has moved", :aggregate_failures do
      moved = described_class.add!(account:, identity:, entry: printing, finish: "foil")
      other_card = create(:catalog_identity, name: "Shock")
      any = described_class.add!(account:, identity: other_card, finish: "foil")
      printing.update!(identity: other_card)

      described_class.add!(account:, identity: other_card, entry: printing, finish: "foil", quantity: 2)

      expect(moved.reload.quantity).to eq(3)
      expect(moved.identity).to eq(other_card)
      expect(any.reload.quantity).to eq(1)
    end
  end

  describe "#revise!" do
    it "merges an edit into the matching wish", :aggregate_failures do
      any = described_class.add!(account:, identity:)
      named = described_class.add!(account:, identity:, entry: printing, quantity: 2)

      survivor = named.revise!(entry: nil, finish: nil, quantity: 2, max_price_cents: nil, note: nil)

      expect([ survivor.id, survivor.quantity ]).to eq([ any.id, 3 ])
      expect(described_class.exists?(named.id)).to be(false)
    end

    it "clears a blanked price and note when nothing merges" do
      wish = described_class.add!(account:, identity:, max_price_cents: 400, note: "cube")

      wish.revise!(entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil)

      expect([ wish.reload.max_price_cents, wish.note ]).to eq([ nil, nil ])
    end
  end
end
