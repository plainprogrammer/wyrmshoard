require "rails_helper"

# Public sign-up where the address must be confirmed (spec 175): a waiting account and no session, one answer whatever
# the address, the limits and what they count. With hosted mode off sign-up is as it was.
RSpec.describe "Sign-up with confirmation", type: :request do
  include ActiveJob::TestHelper

  let(:password) { AuthenticationHelpers::PASSWORD }
  let(:refusal) { "Too many attempts. Try again later." }
  let(:closed) { "Sign-up is closed on this instance. Ask the person who runs it for an account." }

  def open_sign_up
    create(:admin, email_address: "admin@example.test")
    InstanceSetting.current.update!(sign_up_open: true)
  end

  # One sign-up. Clients are told apart by address; none here is a trusted proxy's.
  def sign_up(email = "new@example.test", from: "198.51.100.1", **changes)
    user = { name: "Ann", email_address: email, password:, password_confirmation: password }.merge(changes)
    post registration_path, params: { user: }, env: { "REMOTE_ADDR" => from }
  end

  def fresh_address = "person#{SecureRandom.hex(6)}@example.test"

  def sign_up_often(times, from: "198.51.100.1", email: nil) = times.times { sign_up(email || fresh_address, from:) }

  # The kind and the user id of each queued message job, in order.
  def queued = enqueued_jobs.select { it["job_class"] == "EmailConfirmation::DeliveryJob" }.map { it[:args].first(2) }

  def html = Nokogiri::HTML5(response.body)

  def run_time = response.headers["x-runtime"]

  def answer = [ response.status, response.location ]

  def accepted = [ 303, email_confirmation_url ]

  def rows = [ User.count, Account.count, Household.count, Session.count ]

  # What a person sees of one sign-up: its status, where it sends them and the page there.
  def seen_after(email, **changes)
    sign_up(email, **changes)
    first = answer
    follow_redirect!
    [ first, html.at_css("main").text.squish ]
  end

  # Every key a limit counted under from here on.
  def counted_keys
    keys = []
    allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment)
      .and_wrap_original { |original, key, *rest, **options| keys << key and original.call(key, *rest, **options) }
    keys
  end

  def confirmation_keys(keys) = keys.grep(/sign_up|email_confirmation_address/)

  def expect_refusal(email)
    expect(response).to have_http_status(:too_many_requests)
    expect(response.body).to include(refusal)
    expect([ html.at_css("#user_name")["value"], html.at_css("#user_email_address")["value"] ]).to eq([ "Ann", email ])
    expect(html.css("input[type=password]").map { it["value"] }).to eq([ nil, nil ])
  end

  describe "when hosted and able to send", :hosted, :password_reset do
    before { open_sign_up }

    it "makes a waiting account and signs nobody in", :aggregate_failures do
      expect { sign_up }.to change(User, :count).by(1).and change(Household, :count).by(1)

      expect(answer).to eq(accepted)
      user = User.find_by!(email_address: "new@example.test")
      expect([ user.unconfirmed?, user.admin?, user.name ]).to eq([ true, false, "Ann" ])
      expect(user.membership.household.memberships.sole.user).to eq(user)
      expect(Session.count).to eq(0)
      expect(cookies[:session_id]).to be_blank
      expect(queued).to eq([ [ "confirmation", user.id ] ])
    end

    it "answers a taken and a new address alike", :aggregate_failures do
      confirmed = create(:user, email_address: "bo@example.test")
      waiting = create(:user, :unconfirmed, name: "Cy", email_address: "cy@example.test", password: "the first password")
      new_answer = seen_after("new@example.test")
      clear_enqueued_jobs
      before = [ rows, User.order(:id).map(&:attributes) ]

      expect(seen_after("  BO@Example.TEST ")).to eq(new_answer)
      expect(seen_after("cy@example.test", name: "Mal", password: "another password", password_confirmation: "another password"))
        .to eq(new_answer)

      expect([ rows, User.order(:id).map(&:attributes) ]).to eq(before)
      expect(waiting.reload.authenticate("the first password")).to be_truthy
      expect(queued).to eq([ [ "registered", confirmed.id ], [ "confirmation", waiting.id ] ])
    end

    it "answers a refused writing as a malformed address", :aggregate_failures do
      taken = "x<bo@example.test>"
      create(:user).update_column(:email_address, taken) # stored before only plain writings were taken
      keys = counted_keys
      before = rows

      [ taken, "x<ann@example.test>", "<ann@example.test>", "ann(1)@example.test", '"ann"@example.test',
        "ann@example.test,", "=?utf-8?q?ann?=@example.test" ].each do |address|
        sign_up(address)

        expect(response).to have_http_status(:unprocessable_content), address
        expect(html.at_css("#email_address-error")&.text&.squish).to include("Email must look like name@example.com"), address
      end
      expect([ rows, queued, confirmation_keys(keys) ]).to eq([ before, [], [] ])
    end

    it "says the same of the fields whether or not the address is used", :aggregate_failures do
      create(:user, email_address: "bo@example.test")
      before = rows
      errors = lambda do |email, changes|
        sign_up(email, **changes)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).not_to include("already used")
        html.css(".c-field__error").map { it.text.squish }
      end

      [ { name: "" }, { password: "short", password_confirmation: "short" }, { password_confirmation: "other" } ].each do |changes|
        messages = errors.call("new@example.test", changes)
        expect(messages).not_to be_empty
        expect(errors.call("bo@example.test", changes)).to eq(messages)
      end
      expect(errors.call("bo@example.test,cy@example.test", {})).to eq([ "Email must look like name@example.com" ])
      expect([ rows, queued ]).to eq([ before, [] ])
    end

    it "counts nothing for a field error", :aggregate_failures do
      11.times { sign_up("new@example.test", password: "short", password_confirmation: "short") }
      expect(response).to have_http_status(:unprocessable_content)

      10.times { sign_up(fresh_address) }
      expect(answer).to eq(accepted)
      sign_up("new@example.test", password: "short", password_confirmation: "short") # over the limit too
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "is closed when sign-up is closed, also for a taken address", :aggregate_failures do
      InstanceSetting.current.update!(sign_up_open: false)
      before = rows

      [ "new@example.test", "admin@example.test" ].each do |email|
        sign_up(email)

        expect(response).to have_http_status(:unprocessable_content)
        expect(html.at_css("main").text.squish).to include(closed)
        expect(html.at_css("main form")).to be_nil
      end
      expect([ rows, queued ]).to eq([ before, [] ])
    end

    # The check inside the write decides, past the one the request made first.
    # A form's own encoding sends everything as text, so a number and a boolean are sent as JSON, and a file as one.
    def sign_up_with_password(value)
      user = { name: "Ann", email_address: "new@example.test", password: value, password_confirmation: value }
      return post registration_path, params: { user: } if value.respond_to?(:original_filename)

      post registration_path, params: { user: }.to_json,
        headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "text/html" }
    end

    it "counts a field that isn't text as blank", :aggregate_failures do
      keys = counted_keys
      before = rows
      file = Rack::Test::UploadedFile.new(StringIO.new("x" * 20), "text/plain", original_filename: "p.txt")

      [ 123_456_789_012, true, file ].each do |value|
        sign_up_with_password(value)

        expect(response).to have_http_status(:unprocessable_content), value.class.name
        expect(response.body).to include("Password can&#39;t be blank"), value.class.name
        expect(run_time).to eq("0"), value.class.name
      end
      expect([ rows, queued, confirmation_keys(keys) ]).to eq([ before, [], [] ])
    end

    it "is closed to a send overtaken by sign-up being closed", :aggregate_failures do
      allow(Registration).to receive(:new).and_wrap_original do |build, *args|
        build.call(*args).tap { User.uncached(dirties: false) { InstanceSetting.current.update!(sign_up_open: false) } }
      end

      [ "new@example.test", "admin@example.test" ].each do |email|
        InstanceSetting.current.update!(sign_up_open: true)

        expect { sign_up(email) }.not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Sign-up is closed on this instance.")
      end
      expect(queued).to be_empty
    end

    it "limits a client to 10 sign-ups in an hour", :aggregate_failures do
      freeze_time
      sign_up_often(10)
      expect(answer).to eq(accepted)
      before = rows

      sign_up("next@example.test")

      expect_refusal("next@example.test")
      expect([ rows, queued.size ]).to eq([ before, 10 ])

      sign_up(from: "198.51.100.2")
      expect(answer).to eq(accepted)
    end

    it "limits a client to 20 sign-ups in 24 hours", :aggregate_failures do
      freeze_time
      sign_up_often(10)
      travel 61.minutes
      sign_up_often(10)
      expect(answer).to eq(accepted)
      travel 61.minutes

      sign_up("next@example.test")

      expect_refusal("next@example.test")
      expect(queued.size).to eq(20)

      travel 22.hours
      sign_up("next@example.test")
      expect(answer).to eq(accepted)
    end

    it "limits the instance to 200 sign-ups in an hour", :aggregate_failures do
      freeze_time
      (1..20).each { sign_up_often(10, from: "198.18.0.#{it}") }
      expect(answer).to eq(accepted)
      before = rows

      sign_up("next@example.test", from: "198.18.1.1")

      expect_refusal("next@example.test")
      expect([ rows, queued.size ]).to eq([ before, 200 ])
    end

    it "counts a sign-up for a taken or exhausted address against the client", :aggregate_failures do
      freeze_time
      admin = User.sole
      before = rows

      10.times do
        sign_up("admin@example.test")
        expect(answer).to eq(accepted) # over the address limit too: the same answer
      end
      expect([ rows, queued ]).to eq([ before, [ [ "registered", admin.id ] ] * 3 ])

      sign_up("next@example.test")
      expect(response).to have_http_status(:too_many_requests)
    end

    it "makes nothing for an unused address over its limit", :aggregate_failures do
      3.times { post email_confirmation_path, params: { email_address: "new@example.test" } }
      clear_enqueued_jobs
      before = rows

      sign_up("New+tag@example.test")

      expect(answer).to eq(accepted)
      expect([ rows, queued ]).to eq([ before, [] ])
    end

    it "counts a sign-up for a taken address against the instance", :aggregate_failures do
      freeze_time
      (1..20).each { sign_up_often(10, from: "198.18.0.#{it}", email: "admin@example.test") }
      expect(answer).to eq(accepted)

      sign_up("next@example.test", from: "198.18.1.1")

      expect(response).to have_http_status(:too_many_requests)
    end

    it "counts IPv6 sign-ups of one /64 as one client", :aggregate_failures do
      10.times { sign_up(fresh_address, from: "2001:db8:1:2::#{it + 1}") }

      sign_up("next@example.test", from: "2001:db8:1:2:ffff:ffff:ffff:ffff")
      expect(response).to have_http_status(:too_many_requests)

      sign_up("next@example.test", from: "2001:db8:1:3::1")
      expect(answer).to eq(accepted)
    end

    it "counts sign-ups apart from \"Send again\"", :aggregate_failures do
      11.times { post email_confirmation_path, params: { email_address: fresh_address } }
      expect(response).to have_http_status(:too_many_requests)

      sign_up
      expect(answer).to eq(accepted)
    end

    # The cap on every sign-up form stays first: what it refuses counts against none of the limits after it.
    it "keeps the cap per client first", :aggregate_failures do
      freeze_time
      60.times { sign_up(password: "short") }
      keys = counted_keys

      sign_up

      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("Too many attempts. Try again in a few minutes.")
      expect(confirmation_keys(keys)).to be_empty
    end

    it "states no run time", :aggregate_failures do
      sign_up
      expect(run_time).to eq("0")

      sign_up(password: "short")
      expect(response).to have_http_status(:unprocessable_content)
      expect(run_time).to eq("0")

      post registration_path, params: { user: "Ann" }
      expect(response).to have_http_status(:bad_request)
      expect(run_time).to eq("0")

      sign_up_often(10)
      expect(response).to have_http_status(:too_many_requests)
      expect(run_time).to eq("0")

      # Elsewhere the header states the time, so the zeros above are sign-up's doing.
      get new_registration_path
      expect(run_time).to match(/\A\d+\.\d+\z/)
    end

    it "states no run time for a refused forgery token, which makes nothing", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true

      expect { sign_up }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(run_time).to eq("0")
      expect(queued).to be_empty
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
  end

  describe "when hosted and unable to send", :hosted do
    before { open_sign_up }

    it "is closed", :aggregate_failures do
      before = rows

      get new_registration_path
      expect(html.at_css("main").text.squish).to include(closed)
      expect(html.at_css("main form")).to be_nil

      sign_up
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("main").text.squish).to include(closed)
      expect([ rows, queued ]).to eq([ before, [] ])
    end
  end

  describe "the first account when hosted", :hosted do
    def expect_first_account_signed_in
      sign_up

      expect(response).to redirect_to(collection_path)
      expect([ User.sole.admin?, User.sole.unconfirmed?, Session.count ]).to eq([ true, false, 1 ])
      expect(queued).to be_empty
    end

    it "is confirmed and signed in without mail", :aggregate_failures do
      expect_first_account_signed_in
    end

    it "is confirmed and signed in with mail", :aggregate_failures, :password_reset do
      expect_first_account_signed_in
    end
  end

  describe "with hosted mode off", :password_reset do
    before { open_sign_up }

    it "signs up and in as before", :aggregate_failures do
      sign_up
      expect(response).to redirect_to(collection_path)
      expect([ User.last.unconfirmed?, Session.count, queued ]).to eq([ false, 1, [] ])

      delete session_path
      sign_up
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email is already used")
    end

    it "counts nothing of confirmation's", :aggregate_failures do
      keys = counted_keys

      sign_up

      expect(keys).not_to be_empty # the cap counted, so the spy sees
      expect(confirmation_keys(keys)).to be_empty
    end

    it "leaves the run time as Rails states it, on a refused forgery token too", :aggregate_failures do
      sign_up(password: "short")
      expect(run_time).to match(/\A\d+\.\d+\z/)

      ActionController::Base.allow_forgery_protection = true
      sign_up
      expect(response).to have_http_status(:unprocessable_content)
      expect(run_time).not_to eq("0")
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
  end
end
