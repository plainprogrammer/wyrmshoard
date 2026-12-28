require "rails_helper"

# Spec 174 Story 4: a household with as many members as its plan allows takes no one, at both steps of a join and when its
# manager asks for a code (AC-4.1 to AC-4.7), and with hosted mode off joining and the household page are as they were
# (AC-6.2).
RSpec.describe "A plan's member limit", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  def html = Nokogiri::HTML5(response.body)

  def main = html.at("main.c-household")

  def field_error = main.at("#invitation_code-error")&.text&.squish

  def buttons = main.css("button").map { it.text.squish }

  def status_line = html.at("#status").text.squish

  def full_sentence(plan = "Free", members = "1 member")
    "The #{plan} plan allows #{members}, so nobody can join. Ask whoever runs this site for a larger plan."
  end

  def full_error = "That household is full. Ask its manager."

  def household_of(user) = Membership.find_by!(user_id: user.id).household

  def put_on(user, key) = household_of(user).update!(plan_key: key)

  def confirm(code) = post(household_join_confirmation_path, params: { invitation_code: code })

  def join(code) = post(household_membership_path, params: { invitation_code: code })

  def rows = [ User, Account, Membership, Household, Household::Invitation ].map { |model| model.order(:id).map(&:attributes) }

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  context "when hosted", :hosted do
    it "shows the sentence in place of the create button to the manager of a full household", :aggregate_failures do # AC-4.1
      sign_in_as(ada)

      get household_path

      expect(main.css("h2").map(&:text)).to include("Invite someone")
      expect(main.css("p").map { it.text.squish }).to include(full_sentence)
      expect(buttons).not_to include("Create an invitation code")
      expect(main.text).not_to include("Create a code and pass it on yourself.")
    end

    it "answers a send of the create button with that alert and makes no code", :aggregate_failures do # AC-4.1
      sign_in_as(ada)

      post household_invitation_path

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      expect(flash[:alert]).to eq(full_sentence)
      expect(flash[:notice]).to be_nil
      expect(Household::Invitation.count).to eq(0)
    end

    it "refuses a send whether or not a code is live, and keeps the live one", :aggregate_failures do # decision 12
      invitation_code_for(ada)
      sign_in_as(ada)
      before = rows

      post household_invitation_path

      expect(flash[:alert]).to eq(full_sentence)
      expect(rows).to eq(before)
    end

    it "refuses a join at both steps under the field, changing neither household and keeping the code", :aggregate_failures do # AC-4.2
      code = invitation_code_for(ada)
      sign_in_as(sam)
      before = rows

      [ -> { confirm(code) }, -> { join(code) } ].each do |step|
        step.call
        expect(response).to have_http_status(:unprocessable_content)
        expect(field_error).to eq(full_error)
        expect(main.at("input#invitation_code")["value"]).to eq(code)
      end
      expect(rows).to eq(before)
      expect(Household::Invitation.find_live(code)).to be_present
    end

    it "refuses a confirmation of a household that filled meanwhile", :aggregate_failures do # AC-4.3
      put_on(ada, "family")
      code = invitation_code_for(ada)
      sign_in_as(sam)
      confirm(code)
      expect(response).to have_http_status(:ok)
      put_on(ada, "free")
      before = rows

      join(code)

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_error).to eq(full_error)
      expect(rows).to eq(before)
    end

    it "counts a refused join toward the attempt limit", :aggregate_failures do # decision 11
      code = invitation_code_for(ada)
      sign_in_as(sam)
      5.times { [ confirm(code), join(code) ] }
      expect(field_error).to eq(full_error)

      join(code)

      expect(response).to have_http_status(:too_many_requests)
      expect(status_line).to eq("Too many attempts. Try again in a few minutes.")
    end

    it "says the code is the reader's own before it says full", :aggregate_failures do # decision 11
      own = invitation_code_for(ada)
      sign_in_as(ada)

      [ -> { confirm(own) }, -> { join(own) } ].each do |step|
        step.call
        expect(field_error).to eq("That code is for your own household.")
      end
    end

    it "shows a live code and Withdraw beside the sentence, with the plan's figure", :aggregate_failures do # AC-4.4
      put_on(ada, "family")
      5.times { |number| join_household(create(:user, name: "Member #{number}"), of: ada) }
      code = invitation_code_for(ada)
      sign_in_as(ada)

      get household_path

      expect(main.at(".c-code").text).to eq(household_of(ada).invitation.formatted_code)
      expect(main.css("p").map { it.text.squish }).to include(full_sentence("Family", "6 members"))
      expect(buttons).to include("Withdraw code")
      expect(buttons).not_to include("Create an invitation code")
      expect(Household::Invitation.find_live(code)).to be_present
    end

    it "removes nobody from a household over its limit", :aggregate_failures do # AC-4.5
      join_household(sam, of: ada)
      join_household(create(:user, name: "Noor"), of: ada)
      sign_in_as(ada)

      get household_path

      expect(main.css(".c-members__name").size).to eq(3)
      expect(main.css("p").map { it.text.squish }).to include(full_sentence)
      expect(buttons).not_to include("Create an invitation code")
      expect(household_of(ada).memberships.count).to eq(3)
    end

    it "joins as before when there is room, whatever either household's printing count", :aggregate_failures do # AC-4.6
      put_on(ada, "family")
      fill_printings(ada.account, 600)
      fill_printings(sam.account, 600)
      code = invitation_code_for(ada)
      sign_in_as(sam)

      join(code)

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      expect(flash[:notice]).to eq("You joined Ada's household.")
      expect(household_of(sam)).to eq(household_of(ada))
    end

    describe "a household with more members than its plan allows" do # AC-4.7
      before { join_household(sam, of: ada) }

      it "lets a member leave", :aggregate_failures do
        sign_in_as(sam)

        delete household_membership_path

        expect(response).to have_http_status(:see_other)
        expect(household_of(sam)).not_to eq(household_of(ada))
      end

      it "lets a manager remove a member", :aggregate_failures do
        sign_in_as(ada)

        delete household_member_path(sam.id)

        expect(response).to have_http_status(:see_other)
        expect(household_of(sam)).not_to eq(household_of(ada))
      end

      it "lets an admin delete a user", :aggregate_failures do
        sign_in_as(create(:admin, name: "Ann"))

        delete admin_user_path(sam)

        expect(response).to have_http_status(:see_other)
        expect(User.where(id: sam.id)).to be_empty
      end
    end
  end

  context "with hosted mode off", hosted: false do
    it "reads the household for a new code only inside the write that makes it", :aggregate_failures do # AC-6.3
      sign_in_as(ada)
      reads = []
      subscriber = ->(*, payload) { reads << payload[:sql] if !payload[:cached] && payload[:sql].match?(/\ASELECT.*FROM "households"/) }

      ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") { post household_invitation_path }

      expect(flash[:notice]).to eq("Created an invitation code.")
      expect(reads.size).to eq(1)
    end

    it "joins and draws the household page as before", :aggregate_failures do # AC-6.2
      sign_in_as(ada)
      get household_path
      expect(buttons).to include("Create an invitation code")
      expect(main.text.squish).to include("Create a code and pass it on yourself.")
      expect(main.text).not_to include("plan")

      post household_invitation_path
      expect(flash[:notice]).to eq("Created an invitation code.")

      code = Household::Invitation.sole.invitation_code
      switch_to(sam)
      confirm(code)
      expect(response).to have_http_status(:ok)
      join(code)
      expect(flash[:notice]).to eq("You joined Ada's household.")
      expect(household_of(sam)).to eq(household_of(ada))
    end
  end
end
