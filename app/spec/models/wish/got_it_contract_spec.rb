require "rails_helper"

RSpec.describe Wish::GotIt, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:session) { user.sessions.create! }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  it "adds the copies and lowers the wish, and Undo puts both back", :aggregate_failures do
    pending "Got it and its Undo are not built yet" # the task that lands the second of them removes this line
    wish = create(:wish, account:, entry:, finish: "foil", quantity: 3)
    got_it = described_class.new(session:, wish:, printing_key: nil, location: nil,
      fields: { quantity: "2" }, shown: described_class.shown_for(wish))

    expect(got_it.save).to eq(:done)
    expect(account.lots.sole.quantity).to eq(2)
    expect(wish.reload.quantity).to eq(1)

    account.wish_acquisitions.sole.undo!

    expect(account.lots).to be_empty
    expect(wish.reload.quantity).to eq(3)
  end
end
