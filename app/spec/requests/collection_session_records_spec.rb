require "rails_helper"

# Spec 123 decision 9, "What a session holds": a bulk selection, a bulk removal's Undo and a Got it's Undo are found through
# the session and the working collection together, so none acts on a collection the session no longer works in. Nothing
# here switches through the app: the session's choice or the user's membership is changed by hand, as a departure changes
# it (AC-3.5). Each write sends the kind its form would have been drawn for.
RSpec.describe "What a session holds, in each collection", type: :request do
  let(:member) { household_of_two(name: "Sam").last }
  let(:shared) { household_collection_of(member) }
  let!(:house_lot) { owned_printing("House Dragon", account: shared, quantity: 2) }
  let!(:own_lot) { owned_printing("Own Goblin", account: member.account) }

  before do
    create(:location, account: member.account) # so that the move page has somewhere to move to in either collection
    sign_in_as(member)
    use_household_collection(member)
  end

  def html = Nokogiri::HTML5(response.body)
  def alert_text = html.at_css("#status .c-status__message--alert")&.text&.squish
  def ticked = html.css("input[name='ticked_ids[]'][checked]")
  def selections = BulkSelection.order(:id).map(&:attributes)
  def marked = BulkSelection::Mark.order(:id).pluck(:bulk_selection_id, :lot_id)
  def held = [ Lot.order(:id).map(&:attributes), selections, marked, BulkRemoval.order(:id).map(&:attributes), Wish.order(:id).map(&:attributes) ]

  # Edit many, then a tick on +lot+, as the bulk table sends them.
  def select_lot(lot, drawn:)
    post collection_selection_path, params: { q: "", **drawn }
    patch collection_selection_path,
      params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ], ticked_ids: [ lot.id ], **drawn }
    expect(marked.map(&:last)).to eq([ lot.id ])
  end

  # Moves the member out of the household by SQL, as removing them does: the session still says the household collection.
  def move_out_of_the_household
    household = create(:user).membership.household
    Membership.where(user_id: member.id).update_all(household_id: household.id, role: "member")
    Account.where(id: member.account_id).update_all(household_id: household.id)
  end

  def switch_by_hand = use_own_collection(member)

  # The send of the bulk move to the other collection (spec 140), as a page drawn in the own collection would make it.
  def send_crossing
    post collection_crossing_path, params: { direction: "shared", household_stamp: Household::Crossing.stamp(shared), counted: "0" * 64,
      move: { location_id: "" }, **drawn_for_own }
  end

  { "the member has been moved out of the household" => :move_out_of_the_household,
    "the session has been put back in the own collection" => :switch_by_hand }.each do |change, how|
    describe "a selection made in the household collection, once #{change} (AC-3.5)" do
      before do
        select_lot(house_lot, drawn: drawn_for_household)
        send(how)
      end

      it "is shown by no bulk page", :aggregate_failures do
        get collection_path(view: "table", bulk: 1)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Own Goblin")
        expect(response.body).not_to include("House Dragon")
        expect(ticked).to be_empty

        [ new_collection_condition_change_path, new_collection_move_path, new_collection_bulk_removal_path ].each do |path|
          get path
          expect(response).to have_http_status(:see_other), "#{path} answered #{response.status}"
          follow_redirect!
          expect(alert_text).to eq("Select at least one item."), path
        end
      end

      it "is written by no bulk action", :aggregate_failures do
        before = held

        [ drawn_for_own, {} ].each do |drawn|
          next if drawn.empty? && how == :switch_by_hand # households still show, so a write names its collection (decision 7)

          post collection_condition_change_path, params: { condition: "damaged", **drawn }
          expect(response).to have_http_status(:unprocessable_content)
          post collection_move_path, params: { to: "none", **drawn }
          expect(response).to have_http_status(:unprocessable_content)
          post collection_bulk_removals_path, params: drawn
          expect(response).to have_http_status(:unprocessable_content)
        end

        expect(held).to eq(before)
      end

      # Households show still after a switch by hand, and not after the departure, so the two answer differently.
      it "is moved by no crossing", :aggregate_failures do
        before = held
        page, sent = how == :switch_by_hand ? [ 303, 422 ] : [ 404, 404 ]

        get new_collection_crossing_path
        expect(response).to have_http_status(page)
        send_crossing
        expect(response).to have_http_status(sent)
        expect(held).to eq(before)
      end
    end
  end

  describe "starting a selection" do
    before { select_lot(house_lot, drawn: drawn_for_household) }

    def expect_only_the_own_collections_selection(marks:)
      expect(BulkSelection.sole.account).to eq(member.account)
      expect(marked.map(&:last)).to eq(marks)
    end

    it "with Edit many replaces the other collection's" do
      switch_by_hand

      post collection_selection_path, params: { q: "", **drawn_for_own }

      expect_only_the_own_collections_selection(marks: [])
    end

    it "with a tick on the bulk table replaces the other collection's" do
      switch_by_hand

      patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0",
        shown_ids: [ own_lot.id ], ticked_ids: [ own_lot.id ], **drawn_for_own }

      expect_only_the_own_collections_selection(marks: [ own_lot.id ])
    end

    it "from a place's refusal page replaces the other collection's" do
      switch_by_hand
      place = member.account.locations.places.sole
      own_lot.update!(location: place)

      post location_selection_path(place), params: drawn_for_own

      expect(BulkSelection.sole).to have_attributes(account: member.account, all_matching: true)
    end

    it "keeps one selection a session, as before, in one collection" do
      earlier = BulkSelection.sole

      post collection_selection_path, params: { q: "", **drawn_for_household }

      expect(BulkSelection.sole).to eq(earlier)
    end
  end

  describe "a bulk removal's Undo (AC-3.4, AC-9.2)" do
    before do
      select_lot(house_lot, drawn: drawn_for_household)
      post collection_bulk_removals_path, params: drawn_for_household
      follow_redirect! # the message and its Undo button are read, as the collector would
    end

    def removal = BulkRemoval.sole

    def undo(**params)
      post collection_bulk_removal_undo_path(removal), params: params
    end

    def expect_not_found_and_nothing_restored(**params)
      before = held
      undo(**params)
      expect(response).to have_http_status(:not_found), "#{params} answered #{response.status}"
      expect(held).to eq(before)
    end

    it "is not found, with a kind and without, once the member has been moved out", :aggregate_failures do
      move_out_of_the_household

      expect_not_found_and_nothing_restored
      expect_not_found_and_nothing_restored(**drawn_for_own)
    end

    it "is not found from the own collection, and works again back in the household's", :aggregate_failures do
      switch_by_hand
      expect_not_found_and_nothing_restored(**drawn_for_own)

      use_household_collection(member)
      undo(**drawn_for_household)

      expect(response).to have_http_status(:see_other)
      expect(shared.lots.sum(:quantity)).to eq(2)
      expect(member.account.lots).to eq([ own_lot ])
    end
  end

  describe "a Got it's Undo" do
    let(:wish) { create(:wish, account: shared, entry: house_lot.entry, finish: "foil", quantity: 2) }

    before do
      post wish_acquisition_path(wish),
        params: { lot: { quantity: "1", condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
      follow_redirect!
    end

    def record = Wish::Acquisition.sole

    def expect_not_found_and_nothing_undone(**params)
      before = held
      post wish_acquisition_undo_path(record), params: params
      expect(response).to have_http_status(:not_found), "#{params} answered #{response.status}"
      expect(held).to eq(before)
    end

    it "is not found, with a kind and without, once the member has been moved out", :aggregate_failures do
      move_out_of_the_household

      expect_not_found_and_nothing_undone
      expect_not_found_and_nothing_undone(**drawn_for_own)
    end

    it "is not found from the own collection, and works again back in the household's", :aggregate_failures do
      switch_by_hand
      expect_not_found_and_nothing_undone(**drawn_for_own)

      use_household_collection(member)
      post wish_acquisition_undo_path(record), params: drawn_for_household

      expect(response).to have_http_status(:see_other)
      expect(wish.reload.quantity).to eq(2)
      expect(Wish::Acquisition.usable).to be_empty
      expect(shared.lots.sum(:quantity)).to eq(2)
    end
  end
end
