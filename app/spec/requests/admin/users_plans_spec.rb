require "rails_helper"

# Spec 162 Stories 1, 3 and 4: in hosted mode an admin sees a household's plan on a page named by one of its users, and
# sets it. Nothing else writes a plan, and no page of the two exists with the mode off.
RSpec.describe "Setting a household's plan", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
  let(:noor) { join_household(create(:user, name: "Noor"), of: ada) }

  def stale_alert = "That household changed after the page was opened, so nothing was changed."

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def radios = main.css("input[type=radio][name=plan_key]")
  def checked_keys = radios.select { it["checked"] }.map { it["value"] }
  def household_of(user) = Membership.find_by!(user_id: user.id).household
  def key_of(user) = household_of(user).plan_key
  def stored = Household.order(:id).pluck(:id, :plan_key, :updated_at)

  # The stamp the plan page reached from +user+ carries.
  def stamp_of(user)
    get edit_admin_user_plan_path(user)
    main.at_css("input[name=household_stamp]")["value"]
  end

  def save(user, plan_key, stamp: stamp_of(user), **params)
    patch admin_user_plan_path(user), params: { plan_key:, household_stamp: stamp, **params }
  end

  # Every row a save could reach.
  def rows = [ Household, Account, User, Membership, Session ].map { |model| model.order(:id).map(&:attributes) }

  describe "the plan page", :hosted do
    before { sign_in_as(admin) }

    # What each radio's label reads, in the registry's order.
    def expected_labels
      [
        "Free · 1 member, 500 different catalog entries",
        "#{Household::Plan.find("collector").name} · 1 member, unlimited catalog entries",
        "Family · up to 6 members, unlimited catalog entries",
        "#{Household::Plan.find("collector_plus").name} · 1 member, unlimited catalog entries",
        "Family Plus · up to 6 members, unlimited catalog entries"
      ]
    end

    it "shows the household, its members and the five plans with the stored one chosen", :aggregate_failures do
      noor
      sam
      get edit_admin_user_plan_path(sam)

      expect(response).to have_http_status(:ok)
      expect(main.at_css("h1").text).to eq("Change plan")
      expect(main.at_css(".c-pagehead__stats").text.squish).to eq("Ada's household · Ada, Noor and Sam")
      expect(main.at_css("legend").text).to eq("Plan")
      expect(radios.map { it["value"] }).to eq(%w[free collector family collector_plus family_plus])
      expect(radios.map { it.parent.text.squish }).to eq(expected_labels)
      expect(checked_keys).to eq(%w[free])
      expect(main.text).not_to include("$")
      expect(main.text).not_to match(/quota/i)
    end

    it "shows nothing a collection holds", :aggregate_failures do
      sam
      shared = household_collection_of(ada)
      deck = create(:deck, account: shared, name: "Izzet Tempo")
      lot = create_lot_in_zone(deck, "main", quantity: 1204)
      create(:location, account: shared, name: "Shelf box")
      wish = create(:wish, account: shared, entry: create(:mtg_printing).entry, quantity: 5)

      get edit_admin_user_plan_path(sam)

      [ "Izzet Tempo", "Shelf box", lot.entry.name, wish.entry.name, "1,204", "1204" ].each do |word|
        expect(main.text).not_to include(word), "the page shows #{word.inspect}"
      end
      # The one paragraph is the household's name and members, so a count of anything would have to be added to it.
      expect(main.css("p").map { it.text.squish }).to eq([ "Ada's household · Ada and Sam" ])
    end

    it "shows an unknown stored key and stores a known one over it", :aggregate_failures do
      household_of(ada).update_column(:plan_key, "gold")

      get edit_admin_user_plan_path(ada)

      expect(response).to have_http_status(:ok)
      expect(main.text.squish).to include("The stored plan isn't one this version knows, so this household has no limits.")
      expect(radios.size).to eq(5)
      expect(checked_keys).to be_empty

      save(ada, "collector")

      expect(key_of(ada)).to eq("collector")
    end

    it "says nothing of an unknown key for a known one" do
      get edit_admin_user_plan_path(ada)

      expect(main.text).not_to include("this version knows")
    end
  end

  describe "a save", :hosted do
    before { sign_in_as(admin) }

    # +before+ with one household's plan key and update time as they are now, and nothing else.
    def with_new_plan(before, household, key)
      households, *others = before
      households = households.map do |row|
        row["id"] == household.id ? row.merge("plan_key" => key, "updated_at" => household.reload.updated_at) : row
      end
      [ households, *others ]
    end

    it "sets the plan and says so", :aggregate_failures do
      noor
      sam
      stamp = stamp_of(sam)
      household = household_of(ada)
      before = rows

      travel 1.minute
      patch admin_user_plan_path(sam), params: { plan_key: "family", household_stamp: stamp }

      expect(response).to redirect_to(admin_users_path)
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Changed Ada's household to the Family plan.")
      expect(rows).to eq(with_new_plan(before, household, "family"))
      expect(household.updated_at).to be > household.created_at
    end

    it "writes nothing when the plan is the one it had", :aggregate_failures do
      household_of(sam).update!(plan_key: "family")
      stamp = stamp_of(sam)
      before = stored

      travel 1.minute
      patch admin_user_plan_path(sam), params: { plan_key: "family", household_stamp: stamp }

      expect(response).to redirect_to(admin_users_path)
      expect(flash[:notice]).to eq("Changed Ada's household to the Family plan.")
      expect(stored).to eq(before)
    end

    it "refuses no plan or an unknown one", :aggregate_failures do
      stamp = stamp_of(ada)
      before = stored

      [ {}, { plan_key: "" }, { plan_key: "gold" }, { plan_key: [ "family" ] } ].each do |params|
        patch admin_user_plan_path(ada), params: { household_stamp: stamp, **params }

        expect(response).to have_http_status(:unprocessable_content), "#{params} answered #{response.status}"
        expect(main.at_css("fieldset.c-field--invalid .c-field__error").text).to eq("Choose a plan.")
        expect(main.at_css("fieldset")["aria-describedby"]).to eq(main.at_css(".c-field__error")["id"])
      end
      expect(stored).to eq(before)
    end

    it "ignores ids and roles in the body", :aggregate_failures do
      other = create(:user)
      others = household_of(other)
      stamp = stamp_of(sam)

      patch admin_user_plan_path(sam), params: { plan_key: "family", household_stamp: stamp, user_id: other.id,
        household_id: others.id, account_id: other.account.id, role: "manager" }

      expect([ key_of(sam), key_of(other) ]).to eq(%w[family free])
      expect(Membership.find_by!(user_id: sam.id)).not_to be_manager
    end

    it "changes nothing when the user has since left the household", :aggregate_failures do
      stamp = stamp_of(sam)
      Household::Leaving.new(user: sam).leave!
      before = stored

      patch admin_user_plan_path(sam), params: { plan_key: "family", household_stamp: stamp }

      expect(response).to redirect_to(edit_admin_user_plan_path(sam))
      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq(stale_alert)
      expect(stored).to eq(before)
      expect([ key_of(sam), key_of(ada) ]).to eq(%w[free free])

      follow_redirect!
      expect(main.text.squish).to include("Sam's household · Sam")
      expect(response.body).to include(stale_alert.gsub("'", "&#39;"), household_of(sam).plan_stamp)
    end

    it "changes nothing without the page's stamp", :aggregate_failures do
      sam
      shared = household_collection_of(ada)
      before = stored

      [ {}, { household_stamp: "0" * 64 }, { household_stamp: Household::Crossing.stamp(shared) },
        { household_stamp: [ household_of(sam).plan_stamp ] } ].each do |params|
        patch admin_user_plan_path(sam), params: { plan_key: "family", **params }

        expect(response).to redirect_to(edit_admin_user_plan_path(sam)), "#{params} answered #{response.status}"
        expect(flash[:alert]).to eq(stale_alert)
      end
      expect(stored).to eq(before)
    end
  end

  describe "who may", :hosted do
    it "answers a manager who is not an admin with 404", :aggregate_failures do
      stamp = household_of(ada).plan_stamp
      expect(Membership.find_by!(user_id: ada.id)).to be_manager
      sign_in_as(ada)

      get edit_admin_user_plan_path(ada)
      expect(response).to have_http_status(:not_found)
      patch admin_user_plan_path(ada), params: { plan_key: "family", household_stamp: stamp }
      expect(response).to have_http_status(:not_found)
      expect(key_of(ada)).to eq("free")
    end

    it "sends a visitor to sign in", :aggregate_failures do
      stamp = household_of(ada).plan_stamp

      get edit_admin_user_plan_path(ada)
      expect(response).to redirect_to(new_session_path)
      patch admin_user_plan_path(ada), params: { plan_key: "family", household_stamp: stamp }
      expect(response).to redirect_to(new_session_path)
      expect(key_of(ada)).to eq("free")
    end

    it "answers an id no user has with 404", :aggregate_failures do
      gone = create(:user)
      stamp = household_of(gone).plan_stamp
      gone.destroy!
      sign_in_as(admin)

      [ User.maximum(:id) + 100, gone.id ].each do |id|
        get edit_admin_user_plan_path(id)
        expect(response).to have_http_status(:not_found), "GET for #{id} answered #{response.status}"
        patch admin_user_plan_path(id), params: { plan_key: "family", household_stamp: stamp }
        expect(response).to have_http_status(:not_found), "PATCH for #{id} answered #{response.status}"
      end
    end
  end

  describe "with hosted mode off", hosted: false do
    it "answers 404 with hosted mode off", :aggregate_failures do
      stamp = household_of(ada).plan_stamp
      sign_in_as(admin)
      before = stored

      get edit_admin_user_plan_path(ada)
      expect(response).to have_http_status(:not_found)
      patch admin_user_plan_path(ada), params: { plan_key: "family", household_stamp: stamp }
      expect(response).to have_http_status(:not_found)
      expect(stored).to eq(before)
    end
  end

  describe "what else writes a plan" do
    def every_key = Household.pluck(:plan_key).uniq

    # Sent both as a top-level parameter and inside the form's own.
    def with_plan(params) = { plan_key: "family", **params.transform_values { it.is_a?(Hash) ? it.merge(plan_key: "family") : it } }

    def new_user_params(email) = { user: { name: "New", email_address: email, password: AuthenticationHelpers::PASSWORD } }

    def sign_up_params(email) = new_user_params(email).deep_merge(user: { password_confirmation: AuthenticationHelpers::PASSWORD })

    # One write as +user+, then signed out again.
    def as(user)
      sign_in_as(user)
      yield
      delete session_path
    end

    def sign_up_with_a_plan
      post registration_path, params: with_plan(sign_up_params("new@example.test"))
      expect(User.find_by(email_address: "new@example.test")).to be_present
      delete session_path
    end

    # The owner's household is on a plan with room, since a full one takes no one (spec 174 FR-4), and on one no write
    # here sends.
    def join_and_rename_with_a_plan(owner, joiner)
      household_of(owner).update!(plan_key: "family_plus")
      code = invitation_code_for(owner)
      as(joiner) { post household_membership_path, params: with_plan(invitation_code: code) }
      expect(household_of(joiner)).to eq(household_of(owner))
      as(owner) { patch household_path, params: with_plan(household: { name: "The loft" }) }
      expect(household_of(owner).name).to eq("The loft")
    end

    def add_and_edit_with_a_plan(user)
      sign_in_as(admin)
      post admin_users_path, params: with_plan(new_user_params("added@example.test"))
      expect(User.find_by(email_address: "added@example.test")).to be_present
      patch admin_user_path(user), params: with_plan(user: { name: "Renamed", email_address: user.email_address, password: "" })
      expect(user.reload.name).to eq("Renamed")
    end

    # A new household by each way one is made: sign-up, an admin, the operator command, a leave and a removal.
    def make_a_household_each_way
      post registration_path, params: sign_up_params("new@example.test")
      delete session_path
      sign_in_as(admin)
      post admin_users_path, params: new_user_params("added@example.test")
      User::Command.call(email: "operator@example.test", password: AuthenticationHelpers::PASSWORD)
      Household::Leaving.new(user: sam).leave!
      Household::Leaving.new(user: ada).remove!(noor.id)
    end

    it "takes a plan key from no other write", :aggregate_failures, :hosted, :password_reset do
      InstanceSetting.current.update!(sign_up_open: true)
      owner = create(:user)
      joiner = create(:user)

      sign_up_with_a_plan
      join_and_rename_with_a_plan(owner, joiner)
      add_and_edit_with_a_plan(joiner)

      expect(key_of(owner)).to eq("family_plus")
      expect(every_key).to contain_exactly("free", "family_plus")
    end

    in_both_hosted_modes do
      it "gives every new household Free", :aggregate_failures, :password_reset do
        InstanceSetting.current.update!(sign_up_open: true)
        sam
        noor
        household_of(ada).update!(plan_key: "family")
        known = Household.pluck(:id)

        make_a_household_each_way

        made = Household.where.not(id: known)
        expect(made.map(&:plan_key)).to eq([ "free" ] * 5)
        expect(key_of(ada)).to eq("family")
      end
    end

    it "takes the joined household's plan, and Free on leaving", :aggregate_failures, :hosted do
      owner = create(:user)
      joiner = create(:user)
      household_of(joiner).update!(plan_key: "family")
      household_of(owner).update!(plan_key: "collector_plus")

      join_household(joiner, of: owner)
      expect(household_of(joiner).limits).to eq(Household::Plan.find("collector_plus").limits)

      Household::Leaving.new(user: joiner).leave!
      expect(household_of(joiner).limits).to eq(Household::Plan.find("free").limits)
    end
  end
end
