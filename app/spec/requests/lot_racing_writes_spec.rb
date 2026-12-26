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

  def save(shown_quantity:, shown_location: nil, **fields)
    patch lot_path(lot),
      params: { lot: { quantity: "3", finish: "nonfoil", condition: "near_mint", price_paid: "" }.merge(fields), shown_quantity:, shown_location: }.compact
  end

  def chosen_location = page_html.at_css('select[name="lot[location_id]"] option[selected]')&.[]("value")

  def move_all_with_move_copies(to) = Lot::Move.new(lot: account.lots.find(lot.id), to:).call!

  def move_all_with_move_to(to)
    Lot::BulkMove.new(account:, lots: account.lots.where(id: lot.id), to:, sort: CollectionTable::Sort.parse(nil, nil)).apply!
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

  [ [ "Move copies", :move_all_with_move_copies ], [ "Move to…", :move_all_with_move_to ] ].each do |way, mover|
    it "answers the old edit page with 422 and the new place after every copy moved with #{way}", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one page, sent twice
      lot.update!(location: box)
      shelf = create(:location, account:, name: "Shelf")
      get edit_lot_path(lot)
      expect(field("shown_location")).to eq(box.id.to_s)
      send(mover, shelf)

      save(shown_quantity: "3", shown_location: box.id.to_s, location_id: box.id.to_s, price_paid: "1.50")

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_html.at_css("#lot_location_id-error")&.text&.squish).to eq(Lot::MOVED)
      expect(page_html.at_css('select[name="lot[location_id]"]')["aria-describedby"]).to eq("lot_location_id-error")
      expect([ chosen_location, field("shown_location") ]).to eq([ shelf.id.to_s ] * 2)
      expect(lot.reload).to have_attributes(location: shelf, quantity: 3, price_paid_cents: nil)

      save(shown_quantity: "3", shown_location: shelf.id.to_s, location_id: shelf.id.to_s, price_paid: "1.50")

      expect(response).to have_http_status(:see_other)
      expect(lot.reload).to have_attributes(location: shelf, price_paid_cents: 150)
    end
  end

  it "says the lot was moved when no place is left to choose (#586)", :aggregate_failures do
    lot.update!(location: box)
    get edit_lot_path(lot)
    Lot::Move.new(lot: account.lots.find(lot.id), to: nil).call!
    box.destroy!

    save(shown_quantity: "3", shown_location: box.id.to_s, location_id: "")

    expect(response).to have_http_status(:unprocessable_content)
    expect(page_html.at_css("#lot_location_id-error")&.text&.squish).to eq(Lot::MOVED)
    expect(page_html.at_css('select[name="lot[location_id]"]')).to be_nil
    expect(page_html.at_css(".c-field__hint a[href='#{locations_path}']")).to be_present
    expect(field("shown_location")).to eq("")

    patch lot_path(lot), params: { lot: { quantity: "3", finish: "nonfoil", condition: "near_mint", price_paid: "1.50" },
      shown_quantity: "3", shown_location: "" } # the redrawn form has no Location field

    expect(response).to have_http_status(:see_other)
    expect(lot.reload).to have_attributes(location: nil, price_paid_cents: 150)
  end

  it "keeps the shown place through another refusal", :aggregate_failures do
    lot.update!(location: box)
    move_all_with_move_copies(create(:location, account:, name: "Shelf"))

    save(shown_quantity: "3", shown_location: box.id.to_s, location_id: box.id.to_s, price_paid: "abc")

    expect(response).to have_http_status(:unprocessable_content)
    expect([ chosen_location, field("shown_location") ]).to eq([ box.id.to_s ] * 2)
  end

  it "puts the lot's place in the redraw of a send that shows none", :aggregate_failures do
    lot.update!(location: box)

    save(shown_quantity: "3", price_paid: "abc")

    expect(response).to have_http_status(:unprocessable_content)
    expect(field("shown_location")).to eq(box.id.to_s)
  end

  it "puts the lot's quantity in the redraw of a send that shows none", :aggregate_failures do
    save(shown_quantity: nil, quantity: "2", price_paid: "abc")

    expect(response).to have_http_status(:unprocessable_content)
    expect([ field("lot[quantity]"), field("shown_quantity") ]).to eq([ "2", "3" ])
  end

  # A pin: the other pages that draw the lot's fields pass no shown place.
  it "adds no shown place to the page that adds a copy", :aggregate_failures do
    get new_catalog_entry_lot_path(entry)

    expect(response).to have_http_status(:ok)
    expect(field("shown_location")).to be_nil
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
