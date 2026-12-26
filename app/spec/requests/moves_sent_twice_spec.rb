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
  # between the two. Move copies' controller has read the lot by then; the other three read it only inside their write.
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

      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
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

      expect(errors).to eq([ Lot::StaleSend::MOVED ])
      expect(chosen).to eq("No location")
      expect(held).to eq([ [ nil, 5 ] ])
    end

    it "says only that the lot changed when the number is out of range for it now (AC-1.4)", :aggregate_failures do
      form = page(copies: "3", to: box.id)

      2.times { send_form(form) }

      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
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
      expect(errors).to eq([ Lot::StaleSend::MOVED ])
      expect(html.at_css("main").text).to include("You have no locations yet.")
      expect(html.at_css("main form.c-form")).to be_nil
    end

    it "judges a send against the lot as the write reads it (AC-1.8)", :aggregate_failures do
      form = page(copies: "2", to: box.id)
      between_read_and_write(Lot::Move) { Lot::Move.new(lot: account.lots.find(lot.id), to: box, copies: "2").call! }

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
      expect(stats).to include("×3")
      expect(held).to contain_exactly([ nil, 3 ], [ "Long box", 2 ])
    end
  end

  describe "Move to the other collection" do
    let(:members) { household_of_two }
    let(:member) { members.last }
    let(:own) { member.account }
    let(:shared) { household_collection_of(member) }
    let(:shelf) { create(:location, account: shared, name: "Shelf") }
    let(:binder) { create(:location, account: own, name: "Binder") }
    let(:lot) { create(:lot, account: own, entry:, finish: "nonfoil", quantity: 5) }

    before { sign_in_as(member) }

    def held(collection) = collection.lots.reload.map { [ it.location&.name, it.quantity ] }
    def page(copies:, to: nil) = opened(new_lot_crossing_path(lot), "move[copies]" => copies, "move[location_id]" => to&.id.to_s)

    it "moves once to the household collection and refuses the second send (AC-2.1)", :aggregate_failures do
      form = page(copies: "2", to: shelf)

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
      expect([ held(own), held(shared) ]).to eq([ [ [ nil, 3 ] ], [ [ "Shelf", 2 ] ] ])
    end

    it "does the same from the household collection (AC-2.1)", :aggregate_failures do
      held_there = create(:lot, account: shared, entry:, finish: "nonfoil", quantity: 5)
      use_household_collection(member)
      form = opened(new_lot_crossing_path(held_there), "move[copies]" => "2")

      2.times { send_form(form) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
      expect([ held(shared), held(own) ]).to eq([ [ [ nil, 3 ] ], [ [ nil, 2 ] ] ])
    end

    it "draws the refused page from the lot now, and its form moves once more (AC-2.2)", :aggregate_failures do
      form = page(copies: "2", to: shelf)
      2.times { send_form(form) }

      expect(stats).to include("×3")
      again = drawn_form
      expect(again.last.values_at("move[copies]", "move[location_id]", "shown_quantity", "shown_location"))
        .to eq([ "2", shelf.id.to_s, "3", "" ])

      send_form(again)

      expect(response).to have_http_status(:see_other)
      expect([ held(own), held(shared) ]).to eq([ [ [ nil, 1 ] ], [ [ "Shelf", 4 ] ] ])
    end

    it "refuses a lot moved to another place with its quantity kept (AC-2.3)", :aggregate_failures do
      form = page(copies: "2")
      Lot::Move.new(lot: own.lots.find(lot.id), to: binder).call!

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Lot::StaleSend::MOVED ])
      expect([ held(own), held(shared) ]).to eq([ [ [ "Binder", 5 ] ], [] ])
    end

    it "says only that the lot changed when the number is out of range for it now (AC-2.4)", :aggregate_failures do
      form = page(copies: "3")

      2.times { send_form(form) }

      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
      expect(held(own)).to eq([ [ nil, 2 ] ])
    end

    it "does not check a send that shows nothing (AC-2.4)", :aggregate_failures do
      fields = { direction: "shared", household_stamp: Household::Crossing.stamp(shared), move: { copies: "2", location_id: "" },
                 **drawn_for_own }

      2.times { post lot_crossing_path(lot), params: fields }

      expect(response).to have_http_status(:see_other)
      expect([ held(own), held(shared) ]).to eq([ [ [ nil, 1 ] ], [ [ nil, 4 ] ] ])
    end

    it "judges a send against the lot as the write reads it (AC-1.8)", :aggregate_failures do
      form = page(copies: "2")
      stamp = Household::Crossing.stamp(shared)
      between_read_and_write(Lot::Crossing) do
        Lot::Crossing.new(user: member, to: "shared", stamp:, lot_id: lot.id.to_s, copies: "2").call!
      end

      send_form(form)

      expect(errors).to eq([ Lot::StaleSend::CHANGED ])
      expect([ held(own), held(shared) ]).to eq([ [ [ nil, 3 ] ], [ [ nil, 2 ] ] ])
    end
  end

  describe "Returning borrowed copies" do
    let(:members) { household_of_two }
    let(:member) { members.last }
    let(:shared) { household_collection_of(member) }
    let(:binder) { create(:location, account: shared, name: "Binder") }
    let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }

    before { sign_in_as(member) }

    # Lends every one of +count+ household copies kept in Binder to the member's deck, and gives the borrowed lot.
    def borrowed(count = 5, finish: "nonfoil")
      source = create(:lot, account: shared, entry:, location: binder, finish:, quantity: count)
      before = shared.lots.borrowed.ids
      Loan::Borrowing.new(household: shared, borrower: member, zone: deck.zone("main"), picks: [ [ source, count ] ]).call!
      shared.lots.borrowed.where.not(id: before).sole
    end

    def still_borrowed = shared.lots.borrowed.reload.order(:id).pluck(:quantity)
    def returned = shared.lots.not_borrowed.reload.sum(:quantity)

    describe "Mark returned" do
      let(:lot) { borrowed }

      before { use_household_collection(member) }

      def page(copies:) = opened(new_lot_marked_return_path(lot), "return[copies]" => copies)

      it "returns once, refuses the second send, and its page returns once more (AC-3.1, AC-3.3)", :aggregate_failures do
        form = page(copies: "2")

        send_form(form)
        expect(response).to have_http_status(:see_other)
        send_form(form)

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "This lot changed. Check the quantity and try again." ])
        expect(stats).to include("×3")
        expect([ still_borrowed, returned ]).to eq([ [ 3 ], 2 ])
        again = drawn_form
        expect(again.last.values_at("return[copies]", "shown_quantity")).to eq([ "2", "3" ])

        send_form(again)

        expect(response).to have_http_status(:see_other)
        expect([ still_borrowed, returned ]).to eq([ [ 1 ], 4 ])
      end

      it "answers 404 when every copy was returned by the first send (AC-3.2)", :aggregate_failures do
        form = page(copies: "5")

        2.times { send_form(form) }

        expect(response).to have_http_status(:not_found)
        expect([ still_borrowed, returned ]).to eq([ [], 5 ])
      end

      it "says only that the lot changed when the number is out of range for it now (AC-3.4)", :aggregate_failures do
        form = page(copies: "3")

        2.times { send_form(form) }

        expect(errors).to eq([ Lot::StaleSend::CHANGED ])
        expect([ still_borrowed, returned ]).to eq([ [ 2 ], 3 ])
      end

      it "does not check a send that shows nothing (AC-3.4)", :aggregate_failures do
        2.times { post lot_marked_return_path(lot), params: { return: { copies: "2" }, **drawn_for_household } }

        expect(response).to have_http_status(:see_other)
        expect([ still_borrowed, returned ]).to eq([ [ 1 ], 4 ])
      end

      it "judges a send against the lot as the write reads it (AC-1.8)", :aggregate_failures do
        form = page(copies: "2")
        between_read_and_write(Lot::Return) { Lot::Return.new(account: shared, lot_id: lot.id, copies: "2").call! }

        send_form(form)

        expect(errors).to eq([ Lot::StaleSend::CHANGED ])
        expect([ still_borrowed, returned ]).to eq([ [ 3 ], 2 ])
      end
    end

    describe "Return to the household" do
      let!(:lot) { borrowed }

      def page(typed) = opened(new_deck_zone_return_path(deck, "main", entry: entry.external_key), typed.transform_keys { "lots[#{it.id}]" })

      it "returns once, refuses the second send, and its page returns once more (AC-4.1)", :aggregate_failures do
        form = page(lot => "2")

        send_form(form)
        expect(response).to have_http_status(:see_other)
        send_form(form)

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "Those copies changed. Check the numbers and try again." ])
        expect([ still_borrowed, returned ]).to eq([ [ 3 ], 2 ])
        again = drawn_form
        expect(again.last.values_at("lots[#{lot.id}]", "shown[#{lot.id}]")).to eq([ "2", "3" ])

        send_form(again)

        expect(response).to have_http_status(:see_other)
        expect([ still_borrowed, returned ]).to eq([ [ 1 ], 4 ])
      end

      it "returns nothing from any lot when one of the chosen changed (AC-4.2)", :aggregate_failures do
        other = borrowed(3, finish: "foil")
        form = page(lot => "1", other => "1")
        Lot::Return.new(account: shared, lot_id: other.id, copies: "1").call!

        send_form(form)

        expect(errors).to eq([ Lot::StaleSend::SEVERAL_CHANGED ])
        expect(still_borrowed).to eq([ 5, 2 ])
      end

      it "says the sentence once when several chosen lots changed (decision 5)", :aggregate_failures do
        other = borrowed(3, finish: "foil")
        form = page(lot => "1", other => "1")
        [ lot, other ].each { Lot::Return.new(account: shared, lot_id: it.id, copies: "1").call! }

        send_form(form)

        expect(errors).to eq([ Lot::StaleSend::SEVERAL_CHANGED ])
        expect(still_borrowed).to eq([ 4, 2 ])
      end

      it "returns when the lot that changed was left at 0 (AC-4.3)", :aggregate_failures do
        other = borrowed(3, finish: "foil")
        form = page(lot => "1", other => "0")
        Lot::Return.new(account: shared, lot_id: other.id, copies: "1").call!

        send_form(form)

        expect(response).to have_http_status(:see_other)
        expect(still_borrowed).to eq([ 4, 2 ])
      end

      it "does not check a lot the send shows nothing for (AC-4.4)", :aggregate_failures do
        fields = { entry: entry.external_key, lots: { lot.id => "2" }, direction: "shared",
                   household_stamp: Household::Crossing.stamp(shared), **drawn_for_own }

        2.times { post deck_zone_returns_path(deck, "main"), params: fields }

        expect(response).to have_http_status(:see_other)
        expect(still_borrowed).to eq([ 1 ])
      end

      it "also says what the lot holds when the number no longer fits it (AC-4.5)", :aggregate_failures do
        form = page(lot => "4")

        2.times { send_form(form) }

        expect(errors).to eq([ "Choose from 1 to 1 copies.", Lot::StaleSend::SEVERAL_CHANGED ])
        expect([ still_borrowed, returned ]).to eq([ [ 1 ], 4 ])
      end

      it "does not judge a number that is not a whole number above 0 (AC-4.5)", :aggregate_failures do
        action, fields = page(lot => "x")
        Lot::Return.new(account: shared, lot_id: lot.id, copies: "1").call!

        send_form([ action, fields ])

        expect(errors).to eq([ "Choose from 1 to 4 copies." ])
      end

      it "answers 404 and returns nothing when a chosen lot has gone whole (AC-4.6)", :aggregate_failures do
        other = borrowed(3, finish: "foil")
        form = page(lot => "1", other => "3")
        Lot::Return.new(account: shared, lot_id: other.id, copies: "3").call!

        send_form(form)

        expect(response).to have_http_status(:not_found)
        expect(still_borrowed).to eq([ 5 ])
      end

      it "judges a send against the lots as the write reads them (AC-1.8)", :aggregate_failures do
        form = page(lot => "2")
        between_read_and_write(Deck::Return) { Lot::Return.new(account: shared, lot_id: lot.id, copies: "2").call! }

        send_form(form)

        expect(errors).to eq([ Lot::StaleSend::SEVERAL_CHANGED ])
        expect([ still_borrowed, returned ]).to eq([ [ 3 ], 2 ])
      end
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers
