require "rails_helper"

# Spec 173 FR-4: the sitting of build mode, one per collection, member and deck.
RSpec.describe Deck::BuildSitting, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:) }

  it "keeps one sitting per account, member and deck" do
    first = described_class.start!(account:, user:, deck:)

    expect(described_class.start!(account:, user:, deck:)).to eq(first)
  end

  it "gives another member and another deck their own" do
    first = described_class.start!(account:, user:, deck:)
    others = [ described_class.start!(account:, user: create(:user), deck:),
               described_class.start!(account:, user:, deck: create(:deck, account:, name: "Other")) ]

    expect(others).not_to include(first)
  end

  it "reads none before the first change, and none after it is finished", :aggregate_failures do
    expect(described_class.of(account:, user:, deck:)).to be_nil
    described_class.start!(account:, user:, deck:)
    described_class.finish!(account:, user:, deck:)

    expect(described_class.of(account:, user:, deck:)).to be_nil
    expect { described_class.finish!(account:, user:, deck:) }.not_to raise_error
  end

  it "goes with its deck" do
    described_class.start!(account:, user:, deck:)

    expect { deck.remove! }.to change(described_class, :count).from(1).to(0)
  end

  it "keeps the sitting when its cuts place goes", :aggregate_failures do
    place = create(:location, account:)
    sitting = described_class.choose!(account:, user:, deck:, location: place)
    expect(sitting.reload.cuts_location).to eq(place)

    place.destroy!

    expect(sitting.reload.cuts_location).to be_nil
  end

  it "numbers each action" do
    sitting = described_class.start!(account:, user:, deck:)
    sitting.record!({ "kind" => "a" })
    sitting.record!({ "kind" => "b" })

    expect([ sitting.action_number, sitting.reload.action ]).to eq([ 2, { "kind" => "b" } ])
  end
end
