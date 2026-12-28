require "rails_helper"

# The confirm page (spec 175 decision 4): what it shows, that only the right password with a live link confirms and signs
# in, and its limit.
RSpec.describe "Confirming an address", type: :request do
  let!(:waiting) { create(:user, :unconfirmed, email_address: "ann@example.test") }
  let(:token) { token_of(waiting) }
  let(:incorrect) { "Password is incorrect." }
  let(:dead) { "That link has expired or has already been used." }
  let(:refusal) { "Too many attempts. Try again in a few minutes." }

  def token_of(user) = user.generate_token_for(:email_confirmation)

  def link_of(sent) = "https://hoard.example.org/email_confirmation/edit#token=#{sent}"

  # One submission of the page. Clients are told apart by address; none here is a trusted proxy's.
  def confirm(sent = token, with: AuthenticationHelpers::PASSWORD, from: "198.51.100.1")
    patch email_confirmation_path, params: { token: sent, password: with }, env: { "REMOTE_ADDR" => from }
  end

  def html = Nokogiri::HTML5(response.body)

  def run_time = response.headers["x-runtime"]

  def token_field = html.at_css("input#token")["value"]

  def signed_in_users = Session.all.map(&:user)

  def link(text) = html.css("main a").find { it.text == text }&.[]("href")

  def expect_still_waiting
    expect(waiting.reload).to be_unconfirmed
    expect(cookies[:session_id]).to be_blank
    expect(Session.count).to eq(0)
  end

  def expect_dead_page(name)
    expect(response).to have_http_status(:unprocessable_content), name
    expect(html.at_css("#status").text).to include(dead), name
    expect([ link("Sign in"), link("Send it again") ]).to eq([ new_session_path, email_confirmation_path ]), name
    expect(link("Forgot your password?")).to be_nil, name
  end

  # Submits, with the right password, what the block makes of a new waiting user's live token.
  def expect_dead(name)
    travel_back
    user = create(:user, :unconfirmed)
    sent = yield(user, token_of(user))
    before = User.find_by(id: user.id)&.attributes

    confirm(sent)

    expect_dead_page(name)
    expect([ User.find_by(id: user.id)&.attributes, Session.count, cookies[:session_id].presence ]).to eq([ before, 0, nil ]), name
  end

  def expect_confirm_form
    expect(response).to have_http_status(:ok)
    main = html.at_css("main.c-auth")
    expect(main.at_css("h1.c-pagehead__title").text).to eq("Confirm your email")
    expect(main.css("> p").map { it.text.squish }).to eq([ "Enter the password you signed up with." ])
    expect(main.css("label.c-field__label").map(&:text)).to eq([ "Confirmation link", "Password" ])
    expect(main.at_css(".c-field__hint").text).to eq("Paste the whole link from the email.")
    expect(main.at_css("input[type=submit]")["value"]).to eq("Confirm email")
    expect_form_fields(main)
  end

  def expect_form_fields(main)
    expect(main.at_css("form")["action"]).to eq(email_confirmation_path)
    expect(main.at_css("form input[name=_method]")["value"]).to eq("patch")
    expect([ token_field.to_s, main.at_css("input#password")["value"] ]).to eq([ "", nil ])
    expect(main.at_css("input#password")["autocomplete"]).to eq("current-password")
    wrapper = main.at_css("[data-controller=reset-link]")
    expect([ wrapper["data-reset-link-target"], wrapper["data-action"], wrapper["hidden"] ])
      .to eq([ "field", "hashchange@window->reset-link#retake", nil ])
    expect(wrapper.at_css("input#token")["data-reset-link-target"]).to eq("input")
  end

  describe "when hosted and able to send", :hosted, :password_reset do
    it "asks for the password and changes nothing", :aggregate_failures do
      before = waiting.reload.attributes

      get edit_email_confirmation_path

      expect_confirm_form
      expect(response.headers["cache-control"]).to include("no-store")
      expect(html.at_css("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
      expect(html.at_css("head meta[name=turbo-refresh-method]")["content"]).to eq("replace")
      expect([ waiting.reload.attributes, Session.count ]).to eq([ before, 0 ])

      sign_in_as(create(:user))
      get edit_email_confirmation_path
      expect_confirm_form
    end

    it "confirms, signs in and says so", :aggregate_failures do
      get wishes_path # signed out, so the page is remembered for a later sign-in

      confirm

      expect([ response.status, response.location ]).to eq([ 303, collection_url ])
      expect(flash[:notice]).to eq("Your email is confirmed.")
      expect(waiting.reload).not_to be_unconfirmed
      expect(signed_in_users).to eq([ waiting ])
      expect(cookies[:session_id]).to be_present
      get collection_path
      expect(response).to have_http_status(:ok)

      # What was remembered is dropped: the next sign-in lands in the collection.
      delete session_path
      sign_in_as(waiting)
      expect(response).to redirect_to(collection_path)
    end

    it "ends the session the browser had", :aggregate_failures do
      other = sign_in_as(create(:user))

      confirm

      expect(response).to redirect_to(collection_path)
      expect(signed_in_users).to eq([ waiting ])
      expect(other.sessions).to be_empty
    end

    it "refuses a wrong password, keeping the link", :aggregate_failures do
      confirm(with: "not the password")

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#status").text).to include(incorrect)
      expect(token_field).to eq(token)
      expect(link("Forgot your password?")).to eq(new_password_reset_path)
      expect([ link("Sign in"), link("Send it again") ]).to eq([ nil, nil ])
      expect_still_waiting

      other = sign_in_as(create(:user))
      confirm(with: "not the password")
      expect(signed_in_users).to eq([ other ])
    end

    it "refuses every dead token", :aggregate_failures do
      {
        "expired" => ->(_, sent) { sent.tap { travel 24.hours + 1.second } },
        "altered" => ->(_, sent) { "#{sent}0" },
        "empty" => ->(*) { "" },
        "used" => ->(user, sent) { sent.tap { user.confirm! } },
        "a reset token" => ->(user, _) { user.generate_token_for(:password_reset) },
        "for a deleted user" => ->(user, sent) { sent.tap { user.destroy! } },
        "from before a password change" => ->(user, sent) { sent.tap { user.update!(password: "another passphrase") } },
        "from before an address change" => ->(user, sent) { sent.tap { user.update!(email_address: "new#{user.id}@example.test") } }
      }.each { |name, spoil| expect_dead(name, &spoil) }
    end

    it "takes a whole pasted link", :aggregate_failures do
      [
        ->(sent) { "  #{link_of(sent)} \n" },
        ->(sent) { "<#{link_of(sent)}>" },
        ->(sent) { link_of(sent.sub("-", "%2D")) }
      ].each do |paste|
        user = create(:user, :unconfirmed)
        pasted = paste.call(token_of(user))

        confirm(pasted)

        expect(response).to redirect_to(collection_path), pasted
        expect(user.reload).not_to be_unconfirmed, pasted
      end
    end

    it "limits attempts by client and token", :aggregate_failures do
      freeze_time
      10.times { confirm(with: "not the password") }
      expect(response).to have_http_status(:unprocessable_content) # the tenth is answered

      confirm

      expect(response).to have_http_status(:too_many_requests)
      expect(html.at_css("#status").text).to include(refusal)
      expect(token_field).to eq(token)
      expect_still_waiting

      travel 3.minutes + 1.second
      confirm
      expect(response).to redirect_to(collection_path)
    end

    it "counts a pasted link as its token, and another token or client apart", :aggregate_failures do
      10.times { confirm(with: "not the password") }

      confirm(link_of(token))
      expect(response).to have_http_status(:too_many_requests)

      confirm("#{token}0")
      expect(response).to have_http_status(:unprocessable_content)

      confirm(from: "198.51.100.2")
      expect(response).to redirect_to(collection_path)
    end

    it "counts under no readable token", :aggregate_failures do
      keys = []
      allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment)
        .and_wrap_original { |original, key, *rest, **options| keys << key and original.call(key, *rest, **options) }

      confirm(with: "not the password")

      expect(keys.grep(/confirm_burst:198\.51\.100\.1 \h{64}\z/).size).to eq(1)
      expect(keys.grep(Regexp.new(Regexp.escape(token.split("--").first)))).to be_empty
    end

    it "states no run time", :aggregate_failures do
      confirm(with: "not the password")
      expect([ response.status, run_time ]).to eq([ 422, "0" ])

      confirm("#{token}0")
      expect([ response.status, run_time ]).to eq([ 422, "0" ])

      confirm
      expect([ response.status, run_time ]).to eq([ 303, "0" ])

      11.times { confirm }
      expect([ response.status, run_time ]).to eq([ 429, "0" ])

      get edit_email_confirmation_path
      expect([ response.status, run_time ]).to eq([ 200, "0" ])
    end

    it "states no run time for a refused forgery token, which confirms nothing", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true

      confirm

      expect([ response.status, run_time ]).to eq([ 422, "0" ])
      expect_still_waiting
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
  end

  describe "when hosted and unable to send", :hosted do
    it "still confirms a link sent earlier", :aggregate_failures do
      confirm

      expect(response).to redirect_to(collection_path)
      expect(waiting.reload).not_to be_unconfirmed
    end

    it "offers no password reset", :aggregate_failures do
      confirm(with: "not the password")

      expect(response).to have_http_status(:unprocessable_content)
      expect(link("Forgot your password?")).to be_nil
    end
  end

  it "is a 404 when not hosted", :aggregate_failures, :password_reset do
    get edit_email_confirmation_path
    expect([ response.status, run_time ]).to eq([ 404, "0" ])

    confirm
    expect([ response.status, run_time ]).to eq([ 404, "0" ])
    expect_still_waiting
  end
end
