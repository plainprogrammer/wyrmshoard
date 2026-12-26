require "rails_helper"

# Issue #548: the other Save of a double send lands between this request's read of the lot and its write.
RSpec.describe "Sending one lot's edit twice", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:lot) { create(:lot, account:, entry:, finish: "nonfoil", condition: "near_mint", quantity: 3) }

  before { sign_in_as(user) }

  # Runs the block once, after the request has read the lot and before it writes: the controller builds its form between
  # the two.
  def between_read_and_write
    ran = false
    allow(Lot::Form).to receive(:new).and_wrap_original do |original, **attributes|
      yield unless ran
      ran = true
      original.call(**attributes)
    end
  end

  def save
    patch lot_path(lot), params: { lot: { quantity: "3", finish: "nonfoil", condition: "lightly_played", price_paid: "" },
                                   shown_quantity: "3", shown_location: "" }
  end

  it "answers 404 and adds no copy when the other save merged the lot meanwhile", :aggregate_failures do
    twin = create(:lot, account:, entry:, finish: "nonfoil", condition: "lightly_played", quantity: 1)
    between_read_and_write do
      account.lots.find(lot.id).revise!({ condition: "lightly_played" }, shown_quantity: "3", shown_location: "")
    end

    save

    expect(response).to have_http_status(:not_found)
    expect(flash[:notice]).to be_nil
    expect(account.lots.pluck(:id, :quantity)).to eq([ [ twin.id, 4 ] ])
  end

  it "answers 404 and brings nothing back when the lot was removed meanwhile", :aggregate_failures do
    between_read_and_write { account.lots.find(lot.id).remove! }

    save

    expect(response).to have_http_status(:not_found)
    expect(flash[:notice]).to be_nil
    expect(account.lots).to be_empty
  end
end
