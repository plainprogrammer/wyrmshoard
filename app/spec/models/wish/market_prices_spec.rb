require "rails_helper"

# Spec 124 decisions 1 to 4, 6 and 8: which market price each wish shows, and what the note under the list is built from.
RSpec.describe Wish::MarketPrices, type: :model do
  let(:account) { create(:user).account }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:set) { create(:catalog_set) }

  around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

  def printing(number: "1", language: "en", finishes: %w[nonfoil foil], **attributes)
    create(:mtg_printing, finishes:, entry: create(:catalog_entry, identity:, set:, number:, language:, **attributes)).entry
  end

  def wish(entry: nil, finish: nil, **attributes) = create(:wish, account:, identity:, entry:, finish:, **attributes)

  def read(wishes, currency: "USD") = described_class.read(account.wishes.where(id: wishes.map(&:id)).preload(:identity, :entry).to_a, currency:)

  def shown(one, currency: "USD") = read([ one ], currency:).for(one)

  it "reads a named printing's named finish, tagged at or under the price", :aggregate_failures do
    entry = printing
    seed_market_price(entry, 310, finish: "foil")
    finish_price_run(on: Date.new(2026, 11, 12))

    market = shown(wish(entry:, finish: "foil", max_price_cents: 400))

    expect(market.reading.cents).to eq(310)
    expect(market).not_to be_from
    expect(market).to be_at_or_under
  end

  it "reads the lowest over the card's printings, marked from", :aggregate_failures do
    seed_market_price(printing(number: "1"), 200)
    seed_market_price(printing(number: "2"), 142)
    finish_price_run(on: Date.new(2026, 11, 12))

    market = shown(wish)

    expect(market.reading.cents).to eq(142)
    expect(market).to be_from
  end

  it "answers nil for a type with no price source", :aggregate_failures do
    one = wish(entry: printing)
    unregister_price_source
    prices = read([ one ])

    expect(prices.for(one)).to be_nil
    expect(prices.summary([ one ])).to be_nil
  end
end
