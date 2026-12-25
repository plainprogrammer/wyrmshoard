require "rails_helper"

# Spec 122 decisions 2 and 4 to 6: leaving a household from its page, the confirmation and what each request answers.
RSpec.describe "Leaving a household", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def title = html.at("title").text
  def status_line = html.at("#status").text.squish
  def headings = main.css("h2").map(&:text)
  def paragraphs = main.css("p").map { it.text.squish }
  def leave_link = main.at("a[href='#{new_household_membership_removal_path}']")
  def rows = [ User, Account, Membership, Household, Household::Invitation ].map { |model| model.order(:id).map(&:attributes) }

  # The leave confirmation's one sentence: the reader's own count, then what stays with the household (spec 123 decision 15).
  def confirmation(own = "", household = "")
    "You keep your own collection#{own}. You will no longer see or change the household collection#{household}, " \
      "which stays with the household."
  end

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  describe "the household page's Leave section" do
    before { join_household(sam, of: ada) }

    it "is a plain member's last section, with a link to the leave page (AC-1.1)", :aggregate_failures do
      sign_in_as(sam)

      get household_path

      expect(headings).to eq([ "Members", "Leave" ])
      expect(main.css("section").last.at("h2").text).to eq("Leave")
      expect(main.css("section").last.css("p").map { it.text.squish }).to eq([ "You keep your own collection.", "Leave household" ])
      expect([ leave_link.text, leave_link["class"] ]).to eq([ "Leave household", "c-btn c-btn--secondary" ])
    end

    # Spec 130 decision 6, ruling P1: it supersedes spec 122 AC-1.6's "no Leave section".
    it "shows the only manager the Leave section, whose link is refused", :aggregate_failures do
      sign_in_as(ada)

      get household_path

      expect(headings).to eq([ "Members", "Invitation code", "Leave" ])
      expect(main.css("section").last.css("p").map { it.text.squish }).to eq([ "You keep your own collection.", "Leave household" ])
      get leave_link["href"]
      expect(main.at("h1").text).to eq("You're the only manager")
    end

    it "is shown to a manager beside another manager", :aggregate_failures do
      Membership.find_by!(user_id: sam.id).update!(role: "manager")
      sign_in_as(ada)

      get household_path

      expect(headings).to eq([ "Members", "Invitation code", "Leave" ])
      expect(leave_link).to be_present
    end
  end

  it "shows a household of one no Leave section", :aggregate_failures do
    sign_in_as(ada)

    get household_path

    expect(headings).to eq([ "Invite someone", "Join a household" ])
    expect(leave_link).to be_nil
  end

  describe "the leave page of a member" do
    before do
      join_household(sam, of: ada)
      sign_in_as(sam)
    end

    it "asks before leaving and writes nothing (AC-1.2)", :aggregate_failures do
      before = rows

      get new_household_membership_removal_path

      expect([ response.status, title ]).to eq([ 200, "Leave household · Wyrm's Hoard" ])
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("Leave Ada's household?")
      expect(paragraphs).to eq([ confirmation ])
      form = main.at("form[action='#{household_membership_path}']")
      expect(form.at("input[name=_method]")["value"]).to eq("delete")
      expect(form.at("button.c-btn.c-btn--danger").text).to eq("Leave household")
      expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
      expect(rows).to eq(before)
    end

    it "states the reader's own count of copies (AC-1.2)", :aggregate_failures do
      create(:lot, account: ada.account, quantity: 7)
      lot = create(:lot, account: sam.account, quantity: 1)

      get new_household_membership_removal_path
      expect(paragraphs).to eq([ confirmation(", 1 copy") ])

      lot.update!(quantity: 1204)
      get new_household_membership_removal_path
      expect(paragraphs).to eq([ confirmation(", 1,204 copies") ])
    end

    it "counts the reader's own copies while they work in the household collection (spec 123 decision 3)", :aggregate_failures do
      create(:lot, account: sam.account, quantity: 3)
      create(:lot, account: household_collection_of(sam), quantity: 50)
      use_household_collection(sam)

      get new_household_membership_removal_path

      expect(paragraphs).to eq([ confirmation(", 3 copies", ", 50 copies") ])
    end

    it "leaves and says so (AC-1.3, AC-1.4)", :aggregate_failures do
      delete household_membership_path

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("You left Ada's household.")
      expect([ main.at("h1").text, headings ]).to eq([ "Household", [ "Invite someone", "Join a household" ] ])
      expect(Membership.find_by!(user_id: sam.id)).to have_attributes(role: "manager")
      get collection_path
      expect(response).to have_http_status(:ok)
    end

    it "ignores a household or account in the request", :aggregate_failures do
      olga = create(:user, name: "Olga")
      sneaky = { household_id: olga.membership.household_id, account_id: olga.account_id, user_id: ada.id }
      untouched = [ olga, ada ].map { Membership.find_by!(user_id: it.id).attributes }

      get new_household_membership_removal_path(sneaky)
      expect(main.at("h1").text).to eq("Leave Ada's household?")
      delete household_membership_path, params: sneaky

      expect(status_line_after_redirect).to eq("You left Ada's household.")
      expect([ olga, ada ].map { Membership.find_by!(user_id: it.id).attributes }).to eq(untouched)
    end

    def status_line_after_redirect
      follow_redirect!
      status_line
    end
  end

  describe "the only manager" do
    before do
      join_household(sam, of: ada)
      sign_in_as(ada)
    end

    it "is answered with the refusal and no button (AC-1.6)", :aggregate_failures do
      get new_household_membership_removal_path

      expect([ response.status, title ]).to eq([ 200, "You're the only manager · Wyrm's Hoard" ])
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("You're the only manager")
      expect(paragraphs).to eq([ "Make another member a manager before you leave." ])
      expect(main.css("a.c-btn--secondary").map { [ it.text, it["href"] ] }).to eq([ [ "Back to the household", household_path ] ])
      expect(main.css("button, form")).to be_empty
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
    end

    it "is sent to the refusal by a leave request, with nothing written (AC-1.7)", :aggregate_failures do
      before = rows

      delete household_membership_path

      expect(response).to redirect_to(new_household_membership_removal_path).and have_http_status(:see_other)
      expect(rows).to eq(before)
    end

    it "does not count leave requests against the join's attempts", :aggregate_failures do
      11.times do
        delete household_membership_path
        expect(response).to have_http_status(:see_other)
      end

      post household_join_confirmation_path, params: { invitation_code: "0000-0000" }

      expect(response).not_to have_http_status(:too_many_requests)
    end
  end

  it "sends a person alone to the household page, with no message (AC-1.9)", :aggregate_failures do
    sign_in_as(ada)
    before = rows

    get new_household_membership_removal_path
    expect(response).to redirect_to(household_path)

    delete household_membership_path
    expect(response).to redirect_to(household_path).and have_http_status(:see_other)
    follow_redirect!
    expect(status_line).to eq("")
    expect(rows).to eq(before)
  end

  it "sends a visitor to sign in and writes nothing (AC-4.7)", :aggregate_failures do
    join_household(sam, of: ada)
    before = rows

    [ -> { get new_household_membership_removal_path }, -> { delete household_membership_path } ].each do |request|
      request.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(rows).to eq(before)
  end

  it "lets a leaver join another household with its live code (AC-1.5)", :aggregate_failures do
    join_household(sam, of: ada)
    code = invitation_code_for(create(:user, name: "Olga"))
    sign_in_as(sam)
    delete household_membership_path

    post household_join_confirmation_path, params: { invitation_code: code }
    expect(main.at("h1").text).to eq("Join Olga's household?")
    post household_membership_path, params: { invitation_code: code }

    follow_redirect!
    expect(status_line).to eq("You joined Olga's household.")
  end

  it "keeps the old household at 404 for the leaver's records (AC-1.4)", :aggregate_failures do
    join_household(sam, of: ada)
    account = sam.account
    paths = [ edit_lot_path(create(:lot, account:)), edit_location_path(create(:location, account:)),
      deck_path(create(:deck, account:)), edit_wish_path(create(:wish, account:)) ]
    sign_in_as(sam)
    delete household_membership_path
    switch_to(ada)

    paths.each do |path|
      get path
      expect(response).to have_http_status(:not_found), "#{path} answered #{response.status}"
    end
  end
end
