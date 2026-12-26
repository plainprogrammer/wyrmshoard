require "rails_helper"

# Spec 154, issue #594: a move or return form sent twice acts once. Each example sends the form as its page drew it, so what a
# page shows of a lot is read from the page and never typed here.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the collections, the places and the card each page's examples start from
RSpec.describe "Sending a move or return twice", type: :request do
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def html = Nokogiri::HTML5(response.body)
  def errors = html.css(".c-field__error").map { it.text.squish }
  def stats = html.at_css(".c-pagehead__stats").text.squish

  # What the page's form would post untouched: where to, and every named control with the value it was drawn with.
  def drawn_form
    form = html.at_css("main form.c-form")
    fields = form.css("input[name]:not([type=submit])").to_h { [ it["name"], it["value"].to_s ] }
    form.css("select[name]").each { fields[it["name"]] = (it.at_css("option[selected]") || it.at_css("option"))["value"].to_s }
    [ form["action"], fields ]
  end

  # The form of the page at +path+ as it opens, with +typed+ filled in.
  def opened(path, typed)
    get path
    action, fields = drawn_form
    [ action, fields.merge(typed) ]
  end

  def send_form((action, fields)) = post(action, params: fields)

  # Runs the block once, after the request has read what it reads and before its write: the controller builds its form object
  # between the two.
  def between_read_and_write(form_class)
    ran = false
    allow(form_class).to receive(:new).and_wrap_original do |original, **attributes|
      unless ran
        ran = true
        yield
      end
      original.call(**attributes)
    end
  end

  describe "Move copies" do
    let(:user) { create(:user) }
    let(:account) { user.account }
    let(:box) { create(:location, account:, name: "Long box") }
    let(:shelf) { create(:location, account:, name: "Shelf") }
    let(:lot) { create(:lot, account:, entry:, finish: "nonfoil", quantity: 5) }

    before do
      sign_in_as(user)
      box
    end

    def held = account.lots.reload.map { [ it.location&.name, it.quantity ] }
    def page(copies:, to:) = opened(new_lot_move_path(lot), "move[copies]" => copies, "move[location_id]" => to.to_s)
    def chosen = html.at_css('select[name="move[location_id]"] option[selected]')&.text

    it "moves once and refuses the second send (AC-1.1)", :aggregate_failures do
      form = page(copies: "2", to: box.id)

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ "This lot changed. Check the quantity and try again." ])
      expect(held).to contain_exactly([ nil, 3 ], [ "Long box", 2 ])
    end

    it "draws the refused page from the lot now, and its form moves once more (AC-1.2)", :aggregate_failures do
      form = page(copies: "2", to: box.id)
      2.times { send_form(form) }

      expect(stats).to include("×3")
      expect(chosen).to eq("Long box")
      again = drawn_form
      expect(again.last.values_at("move[copies]", "shown_quantity", "shown_location")).to eq([ "2", "3", "" ])

      send_form(again)
      expect(response).to have_http_status(:see_other)
      send_form(again)

      expect(errors).to eq([ Lot::CHANGED ])
      expect(held).to contain_exactly([ nil, 1 ], [ "Long box", 4 ])
    end

    { "from no location" => -> { nil }, "from a place" => -> { shelf } }.each do |from, place|
      it "says a lot moved whole #{from} was moved, and keeps the destination chosen (AC-1.3)", :aggregate_failures do
        lot.update!(location: instance_exec(&place))
        form = page(copies: "5", to: box.id)

        send_form(form)
        send_form(form)

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "This lot was moved. Check its location and try again." ])
        expect(chosen).to eq("Long box")
        send_form(drawn_form)
        expect(errors).to eq([ "Those copies are already there." ])
        expect(held).to eq([ [ "Long box", 5 ] ])
      end
    end

    it "keeps No location chosen when the lot is now unplaced (AC-1.3)", :aggregate_failures do
      lot.update!(location: shelf)
      form = page(copies: "5", to: "")

      2.times { send_form(form) }

      expect(errors).to eq([ Lot::MOVED ])
      expect(chosen).to eq("No location")
      expect(held).to eq([ [ nil, 5 ] ])
    end

    it "says only that the lot changed when the number is out of range for it now (AC-1.4)", :aggregate_failures do
      form = page(copies: "3", to: box.id)

      2.times { send_form(form) }

      expect(errors).to eq([ Lot::CHANGED ])
      expect(held).to contain_exactly([ nil, 2 ], [ "Long box", 3 ])
    end

    it "does not check a send that shows nothing (AC-1.5)", :aggregate_failures do
      2.times { post lot_move_path(lot), params: { move: { copies: "2", location_id: box.id } } }

      expect(response).to have_http_status(:see_other)
      expect(held).to contain_exactly([ nil, 1 ], [ "Long box", 4 ])
    end

    it "answers 404 when the second send finds the lot gone (AC-1.6)", :aggregate_failures do
      create(:lot, account:, entry:, finish: "nonfoil", quantity: 1, location: box)
      form = page(copies: "5", to: box.id)

      2.times { send_form(form) }

      expect(response).to have_http_status(:not_found)
      expect(held).to eq([ [ "Long box", 6 ] ])
    end

    it "still says why when there is nowhere left to move to (AC-1.7)", :aggregate_failures do
      lot.update!(location: box)
      form = page(copies: "5", to: "")
      send_form(form)
      box.destroy!

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::MOVED ])
      expect(html.at_css("main").text).to include("You have no locations yet.")
      expect(html.at_css("main form.c-form")).to be_nil
    end

    it "judges a send against the lot as the write reads it (AC-1.8)", :aggregate_failures do
      form = page(copies: "2", to: box.id)
      between_read_and_write(Lot::Move) { Lot::Move.new(lot: account.lots.find(lot.id), to: box, copies: "2").call! }

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::CHANGED ])
      expect(stats).to include("×3")
      expect(held).to contain_exactly([ nil, 3 ], [ "Long box", 2 ])
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
