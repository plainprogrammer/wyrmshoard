require "rails_helper"

# Signing in while an account waits to be confirmed (spec 175 decisions 2, 12 and 13), and what confirms one meanwhile.
RSpec.describe "Sign-in and waiting accounts", type: :request do
  let!(:user) { create(:user, :unconfirmed, email_address: "ann@example.test") }

  let(:line) { "If you just signed up, open the link we sent you first." }

  def sign_in(email: "ann@example.test", password: AuthenticationHelpers::PASSWORD)
    post session_path, params: { email_address: email, password: }
  end

  def html = Nokogiri::HTML5(response.body)

  def main_text = html.at_css("main.c-auth").text.squish

  def confirmation_link = html.css("main.c-auth > p > a").find { it["href"] == email_confirmation_path }

  def stored = User.find(user.id)

  # Every statement one sign-in runs, transaction statements included, with the values taken out.
  def statements_of_signing_in(**attempt)
    statements = []
    record = ->(*, payload) { statements << payload[:sql].gsub(/'[^']*'|\b\d+\b/, "?") unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record") { sign_in(**attempt) }
    statements
  end

  describe "when confirmation is on", :hosted do
    it "does the same database work for a waiting account's right password as for a wrong one", :aggregate_failures do
      sign_in(password: "wrong password!") # so that nothing is loaded for the first time below

      right = statements_of_signing_in
      wrong = statements_of_signing_in(password: "wrong password!")
      unknown = statements_of_signing_in(email: "nobody@example.test")

      expect(right).not_to be_empty
      expect(right).to eq(wrong)
      expect(unknown).to eq(wrong)
    end

    it "answers a waiting account's right password as a wrong one", :aggregate_failures do
      sign_in(password: "wrong password!")
      wrong = [ response.status, flash[:alert], main_text ]

      expect { sign_in }.not_to change(Session, :count)

      expect([ response.status, flash[:alert], main_text ]).to eq(wrong)
      expect(response).to have_http_status(:unprocessable_content)
      expect(flash[:alert]).to eq("Email or password is incorrect.")
      expect(cookies[:session_id]).to be_blank
      expect(response.headers["Set-Cookie"].to_s).not_to include("session_id")
      expect(stored).to be_unconfirmed
    end

    it "shows the signed-up line on every failed sign-in while on", :aggregate_failures do
      attempts = {
        "a wrong password" => -> { sign_in(password: "wrong password!") },
        "an unknown address" => -> { sign_in(email: "nobody@example.test") },
        "a waiting account" => -> { sign_in },
        "the eleventh attempt" => -> { 11.times { sign_in(email: "bo@example.test") } },
        "past the client's cap" => -> { ClientCap::CLIENT_CAP.times { sign_in(email: "p#{it}@example.test") } }
      }

      attempts.each do |what, attempt|
        attempt.call

        expect(main_text).to include(line), what
        expect(confirmation_link&.text).to eq("Send the link again"), what
        expect(confirmation_link&.[]("class")).to eq("c-btn c-btn--secondary"), what
      end
      expect(response).to have_http_status(:too_many_requests)
    end

    it "shows nothing of it on the page itself", :aggregate_failures do
      get new_session_path

      expect(main_text).not_to include(line)
      expect(confirmation_link).to be_nil
    end

    it "an existing user signs in when hosted", :aggregate_failures do
      create(:user, email_address: "old@example.test")

      expect { sign_in(email: "old@example.test") }.to change(Session, :count).by(1)
      expect(response).to redirect_to(collection_path)
    end
  end

  it "signs a waiting account in when not hosted, and confirms it", :aggregate_failures do
    expect { sign_in }.to change(Session, :count).by(1)

    expect(response).to redirect_to(collection_path)
    expect(stored).not_to be_unconfirmed
  end

  it "shows nothing of it when not hosted", :aggregate_failures do
    sign_in(password: "wrong password!")

    expect(response).to have_http_status(:unprocessable_content)
    expect(main_text).not_to include(line)
    expect(confirmation_link).to be_nil
  end

  # A session an older image made, which knows nothing of waiting: here, one made before the mark was set.
  describe "a session of a waiting user" do
    before do
      user.update_column(:unconfirmed_since, nil)
      sign_in
      user.update_column(:unconfirmed_since, Time.current)
    end

    in_both_hosted_modes do
      it "confirms a session left by an older image", :aggregate_failures do
        get collection_path

        expect(response).to have_http_status(:ok)
        expect(stored).not_to be_unconfirmed
      end
    end

    [ ActiveRecord::StatementTimeout, SQLite3::BusyException ].each do |error|
      it "a busy database leaves the page working (#{error})", :aggregate_failures do
        allow(User).to receive(:where).and_raise(error, "ann@example.test")
        allow(Rails.logger).to receive(:warn)

        get collection_path

        expect(response).to have_http_status(:ok)
        expect(Rails.logger).to have_received(:warn).with("user not confirmed: #{error}")
        # `find_by` asks `where` too, the first time a process runs it, so the stub goes before the row is read.
        allow(User).to receive(:where).and_call_original
        expect(stored).to be_unconfirmed
      end
    end
  end

  describe "an admin's edit" do
    let(:admin) { create(:admin) }

    before { sign_in_as(admin) }

    def edit(**attributes)
      patch admin_user_path(user), params: { user: { name: user.name, email_address: user.email_address, password: "", **attributes } }
      expect(response).to redirect_to(admin_users_path)
    end

    in_both_hosted_modes do
      it "an admin's new password or admin flag confirms: a new password" do
        edit(password: "another long secret")

        expect(stored).not_to be_unconfirmed
      end

      it "an admin's new password or admin flag confirms: the admin flag" do
        edit(admin: "1")

        expect(stored).not_to be_unconfirmed
      end

      it "a change of name or email alone confirms nothing", :aggregate_failures do
        edit(name: "Renamed", email_address: "other@example.test", admin: "0")

        expect(stored.name).to eq("Renamed")
        expect(stored).to be_unconfirmed
      end

      it "\"Add a user\" makes a confirmed user" do
        post admin_users_path, params: { user: { name: "Ada", email_address: "ada@example.test", password: AuthenticationHelpers::PASSWORD } }

        expect(User.find_by!(email_address: "ada@example.test")).not_to be_unconfirmed
      end
    end
  end
end
