require "rails_helper"

# Spec 117 decision 8 and Story 3 as the collector sends them: the Undo button of a Got it's message and what each answer
# says. The Undo's own rules are `spec/models/wish/acquisition_undo_spec.rb`'s.
RSpec.describe "Undoing a Got it", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:sol) { printing }

  def html = Nokogiri::HTML5(response.body)
  def status = html.at_css("#status")&.text.to_s.squish
  def message = html.at_css("#status .c-status__message span")&.text
  def alert_text = html.at_css("#status .c-status__message--alert")&.text
  def undo_form = html.at_css("#status form.c-status__action")
  def list = wishes_path(q: "sol", sort: "newest")

  def printing(name = "Sol Ring", number: "263", finishes: %w[nonfoil foil])
    identity = create(:catalog_identity, name:)
    set = Catalog::Set.find_by(code: "c21") || create(:catalog_set, code: "c21")
    create(:mtg_printing, entry: create(:catalog_entry, identity:, set:, number:), finishes:).entry
  end

  def wish_for(entry: sol, finish: "foil", quantity: 3, **attributes)
    create(:wish, account:, entry:, finish:, quantity:, **attributes)
  end

  # A Got it as the form sends it, and the record it made.
  def got_it(wish, quantity: 1, return_to: nil)
    post wish_acquisition_path(wish, return_to:),
      params: { lot: { quantity: quantity.to_s, condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish) }
    account.wish_acquisitions.usable.sole
  end

  def undo(record, return_to: nil) = post(wish_acquisition_undo_path(record), params: { return_to: }.compact)

  def state
    [ Wish.order(:id), Lot.order(:id) ].map { |rows| rows.reload.map(&:attributes) }
  end

  def expect_refusal(record, sentence)
    before = state
    undo(record, return_to: list)
    expect(response).to have_http_status(:see_other).and redirect_to(list)
    follow_redirect!
    expect([ alert_text, undo_form, state ]).to eq([ sentence, nil, before ])
  end

  # A bulk removal of a lot of another card, its message read.
  def remove_in_bulk
    lot = owned_printing("Lightning Bolt", account:)
    post collection_selection_path, params: { q: "" }
    patch collection_selection_path,
      params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ], ticked_ids: [ lot.id ] }
    post collection_bulk_removals_path
    follow_redirect!
    BulkRemoval.sole
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "the message's button" do
      it "posts to the Got it's Undo with the page shown as return_to", :aggregate_failures do # AC-3.12
        record = got_it(wish_for, quantity: 2, return_to: list)

        follow_redirect!

        expect(message).to eq("Added 2 × Sol Ring (C21 · 263) to your collection, and you still want 1.")
        expect([ undo_form["action"], undo_form["method"], undo_form["data-turbo-frame"] ])
          .to eq([ wish_acquisition_undo_path(record), "post", "_top" ])
        expect(undo_form.at_css("input[name=return_to]")["value"]).to eq(list)
        expect(undo_form.at_css("button.c-btn.c-btn--secondary.c-btn--sm").text).to eq("Undo")
        expect(html.at_css("#status .c-status__message--action")).to be_present
      end

      it "is offered once, on the page that says what was added" do # FR-2
        got_it(wish_for)
        follow_redirect!

        get wishes_path

        expect(undo_form).to be_nil
      end

      it "leaves a bulk removal's message on its own Undo", :aggregate_failures do # AC-3.12
        removal = remove_in_bulk

        expect(undo_form["action"]).to eq(collection_bulk_removal_undo_path(removal))
        expect(undo_form.at_css("input[name=return_to]")["value"]).to eq(collection_path(bulk: 1))
      end
    end

    describe "using it" do
      it "undoes and says so on the same filtered page", :aggregate_failures do # AC-3.1
        wish = wish_for(quantity: 3)
        got_it(wish, quantity: 2, return_to: list)
        follow_redirect!

        post undo_form["action"], params: { return_to: undo_form.at_css("input[name=return_to]")["value"] }

        expect(response).to have_http_status(:see_other).and redirect_to(list)
        expect([ account.lots.count, wish.reload.quantity ]).to eq([ 0, 3 ])
        follow_redirect!
        expect(status).to eq("Undid 2 × Sol Ring (C21 · 263), and you now want 3.")
        expect([ undo_form, alert_text ]).to eq([ nil, nil ])
      end

      it "writes counts of 1,000 or more with a delimiter" do
        record = got_it(wish_for(quantity: 2_500), quantity: 1_000)

        undo(record)
        follow_redirect!

        expect(status).to eq("Undid 1,000 × Sol Ring (C21 · 263), and you now want 2,500.")
      end

      it "goes to the Wishlist when return_to is not one of its addresses", :aggregate_failures do
        [ nil, collection_path, "https://evil.example/wishlist", "::" ].each do |address|
          undo(got_it(wish_for(entry: printing("Card", number: address.to_s.length.to_s))), return_to: address)

          expect(response).to redirect_to(wishes_path), address.inspect
        end
      end

      it "escapes a card name in the message", :aggregate_failures do
        record = got_it(wish_for(entry: printing("<i>Sol</i>"), quantity: 1))

        undo(record)
        follow_redirect!

        expect(response.body).not_to include("<i>Sol")
        expect(status).to eq("Undid 1 × <i>Sol</i> (C21 · 263), and you now want 1.")
      end
    end

    describe "a refused Undo" do
      let(:gone) { "This can no longer be undone." }
      let(:changed) { "Those copies have changed in your collection, so this can't be undone." }

      it "says it can no longer be undone when sent twice", :aggregate_failures do # AC-3.5
        record = got_it(wish_for, quantity: 2)
        undo(record)

        expect_refusal(record, gone)
      end

      it "says it can no longer be undone after a later Got it", :aggregate_failures do # AC-3.5
        earlier = got_it(wish_for)
        got_it(wish_for(entry: printing("Other", number: "1")))

        expect_refusal(earlier, gone)
      end

      it "says the copies changed when the lot holds fewer or is gone", :aggregate_failures do # AC-3.4
        record = got_it(wish_for, quantity: 2)
        account.lots.sole.update!(quantity: 1)
        expect_refusal(record, changed)

        account.lots.sole.destroy!
        expect_refusal(record, changed)
      end

      it "says the copies changed when the lot no longer saves", :aggregate_failures do
        Lot.add!(account:, entry: sol, finish: "foil")
        record = got_it(wish_for, quantity: 2)
        MTG::Printing.find_by!(catalog_entry_id: sol.id).update!(finishes: %w[nonfoil])

        expect_refusal(record, changed)
      end

      it "says the wish would pass 9,999", :aggregate_failures do # AC-3.7
        wish = wish_for
        record = got_it(wish)
        wish.reload.update!(quantity: 9_999)

        expect_refusal(record, "A wish can hold at most 9,999. You already want 9,999.")
      end
    end

    describe "a bulk removal's Undo" do
      it "ends when the Undo removes a lot" do # FR-2
        removal = remove_in_bulk
        record = got_it(wish_for)

        undo(record)

        expect(removal.reload).not_to be_undoable
      end

      it "stays when the Undo only lowers a lot" do
        removal = remove_in_bulk
        Lot.add!(account:, entry: sol, finish: "foil")
        record = got_it(wish_for)

        undo(record)

        expect([ removal.reload.undoable?, account.lots.find_by!(catalog_entry_id: sol.id).quantity ]).to eq([ true, 1 ])
      end
    end

    it "answers 404 for another session and another account", :aggregate_failures do # AC-3.5
      record = got_it(wish_for)
      before = state

      [ user, create(:user) ].each do |other|
        reset! # another browser: the Got it's session lives on
        sign_in_as(other)
        undo(record)
        expect(response).to have_http_status(:not_found)
      end
      expect([ state, record.reload.usable? ]).to eq([ before, true ])
    end
  end

  describe "signed out" do
    it "goes to sign in", :aggregate_failures do # AC-4.1
      sign_in_as(user)
      record = got_it(wish_for)
      delete session_path
      before = state

      undo(record)

      expect(response).to redirect_to(new_session_path)
      expect(state).to eq(before)
    end
  end
end
