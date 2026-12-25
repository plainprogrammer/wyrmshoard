require "rails_helper"

# Spec 123 Story 3 and Story 4 (first part): pages read and write the collection the session works in, another member's own
# collection stays a 404 from either, and no request names an account. Each write sends the kind its form was drawn for,
# which nothing checks yet.
RSpec.describe "The working collection", type: :request do
  let(:members) { household_of_two(name: "Sam") }
  let(:owner) { members.first }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }

  def printing(name) = import_printing(name:)

  it "shows the household's cards in the household collection, and one's own in one's own", :aggregate_failures do
    create(:lot, account: member.account, entry: printing("Own Goblin"))
    create(:lot, account: shared, entry: printing("House Dragon"))
    sign_in_as(member)

    get collection_path
    expect(response.body).to include("Own Goblin")
    expect(response.body).not_to include("House Dragon")

    use_household_collection(member)
    get collection_path
    expect(response.body).to include("House Dragon")
    expect(response.body).not_to include("Own Goblin")
  end

  describe "a person's file in the household collection (spec 123 decision 13)" do
    let(:wanted) { printing("From The File") }

    before do
      create(:lot, account: shared, entry: printing("Gone Soon"))
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      sign_in_as(member)
      use_household_collection(member)
    end

    def data
      other_view = member.collection_view == "grid" ? "table" : "grid"
      import_file(member, [ import_row(wanted, quantity: 2) ],
        profile: { "name" => "Someone Else", "email_address" => "else@example.test", "collection_view" => other_view })
    end

    def preview = post(collection_import_preview_path, params: { export_file: import_upload_file(data), **drawn_for_household })

    def users = User.order(:id).pluck(:name, :email_address, :collection_view)

    it "previews it, comparing its name and email address with the signed-in user's", :aggregate_failures do
      preview

      expect(response).to have_http_status(:ok)
      notes = Nokogiri::HTML5(response.body).at_css("#profile_notes").text
      expect(notes).to include("The file's name is Someone Else.", "The file's email address is else@example.test.")
      expect(notes).not_to include("collection view")
    end

    it "applies it to the household collection alone, changing no user", :aggregate_failures do
      preview
      before = users
      mine = member.account.lots.pluck(:id)

      post collection_import_path, params: { fingerprint: shared.reload.import_upload(member).fingerprint, confirm_removal: "1", **drawn_for_household }

      expect(response).to redirect_to(collection_path)
      expect(shared.lots.pluck(:catalog_entry_id, :quantity)).to eq([ [ wanted.id, 2 ] ])
      expect(member.account.lots.pluck(:id)).to eq(mine)
      expect(users).to eq(before)
    end
  end

  describe "another member's own records (AC-4.1)" do
    let!(:records) do
      account = owner.account
      { lot: create(:lot, account:, entry: printing("Private Card")), place: create(:location, account:),
        deck: create(:deck, account:), wish: create(:wish, account:) }
    end

    def paths
      lot, place, deck, wish = records.values_at(:lot, :place, :deck, :wish)
      [ edit_lot_path(lot), edit_location_path(place), deck_path(deck), edit_deck_path(deck), edit_wish_path(wish) ]
    end

    it "are a 404 to a fellow member from their own collection and from the household's", :aggregate_failures do
      house_lot = create(:lot, account: shared, entry: printing("House Card"))
      sign_in_as(member)

      paths.each do |path|
        get path
        expect(response).to have_http_status(:not_found), "#{path} from the own collection answered #{response.status}"
      end

      use_household_collection(member)
      paths.each do |path|
        get path
        expect(response).to have_http_status(:not_found), "#{path} from the household collection answered #{response.status}"
      end
      get edit_lot_path(house_lot) # the control: this session does work in the household collection
      expect(response).to have_http_status(:ok)
    end
  end

  describe "what a request names (AC-4.3)" do
    let(:foreign) { { account_id: owner.account_id, user_id: owner.id, household_id: create(:user).membership.household.id } }

    it "is ignored by a page", :aggregate_failures do
      create(:lot, account: owner.account, entry: printing("Private Card"))
      create(:lot, account: member.account, entry: printing("Own Goblin"))
      sign_in_as(member)

      get collection_path(foreign)

      expect(response.body).to include("Own Goblin")
      expect(response.body).not_to include("Private Card")
    end

    it "is ignored by a write, which lands in the working collection", :aggregate_failures do
      entry = printing("House Card")
      sign_in_as(member)
      use_household_collection(member)

      post catalog_entry_lots_path(entry), params: { lot: { quantity: "1", finish: "nonfoil" }, **foreign, **drawn_for_household }

      expect(shared.lots.pluck(:catalog_entry_id)).to eq([ entry.id ])
      expect(Lot.where.not(account_id: shared.id)).to be_empty
    end
  end
end
