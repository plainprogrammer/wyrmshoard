require "rails_helper"

# Spec 143: a manager renames their household from its page; nobody else does.
RSpec.describe "Renaming a household", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before do
    travel_to(Time.utc(2026, 12, 1)) { ada }
    travel_to(Time.utc(2026, 12, 12)) { join_household(sam, of: ada) }
  end

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def title = html.at("title").text
  def heading = main.at("h1.c-pagehead__title").text
  def status_line = html.at("#status").text.squish
  def household_of(user) = Membership.find_by!(user_id: user.id).household
  def rows = [ User, Account, Membership, Household, Household::Invitation ].map { |model| model.order(:id).map(&:attributes) }
  def rename_to(name) = patch(household_path, params: { household: { name: } })
  def rename_link = main.at(".c-pagehead + p > a.c-btn.c-btn--secondary.c-btn--sm")

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # Every household's attributes, without what a rename may change on +household+'s own row.
  def households_but_the_name_of(household)
    Household.order(:id).map { it.id == household.id ? it.attributes.except("name", "updated_at") : it.attributes }
  end

  describe "the household page" do
    it "links a manager of a household with others to the Rename page (AC-1.1)", :aggregate_failures do
      sign_in_as(ada)

      get household_path

      expect([ rename_link&.text, rename_link&.[]("href") ]).to eq([ "Rename", edit_household_path ])
    end

    it "links a manager alone whose household collection holds something (AC-1.1)", :aggregate_failures do
      solo = create(:user, name: "Olga")
      solo.membership.household.ensure_shared_account!
      create(:location, account: household_collection_of(solo), name: "Shelf")
      sign_in_as(solo)

      get household_path

      expect([ rename_link&.text, rename_link&.[]("href") ]).to eq([ "Rename", edit_household_path ])
    end

    it "shows a plain member the name and no Rename (AC-1.2)", :aggregate_failures do
      sign_in_as(sam)

      get household_path

      expect(heading).to eq("Ada's household")
      expect(main.text).not_to include("Rename")
    end

    it "shows no Rename to a person alone whose households don't show (AC-1.2)", :aggregate_failures do
      sign_in_as(create(:user, name: "Olga"))

      get household_path

      expect(heading).to eq("Household")
      expect(main.text).not_to include("Rename")
    end
  end

  describe "the Rename page" do
    it "is a detail page of the household page, and writes nothing (AC-1.3)", :aggregate_failures do
      sign_in_as(ada)
      before = rows

      get edit_household_path

      expect([ response.status, title ]).to eq([ 200, "Rename · Wyrm's Hoard" ])
      expect([ heading, main.at(".c-pagehead__stats").text ]).to eq([ "Rename", "Ada's household" ])
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
      expect(html.css(".c-tabbar")).not_to be_empty
      expect(rows).to eq(before)
    end

    it "holds the household's name in its one field, with Save and Cancel (AC-1.3)", :aggregate_failures do
      sign_in_as(ada)

      get edit_household_path

      form = main.at("form.c-form[action='#{household_path}']")
      expect(form.at("input[name=_method]")["value"]).to eq("patch")
      expect(form.at("label.c-field__label[for=household_name]").text).to eq("Name")
      field = form.at("label.c-input > input#household_name")
      expect(field.to_h.slice("type", "name", "value", "autocomplete")).to eq(
        "type" => "text", "name" => "household[name]", "value" => "Ada's household", "autocomplete" => "off")
      expect(form.at(".c-form__actions .c-btn--primary")["value"]).to eq("Save")
      expect(form.at(".c-form__actions a.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
      expect(form.css("input[name=kind]")).to be_empty
    end

    it "saves the trimmed name and says so, changing that household's name alone (AC-1.4)", :aggregate_failures do
      create(:user, name: "Olga")
      household = household_of(ada)
      others = households_but_the_name_of(household)
      rest = rows.values_at(0, 1, 2, 4)
      sign_in_as(ada)

      rename_to("  Ada's place  ")

      expect([ response.status, response.location ]).to eq([ 303, household_url ])
      follow_redirect!
      expect([ status_line, heading ]).to eq([ "Renamed the household to Ada's place.", "Ada's place" ])
      expect(household.reload.name).to eq("Ada's place")
      expect(households_but_the_name_of(household)).to eq(others)
      expect(rows.values_at(0, 1, 2, 4)).to eq(rest)
    end

    it "shows the new name to every member, over the household collection and to an admin (AC-1.4)", :aggregate_failures do
      ada.update!(admin: true)
      sign_in_as(ada)
      rename_to("Ada's place")

      switch_to(sam)
      get household_path
      expect(heading).to eq("Ada's place")
      use_household_collection(sam)
      get collection_path
      expect(html.at(".c-scope__note").text).to start_with("Ada's place. ")

      switch_to(ada)
      get admin_users_path
      expect(response.body).to include("Ada&#39;s place")
      expect(response.body).not_to include("Ada&#39;s household")
    end

    it "says the line and changes no row when the name is the one it had (AC-1.5)", :aggregate_failures do
      sign_in_as(ada)
      before = rows

      travel(1.day) { rename_to("Ada's household") }

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("Renamed the household to Ada's household.")
      expect(rows).to eq(before)
    end

    {
      "" => [ "Enter a name.", "" ],
      "   " => [ "Enter a name.", "" ],
      "n" * 101 => [ "A name can be at most 100 characters.", "n" * 101 ]
    }.each do |typed, (error, held)|
      it "refuses #{typed.length} characters of #{typed.first.inspect} under the field (AC-1.6)", :aggregate_failures do
        sign_in_as(ada)
        before = rows

        rename_to(typed)

        expect(response).to have_http_status(:unprocessable_content)
        expect([ heading, main.at(".c-pagehead__stats").text ]).to eq([ "Rename", "Ada's household" ])
        field = main.at(".c-field.c-field--invalid input#household_name")
        expect([ field["value"].to_s, field["aria-describedby"] ]).to eq([ held, "household_name-error" ])
        expect(main.css("p.c-field__error#household_name-error").map(&:text)).to eq([ error ])
        expect(rows).to eq(before)
      end
    end

    it "saves a name of exactly 100 characters, spaces around it or not (AC-1.6)", :aggregate_failures do
      sign_in_as(ada)

      rename_to("  #{"n" * 100}  ")

      expect(response).to have_http_status(:see_other)
      expect(household_of(ada).name).to eq("n" * 100)
    end

    it "lets two households share a name (AC-1.7)", :aggregate_failures do
      other = create(:user, name: "Olga")
      sign_in_as(ada)

      rename_to("Olga's household")

      expect(response).to have_http_status(:see_other)
      expect([ household_of(ada).name, household_of(other).name ]).to eq([ "Olga's household", "Olga's household" ])
    end

    it "serves a manager alone whose households don't show, whose page still names nothing (AC-1.8)", :aggregate_failures do
      solo = create(:user, name: "Olga")
      sign_in_as(solo)

      get edit_household_path
      expect(response).to have_http_status(:ok)
      rename_to("The loft")

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect([ title, heading, status_line ]).to eq([ "Household · Wyrm's Hoard", "Household", "Renamed the household to The loft." ])
      expect(main.text).not_to include("The loft")
      expect(household_of(solo).name).to eq("The loft")
    end

    # The session works in the household collection, and the page acts on no collection.
    it "carries no collection bar and no kind, and says nothing of a collection (AC-3.2)", :aggregate_failures do
      sign_in_as(ada)
      use_household_collection(ada)

      get edit_household_path
      expect(html.at(".c-scope")).to be_nil
      expect(main.css("input[name=kind]")).to be_empty
      rename_to("Ada's place")

      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("Renamed the household to Ada's place.")
    end
  end

  describe "who may not" do
    def expect_not_found
      before = rows
      get edit_household_path
      expect(response).to have_http_status(:not_found)
      rename_to("Theirs now")
      expect(response).to have_http_status(:not_found)
      expect(rows).to eq(before)
    end

    it "answers a plain member 404 (AC-2.1)", :aggregate_failures do
      sign_in_as(sam)

      expect_not_found
    end

    it "answers an admin who is a plain member 404 (AC-2.1)", :aggregate_failures do
      sam.update!(admin: true)
      sign_in_as(sam)

      expect_not_found
    end

    it "sends a visitor to sign in (AC-2.3)", :aggregate_failures do
      before = rows

      get edit_household_path
      expect(response).to redirect_to(new_session_path)
      rename_to("Theirs now")
      expect(response).to redirect_to(new_session_path)

      expect(rows).to eq(before)
    end

    it "ignores a household, account or role sent with the name (AC-2.4)", :aggregate_failures do
      other = create(:user, name: "Olga")
      theirs = household_of(other)
      mine = household_of(ada)
      sign_in_as(ada)
      extra = { id: theirs.id, household_id: theirs.id, account_id: other.account_id, role: "member" }

      patch household_path, params: { household: { name: "Ada's place", **extra }, **extra }

      expect(response).to have_http_status(:see_other)
      expect([ mine.reload.name, theirs.reload.name ]).to eq([ "Ada's place", "Olga's household" ])
      expect([ Membership.find_by!(user_id: ada.id).role, household_of(ada).id ]).to eq([ "manager", mine.id ])
    end

    [ {}, { household: "Ada's place" }, { household: { role: "member" } }, { household: { name: [ "Ada's place" ] } } ].each do |params|
      it "answers 400 to a save of #{params.inspect} (AC-2.4)", :aggregate_failures do
        sign_in_as(ada)
        before = rows

        patch household_path, params: params

        expect(response).to have_http_status(:bad_request)
        expect(rows).to eq(before)
      end
    end
  end
end
