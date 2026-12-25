require "rails_helper"

# Setting a new password with a reset link (spec 126 Story 2): the page, its answers and its limit.
RSpec.describe "Password resets", type: :request do
  let!(:user) { create(:user, email_address: "ann@example.test") }
  let(:token) { user.generate_token_for(:password_reset) }
  let(:new_password) { "a brand new passphrase" }
  let(:dead) { "That link has expired or has already been used." }

  def submit(entered = token, password: new_password, confirmation: password, from: "198.51.100.1")
    patch password_reset_path, params: { token: entered, password:, password_confirmation: confirmation },
      env: { "REMOTE_ADDR" => from }
  end

  def signs_in?(password, as: user) = User.authenticate_by(email_address: as.email_address, password:).present?

  def unchanged? = signs_in?(AuthenticationHelpers::PASSWORD)

  def html = Nokogiri::HTML5(response.body)

  def token_field = html.at_css("input#token")["value"].to_s

  def answer = [ response.status, response.location, flash[:notice] ]

  def changed = [ 303, new_session_url, "Your password is changed. Sign in with the new one." ]

  describe "with the feature on", :password_reset do
    describe "the page" do
      before { get edit_password_reset_path }

      it "asks for the link and the password twice", :aggregate_failures do
        expect(response).to have_http_status(:ok)
        expect(html.at_css("h1").text).to eq("Set a new password")
        expect(html.at_css("main.c-auth > p").text).to eq("This signs you out on every device.")
        expect(html.css("form.c-form .c-field__label").map(&:text)).to eq([ "Reset link", "Password", "Confirm password" ])
        expect(html.css("form.c-form .c-field__hint").map(&:text))
          .to eq([ "Paste the whole link from the email.", "At least 12 characters." ])
        expect(html.at_css("form.c-form input[type=submit]")["value"]).to eq("Set new password")
      end

      it "marks the fields up for a pasted token and a new password", :aggregate_failures do
        link = html.at_css("input#token")
        expect(link.to_h).to include("name" => "token", "type" => "text", "autocomplete" => "off",
          "autocapitalize" => "none", "spellcheck" => "false")
        expect(html.css("[hidden] input#token, input#token[hidden]")).to be_empty
        expect(html.css("input[type=password]").map { [ it["name"], it["autocomplete"] ] })
          .to eq([ [ "password", "new-password" ], [ "password_confirmation", "new-password" ] ])
      end
    end

    it "signs out the browser and answers at sign-in", :aggregate_failures do
      user.sessions.create!
      sign_in_as(user)

      submit

      expect(answer).to eq(changed)
      expect(Session.where(user_id: user.id)).to be_empty
      expect([ unchanged?, signs_in?(new_password) ]).to eq([ false, true ])
      expect(cookies[:session_id]).to be_blank
      get collection_path
      expect(response).to redirect_to(new_session_path)
    end

    it "signs nobody in", :aggregate_failures do
      submit

      expect(answer).to eq(changed)
      expect(cookies[:session_id]).to be_blank
      expect(Session.count).to eq(0)
    end

    it "takes a whole pasted link", :aggregate_failures do
      encoded = URI.encode_uri_component(token).gsub("-", "%2D")

      submit("  <https://hoard.example.org/password_reset/edit#token=#{encoded}>  ")

      expect(answer).to eq(changed)
      expect(signs_in?(new_password)).to be(true)
    end

    it "answers 422 with the field's message and keeps the token", :aggregate_failures do
      submit("<#{token}>", password: "too short", confirmation: "different")

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.css(".c-field--invalid > label.c-field__label").map(&:text)).to eq([ "Password", "Confirm password" ])
      expect(html.at_css("#password-error").text).to eq("Password must be at least 12 characters")
      expect(html.at_css("#password_confirmation-error").text).to eq("Password confirmation doesn't match Password")
      expect(html.at_css("input#password")["aria-describedby"]).to eq("password-error")
      expect(html.css(".field_with_errors, input[type=password][value]")).to be_empty
      expect([ token_field, unchanged? ]).to eq([ token, true ])
      submit(token_field)
      expect(answer).to eq(changed)
    end

    it "answers a dead link with a way to ask again", :aggregate_failures do
      expired = token
      travel PasswordReset::LIFETIME + 1.second

      submit(expired)

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#status").text.strip).to eq(dead)
      again = html.at_css("main.c-auth > p > a[href='#{new_password_reset_path}']")
      expect([ again.text, again["class"] ]).to eq([ "Ask for a new link", "c-btn c-btn--secondary" ])
      expect([ token_field, unchanged? ]).to eq([ "", true ])
    end

    it "signs out a browser signed in as someone else and leaves their password and other sessions", :aggregate_failures do
      other = create(:user)
      elsewhere = other.sessions.create!
      sign_in_as(other)

      submit

      expect(answer).to eq(changed)
      expect(cookies[:session_id]).to be_blank
      expect(other.sessions.ids).to eq([ elsewhere.id ])
      expect(signs_in?(AuthenticationHelpers::PASSWORD, as: other)).to be(true)
      expect(signs_in?(new_password)).to be(true)
    end

    it "changes nothing on a GET", :aggregate_failures do
      sign_in_as(user)

      get edit_password_reset_path(token:, password: new_password, password_confirmation: new_password)

      expect(response).to have_http_status(:ok)
      expect(token_field).to eq("")
      expect([ unchanged?, user.sessions.count ]).to eq([ true, 1 ])
    end

    it "reads a token or password that is no string as blank", :aggregate_failures do
      [ [ token ], { "a" => token }, nil ].each do |value|
        submit(value)
        expect(html.at_css("#status").text.strip).to eq(dead), value.inspect
      end

      submit(password: [ new_password ], confirmation: [ new_password ])
      expect(html.at_css("#password-error").text).to eq("Password must be at least 12 characters")

      patch password_reset_path
      expect(response).to have_http_status(:unprocessable_content)
      expect(unchanged?).to be(true)
    end

    describe "the limit on setting a password" do
      let(:refusal) { "Too many attempts. Try again in a few minutes." }

      before do
        freeze_time
        10.times { submit(password: "too short") }
      end

      it "refuses the eleventh submission of one token in 3 minutes, a live one included", :aggregate_failures do
        expect(response).to have_http_status(:unprocessable_content)

        submit("<https://hoard.example.org/password_reset/edit#token=#{token}>") # the same token, pasted as a link

        expect(response).to have_http_status(:too_many_requests)
        expect(html.at_css("#status").text.strip).to eq(refusal)
        expect(html.css("input[type=password][value]")).to be_empty
        expect([ token_field, unchanged? ]).to eq([ token, true ])
        travel 4.minutes
        submit
        expect(answer).to eq(changed)
      end

      it "does not refuse the same client with another token, or another client with this one", :aggregate_failures do
        other = create(:user)

        submit(other.generate_token_for(:password_reset))
        expect(answer).to eq(changed)

        submit(from: "198.51.100.2")
        expect(answer).to eq(changed)
      end
    end

    it "counts an IPv6 /64 as one client", :aggregate_failures do
      10.times { submit(password: "too short", from: "2001:db8:1:2::#{it + 1}") }

      submit(from: "2001:db8:1:2:ffff:ffff:ffff:ffff")
      expect(response).to have_http_status(:too_many_requests)

      submit(from: "2001:db8:1:3::1")
      expect(answer).to eq(changed)
    end

    # FR-2: the cache is a database, so a limit's key holds no token.
    it "counts a submission under no readable token", :aggregate_failures do
      keys = []
      allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment)
        .and_wrap_original { |original, key, *rest, **options| keys << key and original.call(key, *rest, **options) }

      submit

      expect(keys.grep(/change_burst/).size).to eq(1)
      expect(keys.select { it.include?(token) || it.include?(token.first(20)) }).to be_empty
    end

    it "refuses a submission without the forgery token", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true

      submit
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.headers["x-runtime"]).to eq("0") # AC-4.10
      expect(unchanged?).to be(true)

      get edit_password_reset_path
      patch password_reset_path, params: { token:, password: new_password, password_confirmation: new_password,
        authenticity_token: html.at_css("input[name=authenticity_token]")["value"] }
      expect(answer).to eq(changed)
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "is not stored, keeps no snapshot and loads nothing from elsewhere", :aggregate_failures do
      pages = [ -> { get edit_password_reset_path }, -> { submit(password: "too short") }, -> { submit("no such link") },
        -> { 9.times { submit(password: "too short") } and submit } ]

      pages.each do |page|
        page.call

        expect(html.at_css("h1").text).to eq("Set a new password")
        expect(response.headers["cache-control"]).to include("no-store")
        expect(html.at_css("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
        loaded = html.css("script[src], img[src], link[href]").map { it["src"] || it["href"] } +
          JSON.parse(html.at_css("script[type=importmap]").text).fetch("imports").values
        expect(loaded).not_to be_empty
        expect(loaded).to all(match(%r{\A/(?!/)}))
      end
    end

    it "states no run time", :aggregate_failures do
      run_time = -> { response.headers["x-runtime"] }

      get edit_password_reset_path
      expect(run_time.call).to eq("0")

      11.times do
        submit(password: "too short")
        expect(run_time.call).to eq("0")
      end
      expect(response).to have_http_status(:too_many_requests)

      submit(from: "198.51.100.2")
      expect([ answer, run_time.call ]).to eq([ changed, "0" ])
    end

    # Password reset reads and writes no collection, so the drawn-for rule (spec 123 decision 7) must not reach it.
    describe "from a browser signed in to a household member who switched collections after the page was drawn" do
      it "changes the password, and draws no kind on the page", :aggregate_failures do
        sam = join_household(create(:user, name: "Sam"), of: user)
        sign_in_as(sam)
        get edit_password_reset_path
        expect(html.css("main input[name=kind]")).to be_empty

        use_household_collection(sam)
        patch password_reset_path, params: { token:, password: new_password, password_confirmation: new_password, kind: "personal" }

        expect(answer).to eq(changed)
        expect(signs_in?(new_password)).to be(true)
      end
    end
  end

  describe "with the feature off" do
    it "answers 404 on every route with the feature off, a live token included", :aggregate_failures do
      [ -> { get new_password_reset_path }, -> { post password_reset_path, params: { email_address: user.email_address } },
        -> { get edit_password_reset_path }, -> { submit } ].each do |ask|
        ask.call

        expect(response).to have_http_status(:not_found)
        expect(response.headers["x-runtime"]).to eq("0")
      end
      expect(unchanged?).to be(true)
    end
  end
end
