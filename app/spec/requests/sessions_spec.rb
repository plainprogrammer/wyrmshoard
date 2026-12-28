require "rails_helper"

RSpec.describe "Sign-in", type: :request do
  before { create(:user, email_address: "ann@example.test") }

  def sign_in(email: "ann@example.test", password: "correct horse battery", env: {})
    post session_path, params: { email_address: email, password: }, env:
  end

  it "redirects signed-out requests to sign-in and back after signing in", :aggregate_failures do
    get catalog_entries_path(q: "bolt")
    expect(response).to redirect_to(new_session_path)

    sign_in(email: "ANN@example.test")
    expect(response).to redirect_to(catalog_entries_path(q: "bolt"))
  end

  it "goes to the collection when no page was requested" do
    sign_in
    expect(response).to redirect_to(collection_path)
  end

  it "rejects a wrong password without saying which field was wrong", :aggregate_failures do
    sign_in(password: "wrong password!")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Email or password is incorrect.")
    expect(Nokogiri::HTML5(response.body).css(".field_with_errors")).to be_empty
  end

  it "lets the health check through without signing in" do
    get rails_health_check_path
    expect(response).to have_http_status(:ok)
  end

  it "signs out only the current session", :aggregate_failures do
    sign_in
    expect { delete session_path }.to change(Session, :count).by(-1)
    get collection_path
    expect(response).to redirect_to(new_session_path)
  end

  it "sends a signed-in user away from sign-in" do
    sign_in
    get new_session_path
    expect(response).to redirect_to(collection_path)
  end

  it "sets an http-only, same-site session cookie that is secure over https" do
    https!
    sign_in
    # Rack 3 writes cookie attributes in lowercase.
    expect(response.headers["Set-Cookie"].to_s).to match(/httponly/i).and match(/samesite=lax/i).and match(/secure/i)
  end

  # The other write lands after the password was checked and before the session is inserted (#561).
  describe "a change between the password check and the session" do
    let(:user) { User.sole }

    def after_the_check
      allow(User).to receive(:authenticate_by).and_wrap_original do |authenticate, *args, **options|
        authenticate.call(*args, **options).tap { yield }
      end
    end

    def expect_refused_as_a_wrong_password_is
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email or password is incorrect.")
      expect(Session.count).to eq(0)
      expect(cookies[:session_id]).to be_blank
    end

    it "refuses the sign-in when the password was changed", :aggregate_failures do
      after_the_check { User::Command.call(email: user.email_address, password: "the next password") }
      sign_in
      expect_refused_as_a_wrong_password_is
    end

    it "refuses the sign-in when the user was deleted", :aggregate_failures do
      after_the_check { user.destroy! }
      sign_in
      expect_refused_as_a_wrong_password_is
    end

    it "signs in when the password is unchanged, whatever else changed", :aggregate_failures do
      after_the_check { User.find(user.id).update!(name: "Ann Other", email_address: "ann.other@example.test") }
      expect { sign_in }.to change(Session, :count).by(1)
      expect(response).to redirect_to(collection_path)
    end
  end

  describe "rate limiting" do
    it "refuses the 11th attempt for one email from one address within 3 minutes", :aggregate_failures do
      10.times { sign_in(password: "wrong password!") }
      sign_in
      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("Too many attempts. Try again in a few minutes.")
    end

    it "doesn't lock out a different email from the same address" do
      create(:user, email_address: "bo@example.test")
      10.times { sign_in(password: "wrong password!") }
      sign_in(email: "bo@example.test")
      expect(response).to redirect_to(collection_path)
    end

    it "doesn't lock out the same email from a different client address" do
      10.times { sign_in(password: "wrong password!") }
      sign_in(env: { "REMOTE_ADDR" => "203.0.113.9" })
      expect(response).to redirect_to(collection_path)
    end

    it "counts the address a trusted proxy forwards, not the proxy's own", :aggregate_failures do
      # Requests come from 127.0.0.1, a trusted proxy, so X-Forwarded-For is honoured.
      10.times { sign_in(password: "wrong password!", env: { "HTTP_X_FORWARDED_FOR" => "198.51.100.7" }) }
      sign_in(env: { "HTTP_X_FORWARDED_FOR" => "198.51.100.7" })
      expect(response).to have_http_status(:too_many_requests)
      sign_in(env: { "HTTP_X_FORWARDED_FOR" => "198.51.100.8" })
      expect(response).to redirect_to(collection_path)
    end

    def sign_in_from(address, **) = sign_in(env: { "REMOTE_ADDR" => address }, **)

    # One wrong sign-in from the address for each of as many emails, none of which reaches the per-email limit.
    def use_up(address, count, from: 0)
      count.times { sign_in_from(address, email: "nobody#{from + it}@example.test", password: "wrong password!") }
    end

    it "counts an IPv6 /64 as one client for one email", :aggregate_failures do
      10.times { sign_in_from("2001:db8:1:2::1", password: "wrong password!") }

      sign_in_from("2001:db8:1:2:ffff:ffff:ffff:ffff")
      expect(response).to have_http_status(:too_many_requests)

      sign_in_from("2001:db8:1:3::1")
      expect(response).to redirect_to(collection_path)
    end

    it "counts an IPv4 address written as IPv6 as that IPv4 address, and no other", :aggregate_failures do
      10.times { sign_in_from("203.0.113.9", password: "wrong password!") }

      sign_in_from("::ffff:203.0.113.9")
      expect(response).to have_http_status(:too_many_requests)

      sign_in_from("::ffff:203.0.113.10")
      expect(response).to redirect_to(collection_path)
    end

    it "lets attempts through when the store counts nothing", :aggregate_failures do
      allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment).and_return(nil)

      61.times { sign_in(password: "wrong password!") }

      expect(response).to have_http_status(:unprocessable_content)
    end

    describe "the cap per client" do
      before { freeze_time }

      it "takes 60 attempts in 3 minutes, whatever the email, and refuses the 61st", :aggregate_failures do
        use_up("198.51.100.1", 60)
        expect(response).to have_http_status(:unprocessable_content)

        sign_in_from("198.51.100.1")
        expect(response).to have_http_status(:too_many_requests)
        expect(response.body).to include("Too many attempts. Try again in a few minutes.")
        expect(Nokogiri::HTML5(response.body).at_css("input#email_address")["value"]).to eq("ann@example.test")

        sign_in_from("198.51.100.2")
        expect(response).to redirect_to(collection_path)
      end

      it "takes attempts again after the 3 minutes" do
        use_up("198.51.100.1", 61)
        travel 4.minutes
        sign_in_from("198.51.100.1")
        expect(response).to redirect_to(collection_path)
      end

      it "checks no password and makes no digest past the cap", :aggregate_failures do
        use_up("198.51.100.1", 60)
        allow(User).to receive(:authenticate_by).and_call_original
        allow(BCrypt::Password).to receive(:create).and_call_original

        sign_in_from("198.51.100.1")
        sign_in_from("198.51.100.1", email: "another@example.test")

        expect(response).to have_http_status(:too_many_requests)
        expect(User).not_to have_received(:authenticate_by)
        expect(BCrypt::Password).not_to have_received(:create)
      end

      it "counts attempts the per-email limit refuses", :aggregate_failures do
        60.times { sign_in_from("198.51.100.1", password: "wrong password!") }
        sign_in_from("198.51.100.1", email: "another@example.test")
        expect(response).to have_http_status(:too_many_requests)
      end

      it "counts an IPv6 /64 as one client", :aggregate_failures do
        use_up("2001:db8:1:2::1", 30)
        use_up("2001:db8:1:2::2", 30, from: 30)

        sign_in_from("2001:db8:1:2::3")
        expect(response).to have_http_status(:too_many_requests)

        sign_in_from("2001:db8:1:3::1")
        expect(response).to redirect_to(collection_path)
      end

      # `remote_ip` can be empty or no address at all, which counts as it is.
      [ "", "not-an-address" ].each do |address|
        it "counts a client whose address is #{address.inspect}", :aggregate_failures do
          use_up(address, 60)
          expect(response).to have_http_status(:unprocessable_content)

          sign_in_from(address)
          expect(response).to have_http_status(:too_many_requests)
        end
      end
    end
  end
end
