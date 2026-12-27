require "rails_helper"

RSpec.describe "Sign-up", type: :request do
  let(:params) { { user: { name: "Ann", email_address: "ann@example.test", password: "correct horse battery", password_confirmation: "correct horse battery" } } }

  context "when the instance has no users" do
    it "sends every page except sign-up and the health check to sign-up", :aggregate_failures do
      get catalog_entries_path
      expect(response).to redirect_to(new_registration_path)
      get new_session_path
      expect(response).to redirect_to(new_registration_path)
      get rails_health_check_path
      expect(response).to have_http_status(:ok)
    end

    it "explains that the first account is the admin and signs the new admin in", :aggregate_failures do
      get new_registration_path
      expect(response.body).to include("This first account will be the admin of this instance.")

      post registration_path, params: params
      expect(response).to redirect_to(collection_path)
      expect(User.sole).to be_admin
    end

    it "refuses a first-admin form submitted after someone else became the first user", :aggregate_failures do
      get new_registration_path
      create(:admin)
      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Sign-up is closed on this instance.")
    end
  end

  context "when sign-up is closed" do
    before { create(:admin) }

    it "shows the closed message without a form, and refuses submissions", :aggregate_failures do
      get new_registration_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign-up is closed on this instance. Ask the person who runs it for an account.")
      expect(response.body).not_to include("<form")

      expect { post registration_path, params: params }.not_to change(User, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Sign-up is closed on this instance.")
    end
  end

  context "when sign-up is open" do
    before do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)
    end

    it "creates a non-admin user with their own account" do
      expect { post registration_path, params: params }.to change(Account, :count).by(1)
    end

    it "shows each invalid field's message with 422", :aggregate_failures do
      post registration_path, params: { user: { name: "", email_address: "nope", password: "short", password_confirmation: "other" } }
      expect(response).to have_http_status(:unprocessable_content)
      page = Nokogiri::HTML5(response.body)
      {
        "name" => "Name can't be blank",
        "email_address" => "Email must look like name@example.com",
        "password" => "Password must be at least 12 characters",
        "password_confirmation" => "Password confirmation doesn't match Password"
      }.each { |field, message| expect(page.at_css("##{field}-error")&.text&.squish).to eq(message), field }
      expect(page.css(".field_with_errors")).to be_empty
    end

    # Spec 004 AC-4.1 asks for "a matching confirmation" and AC-4.3 refuses a mismatch with 422; a confirmation that is
    # missing or blank is no match (#218 ruling 5, #230). The refusal reads as a mismatch does, under the same field.
    {
      "is missing" => ->(user) { user.except(:password_confirmation) },
      "is blank" => ->(user) { user.merge(password_confirmation: "") }
    }.each do |what, change|
      it "refuses a sign-up whose confirmation #{what}, as it does a mismatch", :aggregate_failures do
        users, accounts = User.count, Account.count
        post registration_path, params: { user: change.call(params[:user]) }
        expect([ User.count, Account.count ]).to eq([ users, accounts ])
        expect(response).to have_http_status(:unprocessable_content)
        page = Nokogiri::HTML5(response.body)
        expect(page.at_css("#password_confirmation-error")&.text&.squish).to eq("Password confirmation doesn't match Password")
        expect(page.at_css("#user_name")["value"]).to eq("Ann")
      end
    end
  end

  describe "a submission that is answered before any password work" do
    let(:page) { Nokogiri::HTML5(response.body) }

    def submit(from: "198.51.100.1", **changes)
      post registration_path, params: { user: params[:user].merge(changes) }, env: { "REMOTE_ADDR" => from }
    end

    def watch_digests = allow(BCrypt::Password).to receive(:create).and_call_original

    context "when sign-up is closed" do
      before { create(:admin) }

      it "makes no digest", :aggregate_failures do
        watch_digests
        submit
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Sign-up is closed on this instance.")
        expect(BCrypt::Password).not_to have_received(:create)
      end

      it "shows the closed message without a form past the cap too", :aggregate_failures do
        freeze_time
        60.times { submit }
        watch_digests

        submit
        expect(response).to have_http_status(:too_many_requests)
        expect(response.body).to include("Too many attempts. Try again in a few minutes.", "Sign-up is closed on this instance.")
        expect(response.body).not_to include("<form")
        expect(BCrypt::Password).not_to have_received(:create)
      end
    end

    # The check inside the write decides, so it reads what was committed after the request's first check.
    describe "a write by someone else between the first check and the save" do
      # Leaves this request's query cache alone, as a write made by another request does.
      def meanwhile
        allow(Registration).to receive(:new).and_wrap_original do |build, *args|
          build.call(*args).tap { User.uncached(dirties: false) { yield } }
        end
      end

      def expect_closed
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Sign-up is closed on this instance.")
      end

      it "refuses as closed a first-run send that another one overtook", :aggregate_failures do
        meanwhile { create(:admin) }

        expect { submit }.to change(User, :count).by(1)
        expect_closed
      end

      it "refuses as closed a send overtaken by sign-up being closed", :aggregate_failures do
        create(:admin)
        InstanceSetting.current.update!(sign_up_open: true)
        meanwhile { InstanceSetting.current.update!(sign_up_open: false) }

        expect { submit }.not_to change(User, :count)
        expect_closed
      end
    end

    describe "the cap per client" do
      before do
        create(:admin)
        InstanceSetting.current.update!(sign_up_open: true)
        freeze_time
      end

      def use_up(count, from: "198.51.100.1") = count.times { submit(from:, password: "short") }

      it "takes 60 submissions in 3 minutes and refuses the 61st with the form", :aggregate_failures do
        use_up(60)
        expect(response).to have_http_status(:unprocessable_content)
        watch_digests

        expect { submit }.not_to change(User, :count)
        expect(response).to have_http_status(:too_many_requests)
        expect(response.body).to include("Too many attempts. Try again in a few minutes.")
        expect([ page.at_css("#user_name")["value"], page.at_css("#user_email_address")["value"] ]).to eq([ "Ann", "ann@example.test" ])
        expect(page.css("input[type=password]").map { it["value"] }).to eq([ nil, nil ])
        expect(BCrypt::Password).not_to have_received(:create)

        travel 4.minutes
        expect { submit }.to change(User, :count).by(1)
      end

      it "answers 429 past the cap whatever the submission holds", :aggregate_failures do
        use_up(60)

        [ {}, { user: "Ann" }, { user: { name: [ "Ann" ] } } ].each do |sent|
          post registration_path, params: sent, env: { "REMOTE_ADDR" => "198.51.100.1" }
          expect(response).to have_http_status(:too_many_requests), sent.inspect
        end
      end

      it "counts an IPv6 /64 as one client", :aggregate_failures do
        use_up(30, from: "2001:db8:1:2::1")
        use_up(30, from: "2001:db8:1:2::2")

        submit(from: "2001:db8:1:2::3")
        expect(response).to have_http_status(:too_many_requests)

        submit(from: "2001:db8:1:3::1")
        expect(response).to redirect_to(collection_path)
      end

      it "lets submissions through when the store counts nothing" do
        allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment).and_return(nil)

        use_up(61)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "counts apart from sign-in", :aggregate_failures do
        60.times { post session_path, params: { email_address: "nobody#{it}@example.test", password: "wrong password!" }, env: { "REMOTE_ADDR" => "198.51.100.1" } }

        submit
        expect(response).to redirect_to(collection_path)
      end
    end

    it "shows the first-run form past the cap on an empty instance", :aggregate_failures do
      freeze_time
      61.times { submit(password: "short") }
      expect(response).to have_http_status(:too_many_requests)
      expect(page.at_css("h1").text).to eq("Set up Wyrm's Hoard")
      expect(page.at_css("#user_email_address")["value"]).to eq("ann@example.test")
    end
  end

  it "sends a signed-in user away from sign-up" do
    sign_in_as(create(:admin))
    get new_registration_path
    expect(response).to redirect_to(collection_path)
  end

  # Sign-up makes its session as sign-in does, so a change between the two is refused here too (#561).
  describe "a password changed between the new user's save and the session" do
    before do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)
      allow(Registration).to receive(:new).and_wrap_original do |build, *args|
        build.call(*args).tap do |registration|
          allow(registration).to receive(:save).and_wrap_original do |save|
            save.call.tap { User::Command.call(email: "ann@example.test", password: "the next password") }
          end
        end
      end
    end

    it "keeps the account and sends the person to sign in, with no session", :aggregate_failures do
      expect { post registration_path, params: params }.to change(User, :count).by(1)
      expect(response).to redirect_to(new_session_path)
      expect(response).to have_http_status(:see_other)
      expect(Session.count).to eq(0)
      expect(cookies[:session_id]).to be_blank
    end
  end
end
