require "rails_helper"

# Spec 068 AC-1.5, AC-1.8, AC-1.9: the add page's form parses text and puts a sentence on the field it belongs to.
RSpec.describe Deck::Proxy::Addition, type: :model do
  let(:account) { create(:user).account }
  let(:deck) { create(:deck, account:) }
  let(:entry) { create(:mtg_printing).entry }

  def addition(**attrs) = described_class.new(account:, zone: deck.zone("main"), entry:, finish: "foil", quantity: "2", **attrs)

  it "saves a valid add and exposes the proxy", :aggregate_failures do
    form = addition

    expect(form.save).to be(true)
    expect(form.proxy.quantity).to eq(2)
  end

  it "reads the quantity as whole text from 1 to 9,999 (AC-1.8)", :aggregate_failures do
    [ "", "0", "-1", "2.5", "abc", "10000", " " ].each do |text|
      form = addition(quantity: text)

      expect(form.save).to be(false), text.inspect
      expect(form.errors[:quantity]).to eq([ "Enter a number from 1 to 9,999." ])
    end
    expect(Deck::Proxy.count).to eq(0)
  end

  it "puts the finish sentences on :finish (AC-1.8)", :aggregate_failures do
    expect(addition(finish: "").tap(&:save).errors[:finish]).to eq([ "Choose a finish." ])
    expect(addition(finish: "etched").tap(&:save).errors[:finish]).to eq([ "That finish isn't available for this printing." ])
  end

  # `Deck::Proxy.add!` retries inside the form's own transaction (spec 165), so its savepoint must take the failed insert.
  it "still merges after losing a race on the unique index", :aggregate_failures do
    addition(quantity: "3").save
    calls = 0
    allow(Deck::Proxy).to receive(:find_by).and_wrap_original do |original, *args, **kwargs|
      calls += 1
      calls == 1 ? nil : original.call(*args, **kwargs) # the first read misses the row another request just wrote
    end

    expect(addition.save).to be(true)
    expect(Deck::Proxy.pluck(:quantity)).to eq([ 5 ])
  end

  it "puts the cap sentence on :quantity and keeps the proxy as it was (AC-1.9)", :aggregate_failures do
    addition(quantity: "9990").save
    form = addition(quantity: "10")

    expect(form.save).to be(false)
    expect(form.errors[:quantity]).to eq([ Deck::Proxy::FULL_MESSAGE ])
    expect(Deck::Proxy.pick(:quantity)).to eq(9_990)
  end
end
