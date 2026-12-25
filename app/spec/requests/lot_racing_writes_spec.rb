require "rails_helper"

# Spec 139 decision 10, AC-6.1 to 6.3: an edit or a removal page drawn before copies moved away, sent after.
RSpec.describe "Sending a lot's page after copies moved", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let(:box) { create(:location, account:, name: "Long box") }
  let(:lot) { create(:lot, account:, entry:, finish: "nonfoil", condition: "near_mint", quantity: 3) }

  before { sign_in_as(user) }

  def page_html = Nokogiri::HTML5(response.body)

  def field(name) = page_html.at_css(%(input[name="#{name}"]))&.[]("value")

  # Another tab's move, made between the page and its send.
  def move(copies) = Lot::Move.new(lot: account.lots.find(lot.id), to: box, copies:).call!

  def save(shown_quantity:, **fields)
    patch lot_path(lot), params: { lot: { quantity: "3", finish: "nonfoil", condition: "near_mint", price_paid: "" }.merge(fields), shown_quantity: }
  end

  it "answers the old edit page with 422, the current quantity and the sentence", :aggregate_failures do
    twin = create(:lot, account:, entry:, finish: "nonfoil", condition: "lightly_played", quantity: 1)
    get edit_lot_path(lot)
    expect(field("shown_quantity")).to eq("3")
    move("2")

    save(shown_quantity: "3", condition: "lightly_played")

    expect(response).to have_http_status(:unprocessable_content)
    expect(page_html.at_css("#lot_quantity-error").text).to include(Lot::CHANGED)
    expect([ field("lot[quantity]"), field("shown_quantity") ]).to eq([ "1", "1" ])
    expect([ twin.reload.quantity, lot.reload.quantity ]).to eq([ 1, 1 ])

    save(shown_quantity: "1", condition: "lightly_played", quantity: "1")

    expect(response).to have_http_status(:see_other)
    expect(twin.reload.quantity).to eq(2)
  end

  it "keeps the shown quantity through another refusal", :aggregate_failures do
    move("2")

    save(shown_quantity: "3", price_paid: "abc")

    expect(response).to have_http_status(:unprocessable_content)
    expect(field("shown_quantity")).to eq("3")
    expect(lot.reload.quantity).to eq(1)
  end

  # A pin: the request reads the lot after the move, so this holds without the re-read inside the write.
  it "says the copies it removed", :aggregate_failures do
    move("2")

    delete lot_path(lot)
    follow_redirect!

    expect(response.body).to include("Removed 1 × #{entry.name}")
    expect(account.lots.sole).to have_attributes(location: box, quantity: 2)
  end

  # A pin, likewise.
  it "answers 404 for a removal of a lot that has moved", :aggregate_failures do
    create(:lot, account:, entry:, finish: "nonfoil", condition: "near_mint", quantity: 1, location: box)
    move("3")

    delete lot_path(lot)

    expect(response).to have_http_status(:not_found)
    expect(flash[:notice]).to be_nil
    expect(account.lots.sole.quantity).to eq(4)
  end
end
