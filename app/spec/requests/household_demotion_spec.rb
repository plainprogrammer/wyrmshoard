require "rails_helper"

# Spec 130 decisions 3, 4, 7 and 9: a manager stops being one, after a confirmation, while another manager remains.
RSpec.describe "Stopping being a household's manager", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before do
    travel_to(Time.utc(2026, 12, 1)) { ada }
    travel_to(Time.utc(2026, 12, 2)) { join_household(sam, of: ada) }
  end

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def title = html.at("title").text
  def status_line = html.at("#status").text.squish
  def headings = main.css("h2").map(&:text)
  def paragraphs = main.css("p").map { it.text.squish }
  def rows = [ User, Account, Membership, Household, Household::Invitation, Lot ].map { |model| model.order(:id).map(&:attributes) }
  def role_of(user) = Membership.find_by!(user_id: user.id).role
  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

  # Every row of the household's tables, without what a role write may change on +user+'s own membership.
  def rows_but_the_role_of(user)
    memberships = Membership.order(:id).map { it.user_id == user.id ? it.attributes.except("role", "updated_at") : it.attributes }
    [ memberships, *[ User, Account, Household, Household::Invitation ].map { |model| model.order(:id).map(&:attributes) } ]
  end

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # A browser of its own, signed in as +user+.
  def browser(user)
    open_session.tap do |tab|
      tab.post session_path, params: { email_address: user.email_address, password: AuthenticationHelpers::PASSWORD }
    end
  end

  def status_of(tab) = Nokogiri::HTML5(tab.response.body).at("#status").text.squish

  describe "beside another manager" do
    before { make_manager(sam) }

    it "asks before stepping down and writes nothing", :aggregate_failures do
      sign_in_as(ada)
      before = rows

      get new_household_membership_demotion_path

      expect([ response.status, title ]).to eq([ 200, "Stop being a manager · Wyrm's Hoard" ])
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("Stop being a manager?")
      expect(paragraphs).to eq([ "You stay in the household as a member. The other managers can still manage it." ])
      form = main.at("form[action='#{household_membership_demotion_path}']")
      expect([ form["method"], form.at("input[name=_method]") ]).to eq([ "post", nil ])
      expect(form.at("button.c-btn.c-btn--primary").text).to eq("Stop being a manager")
      expect(main.css(".c-btn--danger")).to be_empty
      expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
      expect(html.css(".c-tabbar")).not_to be_empty
      expect(rows).to eq(before)
    end

    it "steps down and says so", :aggregate_failures do
      invitation_code_for(ada)
      sign_in_as(ada)
      untouched = rows_but_the_role_of(ada)

      post household_membership_demotion_path

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(status_line).to eq("You're no longer a manager.")
      expect(main.css(".c-members li").first.at(".c-tag").text).to eq("Member")
      expect([ role_of(ada), role_of(sam) ]).to eq(%w[member manager])
      expect(rows_but_the_role_of(ada)).to eq(untouched)
    end

    it "leaves a stepped-down manager no manager's action", :aggregate_failures do
      noor = join_household(create(:user, name: "Noor"), of: ada)
      invitation_code_for(ada)
      sign_in_as(ada)
      post household_membership_demotion_path
      before = rows

      get household_path
      expect(headings).to eq([ "Members", "Leave" ])
      expect(main.css(".c-code")).to be_empty

      [ -> { post household_invitation_path }, -> { delete household_invitation_path },
        -> { delete household_member_path(noor.id) }, -> { get new_household_member_promotion_path(noor.id) },
        -> { post household_member_promotion_path(noor.id) } ].each do |request|
        request.call
        expect(response).to have_http_status(:not_found), "#{self.request.request_method} #{self.request.path} answered #{response.status}"
      end
      expect(rows).to eq(before)
    end

    it "lets one of two managers step down when both confirm", :aggregate_failures do
      tabs = [ browser(ada), browser(sam) ]
      tabs.each do |tab|
        tab.get new_household_membership_demotion_path
        expect(tab.response).to have_http_status(:ok)
      end

      first, second = tabs
      first.post household_membership_demotion_path
      second.post household_membership_demotion_path

      expect([ first.response.status, first.response.location ]).to eq([ 303, "http://www.example.com#{household_path}" ])
      expect([ second.response.status, second.response.location ])
        .to eq([ 303, "http://www.example.com#{new_household_membership_demotion_path}" ])
      second.follow_redirect!
      expect(second.response.body).to include("Make another member a manager before you stop being one.")
      expect([ role_of(ada), role_of(sam) ]).to eq(%w[member manager])
    end

    it "refuses stepping down once the other manager has left", :aggregate_failures do
      join_household(create(:user, name: "Noor"), of: ada)
      tab = browser(ada)
      tab.get new_household_membership_demotion_path
      sign_in_as(sam)
      delete household_membership_path
      before = rows

      tab.post household_membership_demotion_path

      expect([ tab.response.status, tab.response.location ])
        .to eq([ 303, "http://www.example.com#{new_household_membership_demotion_path}" ])
      expect(rows).to eq(before)
      expect(Membership.where(household_id: ada.membership.household_id).manager.pluck(:user_id)).to eq([ ada.id ])
    end

    it "sends a manager whose only companion has left to the household page, with no message", :aggregate_failures do
      tab = browser(ada)
      tab.get new_household_membership_demotion_path
      sign_in_as(sam)
      delete household_membership_path
      before = rows

      tab.post household_membership_demotion_path

      expect([ tab.response.status, tab.response.location ]).to eq([ 303, "http://www.example.com#{household_path}" ])
      tab.follow_redirect!
      expect(status_of(tab)).to eq("")
      expect(rows).to eq(before)
    end
  end

  describe "the only manager" do
    before { sign_in_as(ada) }

    it "refuses the only manager with no button", :aggregate_failures do
      get new_household_membership_demotion_path

      expect([ response.status, title ]).to eq([ 200, "You're the only manager · Wyrm's Hoard" ])
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("You're the only manager")
      expect(paragraphs).to eq([ "Make another member a manager before you stop being one." ])
      expect(main.css("a.c-btn--secondary").map { [ it.text, it["href"] ] }).to eq([ [ "Back to the household", household_path ] ])
      expect(main.css("button, form")).to be_empty
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
    end

    it "sends the only manager's request to that page with nothing written", :aggregate_failures do
      before = rows

      post household_membership_demotion_path

      expect(response).to redirect_to(new_household_membership_demotion_path).and have_http_status(:see_other)
      expect(rows).to eq(before)
    end

    it "lets the only manager hand on and leave", :aggregate_failures do
      post household_member_promotion_path(sam.id)

      delete household_membership_path

      follow_redirect!
      expect(status_line).to eq("You left Ada's household.")
      expect(role_of(sam)).to eq("manager")
      expect(Membership.find_by!(user_id: sam.id).household.users).to eq([ sam ])
    end

    it "lets the only manager hand on and stay as a member", :aggregate_failures do
      household = ada.membership.household_id
      post household_member_promotion_path(sam.id)

      post household_membership_demotion_path

      follow_redirect!
      expect([ role_of(ada), role_of(sam) ]).to eq(%w[member manager])
      expect(Membership.find_by!(user_id: ada.id).household_id).to eq(household)
      expect([ main.at("h1").text, headings ]).to eq([ "Ada's household", [ "Members", "Leave" ] ])
    end
  end

  it "sends a plain member and a person alone to the household page with no message", :aggregate_failures do
    olga = create(:user, name: "Olga")

    [ sam, olga ].each do |user|
      switch_to(user)
      get household_path # uses up the sign-in's own line
      before = rows

      [ -> { get new_household_membership_demotion_path }, -> { post household_membership_demotion_path } ].each do |request|
        request.call
        expect(response).to redirect_to(household_path).and have_http_status(:see_other)
        follow_redirect!
        expect(status_line).to eq("")
      end
      expect(rows).to eq(before)
    end
  end

  it "sends a visitor to sign in", :aggregate_failures do
    make_manager(sam)
    before = rows

    [ -> { get new_household_membership_demotion_path }, -> { post household_membership_demotion_path } ].each do |request|
      request.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(rows).to eq(before)
  end
end
