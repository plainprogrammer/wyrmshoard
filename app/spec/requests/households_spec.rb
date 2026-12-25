require "rails_helper"

# Spec 120 decisions 4 to 6 and 11: the household page and its invitation code's buttons.
RSpec.describe "The household page", type: :request do
  let(:manager) { create(:user, name: "Ada") }

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def status_line = html.at("#status").text.squish
  def title = html.at("title").text
  def buttons = main.css("button, input[type=submit]").map { it["value"].presence || it.text.squish }
  def household = manager.membership.household
  def invitation = Household::Invitation.find_by(household:)

  # Signing in while signed in only redirects, so whoever was signed in signs out first.
  def switch_to(user)
    delete session_path
    sign_in_as(user)
  end

  describe "a household of one" do
    before { sign_in_as(manager) }

    it "shows only how to invite and how to join (AC-3.2)", :aggregate_failures do
      get household_path

      expect(response).to have_http_status(:ok)
      expect(title).to eq("Household · Wyrm's Hoard")
      expect(main.at("h1").text).to eq("Household")
      expect(main.text).to include("Your collection is private. In a household, each person keeps their own.",
        "Create a code and pass it on yourself.")
      expect(main.css("h2").map(&:text)).to eq([ "Invite someone", "Join a household" ])
      expect(buttons).to eq([ "Create an invitation code", "Join" ])
      expect(main.at("label[for=invitation_code]").text).to eq("Invitation code")
      expect(main.text).not_to include("Ada", "Members", "Manager")
      expect(main.css(".c-tag, .c-members, .c-pagehead__stats, .c-code")).to be_empty
    end

    it "asks for the code in a full-page form that names no one" do
      get household_path
      field = main.at("input#invitation_code")

      form = main.at("form.c-form")

      expect([ form["action"], form["data-turbo"], field.to_h.except("type", "id") ])
        .to eq([ household_join_confirmation_path, "false",
          { "name" => "invitation_code", "autocomplete" => "off", "autocapitalize" => "characters", "autocorrect" => "off", "spellcheck" => "false" } ])
    end

    it "creates a code and shows it with its expiry (AC-1.1)", :aggregate_failures do
      travel_to Time.utc(2026, 12, 24, 14, 5)

      post household_invitation_path

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("Created an invitation code.")
      expect(main.at(".c-code").text).to eq(invitation.formatted_code).and match(/\A\w{4}-\w{4}\z/)
      expect(main.text).to include("Works once, until 31 December 2026 at 14:05 UTC.")
      expect(main.text).not_to include("Create a code and pass it on yourself.")
      expect(buttons).to eq([ "Withdraw code", "Join" ])
    end

    it "keeps a live code without a result line (AC-1.3)", :aggregate_failures do
      post household_invitation_path
      follow_redirect!
      kept = [ invitation.invitation_code, invitation.expires_at ]

      post household_invitation_path

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("")
      expect([ invitation.invitation_code, invitation.expires_at, Household::Invitation.count ]).to eq([ *kept, 1 ])
    end

    it "offers a new code once it expired (AC-1.4)", :aggregate_failures do
      freeze_time # so that the whole lifetime later is exactly the instant of expiry
      post household_invitation_path
      follow_redirect!
      old = invitation.formatted_code
      travel Household::Invitation::LIFETIME

      get household_path
      expect(response.body).not_to include(old)
      expect(buttons).to eq([ "Create an invitation code", "Join" ])

      post household_invitation_path
      follow_redirect!
      expect(status_line).to eq("Created an invitation code.")
      expect(main.at(".c-code").text).not_to eq(old)
      expect(Household::Invitation.count).to eq(1)
    end

    it "withdraws the code, twice alike (AC-1.5)", :aggregate_failures do
      post household_invitation_path
      code = invitation.invitation_code

      2.times do
        delete household_invitation_path

        expect(response).to redirect_to(household_path).and have_http_status(:see_other)
        follow_redirect!
        expect(status_line).to eq("Withdrew the invitation code.")
        expect(buttons).to eq([ "Create an invitation code", "Join" ])
      end
      expect(Household::Invitation.find_live(code)).to be_nil
    end

    it "ignores a household id in the request (AC-1.8)", :aggregate_failures do
      other = create(:household_invitation)

      post household_invitation_path, params: { household_id: other.household_id }
      expect(invitation).to be_present
      delete household_invitation_path, params: { household_id: other.household_id, id: other.id }

      expect(invitation).to be_nil
      expect(Household::Invitation.all).to contain_exactly(other)
    end

    it "is not stored, by the browser or by Turbo", :aggregate_failures do
      get household_path

      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(html.at("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
    end
  end

  describe "a household of two or more" do
    let(:sam) { create(:user, name: "Sam") }

    before do
      travel_to(Time.utc(2026, 12, 1)) { manager }
      travel_to(Time.utc(2026, 12, 2)) { join_household(sam, of: manager) }
    end

    it "shows a manager the members and the code (AC-3.3)", :aggregate_failures do
      code = invitation_code_for(manager)
      sign_in_as(manager)

      get household_path

      expect([ title, main.at("h1").text ]).to eq([ "Ada's household · Wyrm's Hoard", "Ada's household" ])
      expect(main.at(".c-pagehead__stats").text).to eq("2 members")
      expect(main.css("h2").map(&:text)).to eq([ "Members", "Invitation code" ])
      expect(main.css(".c-members li").map { it.text.squish })
        .to eq([ "Ada (you) Manager joined 1 December 2026", "Sam Member joined 2 December 2026 Remove from household" ])
      expect(main.css(".c-members .c-tag").map(&:text)).to eq(%w[Manager Member])
      expect(main.at(".c-code").text.delete("-")).to eq(code)
      expect(buttons).to eq([ "Withdraw code" ])
      expect(main.at("#invitation_code")).to be_nil
      expect(main.css(".c-menu").size).to eq(1)
      expect(main.css(".c-members li").last.at(".c-menu summary")["aria-label"]).to eq("Actions for Sam")
      expect(main.text).not_to include("Leave", "Rename", "Your collection is private", "Join a household")
    end

    # "Zed" sorts after "Ada" and was made after her, so only the membership's date puts them first.
    it "lists members by membership date, not by name or by when they were made (AC-3.3)" do
      travel_to(Time.utc(2026, 11, 30)) { join_household(create(:user, name: "Zed"), of: manager) }
      sign_in_as(manager)

      get household_path

      expect(main.css(".c-members__name").map { it.text.squish }).to eq([ "Zed", "Ada (you)", "Sam" ])
    end

    it "shows a plain member no invitation section and never the code (AC-1.6, AC-3.4)", :aggregate_failures do
      code = invitation_code_for(manager)
      sign_in_as(sam)

      get household_path

      expect(main.css("h2").map(&:text)).to eq([ "Members", "Leave" ])
      expect(main.css(".c-members li").map { it.text.squish })
        .to eq([ "Ada Manager joined 1 December 2026", "Sam (you) Member joined 2 December 2026" ])
      expect(buttons).to be_empty
      expect(response.body).not_to include(code, "#{code.first(4)}-#{code.last(4)}")
    end

    it "answers 404 to a plain member's create and withdraw, an admin's too (AC-1.6, AC-1.7)", :aggregate_failures do
      noor = join_household(create(:admin, name: "Noor"), of: manager)

      [ sam, noor ].each do |member|
        switch_to(member)
        post household_invitation_path
        expect(response).to have_http_status(:not_found)
        expect(invitation).to be_nil
      end

      code = invitation_code_for(manager)
      [ sam, noor ].each do |member|
        switch_to(member)
        delete household_invitation_path
        expect(response).to have_http_status(:not_found)
      end
      expect(invitation.invitation_code).to eq(code)
    end

    it "shows no other household's members and no email address (AC-3.5)", :aggregate_failures do
      other = create(:user, name: "Olga")
      join_household(create(:user, name: "Pim"), of: other)
      sign_in_as(sam)

      get household_path

      expect(main.css(".c-members li").size).to eq(2)
      expect(response.body).not_to include("Olga", "Pim", *User.pluck(:email_address))
    end

    it "runs as many queries for three members as for two", :aggregate_failures do
      sign_in_as(manager)
      get household_path # warm: the first request loads the schema
      two = count_queries { get household_path }

      join_household(create(:user, name: "Noor"), of: manager)
      three = count_queries { get household_path }

      expect(main.css(".c-members li").size).to eq(3)
      expect(three).to eq(two)
    end
  end

  it "sends a visitor to sign in and changes nothing (AC-1.7)", :aggregate_failures do
    create(:household_invitation, household:)
    before = invitation.attributes

    [ -> { get household_path }, -> { post household_invitation_path }, -> { delete household_invitation_path } ].each do |request|
      request.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(invitation.attributes).to eq(before)
  end
end
