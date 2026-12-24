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

    it "replaces the price and note of a matching wish with the given ones" do
      described_class.add!(account:, identity:, max_price_cents: 400, note: "cube")
      merged = described_class.add!(account:, identity:, max_price_cents: 250, note: "trade")

      expect([ merged.reload.max_price_cents, merged.note ]).to eq([ 250, "trade" ])
    end

    it "retries once when another request wrote the wish first", :aggregate_failures do
      described_class.add!(account:, identity:)
      calls = 0
      allow(described_class).to receive(:find_by).and_wrap_original do |original, *args, **kwargs|
        calls += 1
        calls == 1 ? nil : original.call(*args, **kwargs) # the first read misses the row another request just wrote
      end

      described_class.add!(account:, identity:, quantity: 2)

      expect(described_class.pluck(:quantity)).to eq([ 3 ])
      expect(calls).to eq(2)
    end

    it "takes the printing's card whatever was passed" do
      wish = described_class.add!(account:, identity: create(:catalog_identity, name: "Shock"), entry: printing)

      expect(wish.reload.identity).to eq(identity)
    end

    it "stores a blank note and finish as nil" do
      wish = described_class.add!(account:, identity:, finish: "", note: "")

      expect([ wish.reload.finish, wish.note ]).to eq([ nil, nil ])
    end

    it "refuses a quantity outside 1..9999, a price outside 0..9999999999 and a note over 200", :aggregate_failures do
      { quantity: [ 0, 10_000 ], max_price_cents: [ -1, 10_000_000_000 ], note: [ "a" * 201 ] }.each do |field, values|
        values.each do |value|
          expect { described_class.add!(account:, identity:, field => value) }
            .to raise_error(ActiveRecord::RecordInvalid) { |error| expect(error.record.errors[field]).to be_present }
        end
      end
      expect(described_class.count).to eq(0)
    end

    it "takes the highest quantity, price and note length" do
      wish = described_class.add!(account:, identity:, quantity: 9_999, max_price_cents: 9_999_999_999, note: "a" * 200)

      expect(wish).to be_persisted
    end

    it "refuses a quantity below 1 that would otherwise merge", :aggregate_failures do
      wish = described_class.add!(account:, identity:, quantity: 5)

      expect { described_class.add!(account:, identity:, quantity: -2) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(wish.reload.quantity).to eq(5)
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

    it "refuses an edit merge over 9,999 and keeps both", :aggregate_failures do
      any = described_class.add!(account:, identity:, quantity: 9_000)
      named = described_class.add!(account:, identity:, entry: printing, quantity: 1)

      expect { named.revise!(entry: nil, finish: nil, quantity: 1_000, max_price_cents: nil, note: nil) }
        .to raise_error(ActiveRecord::RecordInvalid) { |error| expect(error.record).to equal(named) }
      expect(named.errors[:quantity]).to eq([ "A wish can hold at most 9,999. You already want 9,000." ])
      expect([ any.reload.quantity, described_class.find(named.id).quantity ]).to eq([ 9_000, 1 ])
    end

    it "gives the surviving wish the edit's price and note when given, else its own" do
      described_class.add!(account:, identity:, max_price_cents: 400, note: "cube")
      named = described_class.add!(account:, identity:, entry: printing)

      survivor = named.revise!(entry: nil, finish: nil, quantity: 1, max_price_cents: 250, note: nil)

      expect([ survivor.reload.max_price_cents, survivor.note ]).to eq([ 250, "cube" ])
    end

    it "names the printing's present card when edited to any printing" do
      wish = described_class.add!(account:, identity:, entry: printing)
      other_card = create(:catalog_identity, name: "Shock")
      printing.update!(identity: other_card)

      survivor = described_class.find(wish.id).revise!(entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil)

      expect([ survivor.id, survivor.reload.identity, survivor.entry ]).to eq([ wish.id, other_card, nil ])
    end

    it "merges once when two copies of one wish are saved into the merge", :aggregate_failures do
      any = described_class.add!(account:, identity:)
      named = described_class.add!(account:, identity:, entry: printing, quantity: 2)
      first, second = Array.new(2) { described_class.find(named.id) }
      edit = { entry: nil, finish: nil, quantity: 2, max_price_cents: nil, note: nil }

      first.revise!(**edit)

      expect { second.revise!(**edit) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(any.reload.quantity).to eq(3)
    end

    it "writes every given value over a change made after the wish was read" do
      wish = described_class.add!(account:, identity:, max_price_cents: 400, note: "cube")
      stale = described_class.find(wish.id)
      wish.revise!(entry: nil, finish: nil, quantity: 5, max_price_cents: 250, note: "trade")

      stale.revise!(entry: nil, finish: nil, quantity: 1, max_price_cents: 400, note: "cube")

      expect(wish.reload.values_at(:quantity, :max_price_cents, :note)).to eq([ 1, 400, "cube" ])
    end
  end

  describe ".wanted_quantity" do
    it "sums a card's wishes of one account", :aggregate_failures do
      described_class.add!(account:, identity:)
      described_class.add!(account:, identity:, entry: printing, quantity: 2)
      described_class.add!(account: create(:user).account, identity:, quantity: 7)
      described_class.add!(account:, identity: create(:catalog_identity, name: "Shock"), quantity: 5)

      expect(described_class.wanted_quantity(account, identity)).to eq(3)
      expect(described_class.wanted_quantity(nil, identity)).to eq(0)
    end
  end

  describe "the database" do
    def row(**attributes)
      { account_id: account.id, catalog_identity_id: identity.id, catalog_entry_id: nil, finish: nil, quantity: 1,
        created_at: Time.current, updated_at: Time.current }.merge(attributes)
    end

    def insert(**attributes) = described_class.insert_all!([ row(**attributes) ])

    it "refuses a duplicate of an any-printing wish and of a printing wish, whatever card the latter names", :aggregate_failures do
      insert
      insert(catalog_entry_id: printing.id)
      other_card = create(:catalog_identity, name: "Shock")

      expect { insert }.to raise_error(ActiveRecord::RecordNotUnique)
      expect { insert(catalog_entry_id: printing.id, catalog_identity_id: other_card.id) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect { insert(finish: "foil") }.to change(described_class, :count).by(1) # the control: a finish makes another wish
    end

    it "refuses an out-of-range row", :aggregate_failures do
      [ { quantity: 0 }, { quantity: 10_000 }, { max_price_cents: -1 }, { max_price_cents: 10_000_000_000 }, { note: "a" * 201 } ].each do |bad|
        expect { insert(**bad) }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint failed/), bad.keys.first.to_s
      end
    end
  end
end
