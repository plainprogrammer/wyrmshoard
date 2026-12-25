require "rails_helper"

# Spec 120 decisions 7 to 10: the two steps of joining a household, entering a code and confirming it.
RSpec.describe "Joining a household", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }
  let!(:code) { invitation_code_for(ada) }

  def not_alone = "Nothing was changed. You're already in a household with other members."
  def invalid = "That code isn't valid. Ask for a new one."
  def too_many = "Too many attempts. Try again in a few minutes."
  def well_formed_unknown = code == "00000000" ? "1111-1111" : "0000-0000"
  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def status_line = html.at("#status").text.squish
  def field_error = main.at("#invitation_code-error")&.text&.squish
  def confirm(entered, **params) = post(household_join_confirmation_path, params: { invitation_code: entered, **params })
  def join(entered, **params) = post(household_membership_path, params: { invitation_code: entered, **params })
  def rows = [ User, Account, Membership, Household, Household::Invitation ].map { |model| model.order(:id).map(&:attributes) }

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  describe "asking first" do
    before do
      join_household(create(:user, name: "Noor"), of: ada) # uses up the code made above
      sign_in_as(sam)
    end

    let(:fresh) { invitation_code_for(ada) }

    it "asks before joining and writes nothing (AC-2.1)", :aggregate_failures do
      entered = "#{fresh.first(4)} #{fresh.last(4)}".downcase
      before = rows

      confirm(entered)

      expect(response).to have_http_status(:ok)
      expect(html.at("title").text).to eq("Join household · Wyrm's Hoard")
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("Join Ada's household?")
      expect(main.text.squish).to eq("Join Ada's household? Your collection comes with you and stays private. " \
        "You will see and change the household collection with its members. Join household Cancel")
      form = main.at("form[action='#{household_membership_path}']")
      expect(form.at("input[type=hidden][name=invitation_code]")["value"]).to eq(entered)
      expect(form.at("button.c-btn.c-btn--primary").text).to eq("Join household")
      expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Cancel")
      expect(html.at(".c-appbar--detail a.c-appbar__back")["href"]).to eq(household_path)
      expect(response.body).not_to include("Noor", ada.email_address)
      expect(rows).to eq(before)
    end

    it "is not stored, by the browser or by Turbo", :aggregate_failures do
      confirm(fresh)

      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(html.at("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
    end
  end

  describe "a person who is alone" do
    before { sign_in_as(sam) }

    it "joins and says so (AC-2.2)", :aggregate_failures do
      join(code)

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq("You joined Ada's household.")
      expect(main.at("h1").text).to eq("Ada's household")
      expect(main.css(".c-members__name").map { it.text.squish }).to eq([ "Ada", "Sam (you)" ])
      expect(Membership.find_by!(user: sam).role).to eq("member")
    end

    %w[blank unknown expired withdrawn used].each do |kind|
      it "answers a code that is #{kind} alike at both steps (AC-2.5)", :aggregate_failures do
        bad = bad_code(kind)
        before = rows

        [ -> { confirm(bad) }, -> { join(bad) } ].each do |step|
          step.call
          expect(response).to have_http_status(:unprocessable_content)
          expect(field_error).to eq(invalid)
          expect(main.at("input#invitation_code").to_h).to include("value" => bad, "aria-describedby" => "invitation_code-error")
          expect(main.at(".c-field--invalid")).to be_present
          expect(response.headers["Cache-Control"]).to include("no-store")
        end
        expect(rows).to eq(before)
      end
    end

    def bad_code(kind)
      return "" if kind == "blank"
      return well_formed_unknown if kind == "unknown"

      olga = create(:user, name: "Olga")
      invitation = Household::Invitation.create_or_keep!(olga.membership.household)
      case kind
      when "expired" then invitation.update!(expires_at: 1.second.ago)
      when "withdrawn" then invitation.destroy!
      when "used" then join_household(create(:user, name: "Pim"), of: olga)
      end
      invitation.invitation_code
    end

    it "answers a code withdrawn between the steps (AC-2.5)", :aggregate_failures do
      confirm(code)
      expect(response).to have_http_status(:ok)
      ada.membership.household.invitation.destroy!
      before = rows

      join(code)

      expect(response).to have_http_status(:unprocessable_content)
      expect(field_error).to eq(invalid)
      expect(rows).to eq(before)
    end

    it "answers your own household's code and keeps it (AC-2.6)", :aggregate_failures do
      own = invitation_code_for(sam)
      before = rows

      [ -> { confirm(own) }, -> { join(own) } ].each do |step|
        step.call
        expect(response).to have_http_status(:unprocessable_content)
        expect(field_error).to eq("That code is for your own household.")
      end
      expect(Household::Invitation.find_live(own)).to be_present
      expect(rows).to eq(before)
    end

    it "answers a resent join with the alert and changes nothing", :aggregate_failures do
      join(code)
      follow_redirect!
      before = rows

      join(code)

      expect(response).to redirect_to(household_path).and have_http_status(:see_other)
      follow_redirect!
      expect(status_line).to eq(not_alone)
      expect(rows).to eq(before)
    end

    it "ignores a role, household or user in the request (AC-2.12)", :aggregate_failures do
      olga = create(:user, name: "Olga")
      sneaky = { role: "manager", household_id: olga.membership.household_id, user_id: olga.id,
        membership: { role: "manager", household_id: olga.membership.household_id, user_id: olga.id } }
      olgas = olga.membership.attributes

      confirm(code, **sneaky)
      expect(main.at("h1").text).to eq("Join Ada's household?")
      join(code, **sneaky)

      expect(Membership.find_by!(user: sam).attributes.values_at("role", "household_id")).to eq([ "member", ada.membership.household_id ])
      expect(olga.membership.reload.attributes).to eq(olgas)
    end
  end

  describe "a person in a household with others" do
    { "a manager" => ->(spec) { spec.join_household(spec.create(:user, name: "Noor"), of: spec.sam) },
      "a plain member" => ->(spec) { spec.join_household(spec.sam, of: spec.create(:user, name: "Olga")) } }.each do |who, arrange|
      it "refuses #{who} at both steps, whatever they type (AC-2.7)", :aggregate_failures do
        arrange.call(self)
        own = invitation_code_for(sam)
        sign_in_as(sam)
        before = rows

        [ code, "", "nonsense", own ].each do |entered|
          [ -> { confirm(entered) }, -> { join(entered) } ].each do |step|
            step.call
            expect(response).to redirect_to(household_path).and have_http_status(:see_other)
            follow_redirect!
            expect(status_line).to eq(not_alone)
          end
        end
        expect(rows).to eq(before)
      end
    end
  end

  # Spec 123 decision 11, AC-6.2: a household collection that holds something is never thrown away by a join.
  describe "a person alone whose household collection holds something" do
    # Sam's household is back to Sam alone, with a household collection.
    let(:shared) do
      join_household(other = create(:user), of: sam)
      other.destroy!
      household_collection_of(sam)
    end

    def fill
      create(:lot, account: shared, quantity: 312)
      create(:deck, account: shared, name: "Goblins")
      create(:deck, account: shared, name: "Elves")
      create(:location, account: shared)
      create(:wish, account: shared, quantity: 4)
    end

    def expect_the_refusal(sentence)
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at("title").text).to eq("The household collection isn't empty · Wyrm's Hoard")
      expect(main.at("section.c-confirm h1.c-pagehead__title").text).to eq("The household collection isn't empty")
      expect(main.css("section.c-confirm p").map { it.text.squish }).to eq([ sentence ])
      expect(main.css(".c-form__actions button, .c-form__actions a").map { it.text.squish }).to eq([ "Show the household collection", "Back" ])
      form = main.at("form[action='#{working_collection_path}']")
      expect([ form["method"], form.at("input[type=hidden][name=kind]")["value"] ]).to eq(%w[post shared])
      expect(form.at("button.c-btn.c-btn--primary")).to be_present
      expect(main.at("a.c-btn.c-btn--secondary[href='#{household_path}']").text).to eq("Back")
    end

    before do
      fill
      sign_in_as(sam)
    end

    it "lists what it holds at both steps and neither uses the code nor writes", :aggregate_failures do
      before = rows + [ Lot.count, Deck.count, Location.count, Wish.count ]

      [ -> { confirm(code) }, -> { join(code) }, -> { confirm(well_formed_unknown) } ].each do |step|
        step.call
        expect_the_refusal("It still holds 312 copies, 2 decks, 1 place and 1 wish. Move or remove them before you join another household.")
      end
      expect(rows + [ Lot.count, Deck.count, Location.count, Wish.count ]).to eq(before)
      expect(Household::Invitation.find_live(code)).to be_present
    end

    it "lists only what it holds", :aggregate_failures do
      [ Lot, Wish ].each { it.where(account: shared).delete_all }
      shared.decks.first.location.destroy!
      shared.locations.places.destroy_all

      join(code)

      expect_the_refusal("It still holds 1 deck. Move or remove them before you join another household.")
    end

    it "joins names with a comma and \"and\", with the thousands separated", :aggregate_failures do
      shared.decks.each { it.location.destroy! }
      create(:lot, account: shared, quantity: 892)

      join(code)

      expect_the_refusal("It still holds 1,204 copies, 1 place and 1 wish. Move or remove them before you join another household.")
    end
  end

  describe "trying many codes" do
    def statements_naming_the_code_column(&)
      seen = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { seen << payload[:sql] if payload[:sql].include?("invitation_code") && !payload[:sql].start_with?("INSERT") },
        "sql.active_record", &)
      seen
    end

    def ten_attempts
      5.times do
        [ -> { confirm(well_formed_unknown) }, -> { join(well_formed_unknown) } ].each do |step|
          step.call
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    it "refuses the eleventh attempt of a user across both steps, and reads again after three minutes (AC-2.10)", :aggregate_failures do
      freeze_time
      sign_in_as(sam)
      expect(statements_naming_the_code_column { ten_attempts }).not_to be_empty
      before = rows

      [ -> { confirm(code) }, -> { join(code) } ].each do |step|
        expect(statements_naming_the_code_column { step.call }).to be_empty
        expect(response).to have_http_status(:too_many_requests)
        expect(status_line).to eq(too_many)
        expect(main.at("h1").text).to eq("Household")
        expect(response.headers["Cache-Control"]).to include("no-store")
      end
      expect(rows).to eq(before)

      travel 3.minutes + 1.second
      confirm(code)
      expect(response).to have_http_status(:ok)
    end

    it "refuses the thirty-first attempt from one address (AC-2.10)", :aggregate_failures do
      *three, fourth = create_list(:user, 4)
      three.each do |user|
        switch_to(user)
        ten_attempts
      end

      switch_to(fourth)
      expect(statements_naming_the_code_column { confirm(code) }).to be_empty
      expect(response).to have_http_status(:too_many_requests)
      expect(status_line).to eq(too_many)

      post household_join_confirmation_path, params: { invitation_code: code }, env: { "REMOTE_ADDR" => "10.1.2.3" }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "what leaves the request" do
    def captured_log
      io = StringIO.new
      sink = ActiveSupport::Logger.new(io, level: :debug)
      Rails.logger.broadcast_to(sink)
      yield
      io.string
    ensure
      Rails.logger.stop_broadcasting_to(sink)
    end

    it "keeps the code out of the request log (AC-2.11)", :aggregate_failures do
      sign_in_as(sam)
      entered = "#{code.first(4)}-#{code.last(4)}".downcase

      log = captured_log do
        confirm(entered)
        join(entered)
      end

      expect(response).to redirect_to(household_path)
      expect(log).to include("Households::JoinConfirmationsController", "Households::MembershipsController", "household_invitations", "[FILTERED]")
      expect(log.upcase).not_to include(code, entered.upcase)
    end

    it "sends no email, at once or queued (AC-2.14)", :aggregate_failures do
      sign_in_as(ada)
      delete household_invitation_path
      post household_invitation_path
      fresh = invitation_code_for(ada)
      switch_to(sam)
      confirm(fresh)
      join(fresh)

      expect(ActionMailer::Base.deliveries).to be_empty
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs).to be_empty
    end
  end

  it "still gives the inviting household 404 for the joiner's records (AC-2.3)", :aggregate_failures do
    account = sam.account
    paths = [ edit_lot_path(create(:lot, account:)), edit_location_path(create(:location, account:)),
      deck_path(create(:deck, account:)), edit_wish_path(create(:wish, account:)) ]
    sign_in_as(sam)
    paths.each do |path|
      get path
      expect(response).to have_http_status(:ok), "the joiner's own #{path} answered #{response.status}"
    end
    join(code)
    expect(response).to redirect_to(household_path)

    switch_to(ada)

    paths.each do |path|
      get path
      expect(response).to have_http_status(:not_found), "#{path} answered #{response.status}"
    end
  end

  # Back and reload ask for the confirmation's address with a GET: there is no code to show then.
  it "answers the confirmation's address, asked for again, with the household page", :aggregate_failures do
    sign_in_as(sam)

    get household_join_confirmation_path

    expect(response).to redirect_to(household_path)
  end

  it "sends a visitor to sign in and changes nothing", :aggregate_failures do
    sam
    before = rows

    [ -> { confirm(code) }, -> { join(code) } ].each do |step|
      step.call
      expect(response).to redirect_to(new_session_path)
    end
    expect(rows).to eq(before)
  end
end
