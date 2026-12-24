require "rails_helper"

# The one home of the "You own" rule (spec 110 decision 6, Open Question 4): an exact match. A change of the rule changes
# this file and the class, nothing else.
RSpec.describe Wish::OwnedCounts, type: :model do
  let(:account) { create(:user).account }
  let(:card) { create(:catalog_identity) }
  let(:first_printing) { printing(number: "1") }
  let(:second_printing) { printing(number: "2") }

  def printing(number:, identity: card)
    create(:mtg_printing, entry: create(:catalog_entry, identity:, number:), finishes: %w[nonfoil foil]).entry
  end

  def wish(entry: nil, finish: nil, of: account)
    create(:wish, account: of, identity: entry&.identity || card, entry:, finish:)
  end

  def counts(wishes) = described_class.for(account, wishes).values_at(*wishes.map(&:id))

  it "counts owned copies exactly" do # AC-3.2
    deck = create(:deck, account:)
    Lot.add!(account:, entry: first_printing, finish: "foil")
    Lot.add!(account:, entry: first_printing)
    create_lot_in_zone(deck, "main", entry: second_printing, finish: "nonfoil", quantity: 2)
    create(:deck_proxy, account:, zone: deck.zone("main"), entry: first_printing, quantity: 5)

    wishes = [ wish, wish(finish: "foil"), wish(entry: first_printing), wish(entry: second_printing, finish: "nonfoil") ]

    expect(counts(wishes)).to eq([ 4, 1, 2, 2 ])
  end

  it "reads 0 for a wish nothing matches, and ignores another card's copies" do
    Lot.add!(account:, entry: printing(number: "9", identity: create(:catalog_identity, name: "Shock")))

    expect(counts([ wish, wish(entry: first_printing) ])).to eq([ 0, 0 ])
  end

  it "does not count another account's copies" do
    other = create(:user).account
    Lot.add!(account: other, entry: first_printing, quantity: 3)
    Lot.add!(account:, entry: first_printing)

    expect(counts([ wish, wish(entry: first_printing) ])).to eq([ 1, 1 ])
  end

  it "counts a printing wish's copies after its printing moved card", :aggregate_failures do
    named = wish(entry: first_printing)
    any = wish
    Lot.add!(account:, entry: first_printing, quantity: 2)
    first_printing.update!(identity: create(:catalog_identity, name: "Shock"))

    expect(counts([ named ])).to eq([ 2 ])
    expect(counts([ named, any ])).to eq([ 2, 0 ])
  end

  it "runs one statement whatever the number of wishes", :aggregate_failures do
    wishes = [ wish, wish(finish: "foil"), wish(entry: first_printing), wish(entry: second_printing) ]
    Lot.add!(account:, entry: first_printing)

    expect(count_queries { described_class.for(account, wishes) }).to eq(1)
    expect(count_queries { described_class.for(account, []) }).to eq(0)
  end
end
