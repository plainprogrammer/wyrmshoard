require "rails_helper"

# Spec 141 FR-1, FR-2: a whole deck moved between a member's own collection and the household's.
RSpec.describe Deck::Crossing, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def own = member.account

  def deck_of(account, name: "Goblins") = create(:deck, account:, name:)

  def furnished(account)
    deck = deck_of(account)
    create(:lot, account:, entry:, finish: "nonfoil", quantity: 2, location: deck.zone("main"))
    create(:deck_proxy, account:, zone: deck.zone("main"), entry:, quantity: 3)
    deck
  end

  def crossing(deck, to: "shared", stamp: Household::Crossing.stamp(shared))
    described_class.new(user: member, to:, stamp:, deck_id: deck.location_id)
  end

  def state = [ Location, Deck, Lot, Deck::Proxy ].map { it.order(:id).map(&:attributes) }

  it "moves a deck whole", :aggregate_failures do
    deck = furnished(own)

    moved = crossing(deck).call!

    expect(moved.name).to eq("Goblins")
    expect([ own.locations.count, own.decks.count, own.lots.count, own.deck_proxies.count ]).to eq([ 0, 0, 0, 0 ])
    arrived = shared.decks.sole
    expect(arrived.name).to eq("Goblins")
    expect(shared.lots.sole).to have_attributes(location: arrived.zone("main"), quantity: 2)
    expect(shared.deck_proxies.sole).to have_attributes(zone: arrived.zone("main"), quantity: 3)
  end

  it "refuses a taken name and writes nothing", :aggregate_failures do
    deck = furnished(own)
    create(:location, account: shared, name: "goblins")
    before = state

    expect { crossing(deck).call! }.to raise_error(described_class::Blocked) { expect(it.reason).to eq(:name_taken) }
    expect(state).to eq(before)
  end
end
