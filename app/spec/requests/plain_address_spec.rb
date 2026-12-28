require "rails_helper"

# Spec 175 decision 16: every path that makes a user's address or changes one refuses an address not written plainly, in
# every mode, and an account that exists keeps working however its address is written (AC-5.5, AC-5.6).
RSpec.describe "A plainly written address", type: :request do
  let(:password) { AuthenticationHelpers::PASSWORD }
  let(:others) do
    [ "x<ann@example.test>", "<ann@example.test>", "ann(1)@example.test", '"ann"@example.test', "ann@example.test,",
      "=?utf-8?q?ann?=@example.test" ]
  end

  def records = [ User.count, Account.count, Household.count ]

  def expect_refused(address)
    expect(response).to have_http_status(:unprocessable_content), address
    expect(response.body.scan("Email must look like name@example.com").size).to eq(1), address
  end

  def sign_up(address)
    post registration_path,
      params: { user: { name: "Ann", email_address: address, password:, password_confirmation: password } }
  end

  # The sentence under the email field, as a person reads it.
  def email_error = Nokogiri::HTML5(response.body).at_css("#email_address-error")&.text&.squish

  in_both_hosted_modes do
    it "tells a person with an address outside ASCII what to type", :aggregate_failures, :password_reset do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)

      expect { sign_up("ren\u00e9@example.test") }.not_to change { records }
      expect(email_error).to start_with("Email can't hold accented or hidden characters. Type it again")
    end

    it "refuses them at the first account's sign-up", :aggregate_failures do
      others.each do |address|
        expect { sign_up(address) }.not_to change { records }
        expect_refused(address)
      end
    end

    it "refuses them at a later sign-up", :aggregate_failures, :password_reset do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)

      others.each do |address|
        expect { sign_up(address) }.not_to change { records }
        expect_refused(address)
      end
    end
  end

  it "says the same of a used one where the address must be confirmed, as of an unused one", :aggregate_failures, :hosted, :password_reset do
    create(:admin)
    InstanceSetting.current.update!(sign_up_open: true)
    create(:user).update_column(:email_address, "jos\u00e9@example.test")

    seen = [ "jos\u00e9@example.test", "ren\u00e9@example.test" ].map { |address| sign_up(address) && email_error }

    expect(seen.uniq).to contain_exactly(start_with("Email can't hold accented or hidden characters. Type it again"))
  end

  it "refuses them on an admin's add", :aggregate_failures do
    sign_in_as(create(:admin))

    others.each do |address|
      expect { post admin_users_path, params: { user: { name: "Ann", email_address: address, password: } } }
        .not_to change { records }
      expect_refused(address)
    end
  end

  it "refuses them on an admin's change of address", :aggregate_failures do
    sign_in_as(create(:admin))
    user = create(:user, email_address: "bo@example.test")

    others.each do |address|
      patch admin_user_path(user), params: { user: { name: "Ann", email_address: address, password: "" } }

      expect_refused(address)
      expect(user.reload.email_address).to eq("bo@example.test")
    end
  end

  describe "an account that exists" do
    let(:address) { "x<ann@example.test>" }
    let!(:user) { create(:user).tap { it.update_column(:email_address, address) }.reload }

    before { create(:admin) }

    it "signs in" do
      post session_path, params: { email_address: address, password: }

      expect(user.sessions.count).to eq(1)
    end

    it "sets a password from a reset link", :aggregate_failures, :password_reset do
      patch password_reset_path, params: { token: user.generate_token_for(:password_reset),
        password: "another long secret", password_confirmation: "another long secret" }

      expect(response).to redirect_to(new_session_path)
      expect(user.reload.authenticate("another long secret")).to be_truthy
    end

    it "takes a password from the operator command", :aggregate_failures do
      found, created = User::Command.call(email: address, password: "a long enough secret")

      expect([ found, created ]).to eq([ user, false ])
      expect(user.reload.authenticate("a long enough secret")).to be_truthy
    end

    it "is renamed by an admin who sends the same address", :aggregate_failures do
      sign_in_as(create(:admin))

      patch admin_user_path(user), params: { user: { name: "Ann Smith", email_address: address, password: "" } }

      expect(response).to redirect_to(admin_users_path)
      expect([ user.reload.name, user.email_address ]).to eq([ "Ann Smith", address ])
    end
  end
end
