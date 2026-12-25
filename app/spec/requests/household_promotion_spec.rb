require "rails_helper"

# Spec 130 decisions 2 and 4: a manager makes a plain member of their household a manager, after a confirmation.
RSpec.describe "Making a household member a manager", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before do
    travel_to(Time.utc(2026, 12, 1)) { ada }
    travel_to(Time.utc(2026, 12, 12)) { join_household(sam, of: ada) }
  end

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def title = html.at("title").text
  def status_line = html.at("#status").text.squish
  def rows = [ User, Account, Membership, Household, Household::Invitation, Lot ].map { |model| model.order(:id).map(&:attributes) }
  def role_of(user) = Membership.find_by!(user_id: user.id).role
  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

  # Every membership's attributes by user, without what a role write may change on +user+'s own row.
  def memberships_but_the_role_of(user)
    Membership.order(:id).map { it.user_id == user.id ? it.attributes.except("role", "updated_at") : it.attributes }
  end

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # Both promotion requests for +id+.
  def promotion_requests(id)
    [ -> { get new_household_member_promotion_path(id) }, -> { post household_member_promotion_path(id) } ]
  end

  def expect_not_found(id)
    promotion_requests(id).each do |request|
      request.call
      expect(response).to have_http_status(:not_found), "#{self.request.request_method} #{self.request.path} answered #{response.status}"
    end
  end

  it "asks before promoting and writes nothing", :aggregate_failures do
    sign_in_as(ada)
    before = rows

    get new_household_member_promotion_path(sam.id)

    expect([ response.status, title ]).to eq([ 200, "Make Sam a manager · Wyrm's Hoard" ])
    expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("Make Sam a manager?")
    expect(main.css("p").map { it.text.squish }).to eq([ "A manager can create invitation codes, remove members, make other members " \
      "managers and rename the household. You stay a manager, and only Sam can give up the role. Sam joined 12 December 2026." ])
    form = main.at("form[action='#{household_member_promotion_path(sam.id)}']")
    expect([ form["method"], form.at("input[name=_method]") ]).to eq([ "post", nil ])
    expect(form.at("button.c-btn.c-btn--primary").text).to eq("Make Sam a manager")
    expect(main.css(".c-btn--danger")).to be_empty
    expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
    expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
    expect(html.css(".c-tabbar")).not_to be_empty
    expect(rows).to eq(before)
  end

  it "promotes and says so", :aggregate_failures do
    sign_in_as(ada)
    untouched = memberships_but_the_role_of(sam)
    others = [ User, Account, Household ].map { |model| model.order(:id).map(&:attributes) }

    post household_member_promotion_path(sam.id)

    expect(response).to redirect_to(household_path).and have_http_status(:see_other)
    follow_redirect!
    expect(status_line).to eq("Sam is now a manager.")
    expect(main.css(".c-members li").last.at(".c-tag").text).to eq("Manager")
    expect([ role_of(ada), role_of(sam) ]).to eq(%w[manager manager])
    expect(memberships_but_the_role_of(sam)).to eq(untouched)
    expect([ User, Account, Household ].map { |model| model.order(:id).map(&:attributes) }).to eq(others)
  end

  it "answers 404 to whoever isn't a manager", :aggregate_failures do
    noor = join_household(create(:admin, name: "Noor"), of: ada)
    before = rows

    [ sam, noor ].each do |member|
      switch_to(member)
      # A plain member naming a manager must not get the manager's quiet answer.
      [ ada, sam, noor ].each { expect_not_found(it.id) }
    end

    expect(rows).to eq(before)
  end

  it "answers 404 to an id that names no member to promote", :aggregate_failures do
    gone = join_household(create(:user, name: "Pim"), of: ada)
    olga = create(:user, name: "Olga")
    sign_in_as(ada)
    delete household_member_path(gone.id)
    before = rows

    [ olga.id, ada.id, 999_999, "#{sam.id}abc", gone.id ].each { expect_not_found(it) }

    expect(rows).to eq(before)
  end

  it "sends a manager who names another manager to the page, quietly", :aggregate_failures do
    make_manager(sam)
    sign_in_as(ada)
    get household_path # uses up the sign-in's own line
    before = rows

    promotion_requests(sam.id).each do |request|
      request.call
      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("")
    end

    expect(rows).to eq(before)
  end

  it "ignores a role, household or account in the request", :aggregate_failures do
    olga = create(:user, name: "Olga")
    sneaky = { role: "member", household_id: olga.membership.household_id, account_id: olga.account_id, user_id: olga.id }
    sign_in_as(ada)
    untouched = memberships_but_the_role_of(sam)

    get new_household_member_promotion_path(sam.id, sneaky)
    expect(main.at("h1").text).to eq("Make Sam a manager?")
    post household_member_promotion_path(sam.id), params: sneaky

    expect(response).to redirect_to(household_path)
    expect(role_of(sam)).to eq("manager")
    expect(memberships_but_the_role_of(sam)).to eq(untouched)
  end

  it "answers 404 once the actor is no longer a manager", :aggregate_failures do
    noor = join_household(create(:user, name: "Noor"), of: ada)
    make_manager(noor)
    sign_in_as(ada)
    get new_household_member_promotion_path(sam.id)
    expect(response).to have_http_status(:ok)
    Membership.find_by!(user_id: ada.id).update!(role: "member")
    before = rows

    post household_member_promotion_path(sam.id)

    expect(response).to have_http_status(:not_found)
    expect(rows).to eq(before)
  end

  it "sends a visitor to sign in", :aggregate_failures do
    before = rows

    promotion_requests(sam.id).each do |request|
      request.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(rows).to eq(before)
  end
end
