require "rails_helper"

# Spec 122 decisions 3, 5 and 6: a manager removes a member from the household page, after a confirmation.
RSpec.describe "Removing a member from a household", type: :request do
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
  def rows = [ User, Account, Membership, Household, Household::Invitation, Lot ].map { |model| model.order(:id).map(&:attributes) }
  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

  # The names whose rows have a menu, each with what the menu holds.
  def row_menus
    get household_path
    main.css(".c-members li .c-menu").map do |menu|
      [ menu.at("summary")["aria-label"], menu.css(".c-menu__item").map { [ it.text, it["href"], it["class"] ] } ]
    end
  end

  # A plain member's row menu: spec 130 puts "Make manager" before the removal.
  def menu_of(user)
    [ "Actions for #{user.name}",
      [ [ "Make manager", new_household_member_promotion_path(user.id), "c-menu__item" ],
        [ "Remove from household", new_household_member_removal_path(user.id), "c-menu__item c-menu__item--danger" ] ] ]
  end

  # The reader's own row's, beside another manager (spec 130 decision 5).
  def own_menu_of(user)
    [ "Actions for #{user.name}", [ [ "Stop being a manager", new_household_membership_demotion_path, "c-menu__item" ] ] ]
  end

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # Both removal requests for +id+, each expected to answer 404.
  def expect_not_found(id)
    [ -> { get new_household_member_removal_path(id) }, -> { delete household_member_path(id) } ].each do |request|
      request.call
      expect(response).to have_http_status(:not_found), "#{self.request.request_method} #{self.request.path} answered #{response.status}"
    end
  end

  # Spec 130 decision 5 supersedes spec 122 AC-2.1 in part: the reader's own row has a menu beside another manager.
  it "gives a manager a menu on each plain member's row and their own, none on another manager's (AC-2.1, AC-2.5)", :aggregate_failures do
    noor = join_household(create(:user, name: "Noor"), of: ada)
    make_manager(join_household(create(:user, name: "Pim"), of: ada))
    sign_in_as(ada)

    expect(row_menus).to eq([ own_menu_of(ada), menu_of(sam), menu_of(noor) ])
    expect(main.css(".c-members li").last.at(".c-menu")).to be_nil

    switch_to(noor)
    expect(row_menus).to be_empty
  end

  it "asks before removing and states nothing of the member's collection (AC-2.2)", :aggregate_failures do
    create(:lot, account: sam.account, quantity: 37)
    sign_in_as(ada)
    before = rows

    get new_household_member_removal_path(sam.id)

    expect([ response.status, title ]).to eq([ 200, "Remove Sam · Wyrm's Hoard" ])
    expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("Remove Sam from Ada's household?")
    expect(main.css("p").map { it.text.squish }).to eq([ "Sam keeps their own collection. " \
      "Sam will no longer see or change the household collection, and nothing in it changes. Sam joined 2 December 2026." ])
    form = main.at("form[action='#{household_member_path(sam.id)}']")
    expect(form.at("input[name=_method]")["value"]).to eq("delete")
    expect(form.at("button.c-btn.c-btn--danger").text).to eq("Remove Sam")
    expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
    expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
    expect(main.text).not_to include("37", "copies")
    expect(rows).to eq(before)
  end

  it "removes and says so (AC-2.3)", :aggregate_failures do
    code = invitation_code_for(ada)
    household = Membership.find_by!(user_id: ada.id).household
    sign_in_as(ada)

    delete household_member_path(sam.id)

    expect(response).to redirect_to(household_path).and have_http_status(:see_other)
    follow_redirect!
    expect(status_line).to eq("Removed Sam from the household.")
    expect(Membership.find_by!(user_id: sam.id)).to have_attributes(role: "manager")
    expect(Membership.find_by!(user_id: sam.id).household.name).to eq("Sam's household")
    expect([ household.reload.users.to_a, household.invitation.invitation_code ]).to eq([ [ ada ], code ])
    expect_household_invariants!
  end

  it "answers 404 for every id that is not a plain member of one's own household (AC-2.6)", :aggregate_failures do
    noor = join_household(create(:user, name: "Noor"), of: ada)
    make_manager(noor)
    gone = join_household(create(:user, name: "Pim"), of: ada)
    olga = create(:user, name: "Olga")
    sign_in_as(ada)
    delete household_member_path(gone.id)
    before = rows

    [ olga.id, ada.id, noor.id, User.maximum(:id) + 1, "#{sam.id}abc", gone.id ].each { expect_not_found(it) }

    expect(rows).to eq(before)
  end

  it "answers 404 to every request of a plain member, an admin's too (AC-2.5)", :aggregate_failures do
    noor = join_household(create(:admin, name: "Noor"), of: ada)
    before = rows

    [ sam, noor ].each do |member|
      switch_to(member)
      expect(row_menus).to be_empty, "#{member.name} is drawn a row menu"
      [ ada, sam, noor ].each { expect_not_found(it.id) }
    end

    expect(rows).to eq(before)
  end

  it "ignores a household, role or account in the request (AC-2.7)", :aggregate_failures do
    olga = create(:user, name: "Olga")
    sneaky = { household_id: olga.membership.household_id, account_id: olga.account_id, role: "manager", user_id: olga.id }
    olgas = Membership.find_by!(user_id: olga.id).attributes
    sign_in_as(ada)

    get new_household_member_removal_path(sam.id, sneaky)
    expect(main.at("h1").text).to eq("Remove Sam from Ada's household?")
    delete household_member_path(sam.id), params: sneaky

    expect(response).to redirect_to(household_path)
    expect(Membership.find_by!(user_id: sam.id)).to have_attributes(role: "manager")
    expect(Membership.find_by!(user_id: sam.id).household.name).to eq("Sam's household")
    expect(Membership.find_by!(user_id: olga.id).attributes).to eq(olgas)
  end

  it "sends a visitor to sign in and writes nothing (AC-4.7)", :aggregate_failures do
    before = rows

    [ -> { get new_household_member_removal_path(sam.id) }, -> { delete household_member_path(sam.id) } ].each do |request|
      request.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(rows).to eq(before)
  end
end
