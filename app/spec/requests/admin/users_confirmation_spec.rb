require "rails_helper"

# Spec 175 decisions 12 and 15 (AC-7.2): on a hosted instance the admin users page labels a waiting user and says when
# open sign-up waits for mail; with hosted mode off it shows neither.
RSpec.describe "Confirmation on the admin users page", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }
  let(:waits_for_mail) { "Sign-up is open, but no one can sign up until this instance can send mail." }
  let(:open_to_anyone) { "Sign-up is open: anyone who can reach this instance can create an account." }

  before { sign_in_as(admin) }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def user_row(user) = main.css(".c-admin__users tbody tr").find { it.at_css(".c-table__sub").text.include?(user.email_address) }
  def under_name(user) = user_row(user).at_css(".c-table__sub").text.squish
  def email_cell(user) = user_row(user).css("td")[1].text.squish
  def sign_up_sentence = main.at_css(".c-admin__signup p").text.squish
  def sign_up_button = main.at_css(".c-admin__signup button").text.squish

  describe "a waiting user's row" do
    let!(:waiting) { create(:user, :unconfirmed, name: "Bo", email_address: "bo@example.test") }

    it "is labelled when hosted, under the name and beside the address, and in no other row", :aggregate_failures, :hosted do
      get admin_users_path

      expect(under_name(waiting)).to end_with("· Free plan · Unconfirmed")
      expect(email_cell(waiting)).to eq("bo@example.test · Unconfirmed")
      expect(user_row(waiting).css("td .is-muted").map(&:text)).to include("· Unconfirmed")
      expect(user_row(admin).text).not_to include("Unconfirmed")
      expect(response.body).not_to include("email_confirmation", "#token=")
    end

    it "has no label when not hosted", :aggregate_failures, hosted: false do
      get admin_users_path

      expect(email_cell(waiting)).to eq("bo@example.test")
      expect(main.text).not_to include("Unconfirmed")
    end
  end

  describe "the sign-up sentence" do
    before { InstanceSetting.current.update!(sign_up_open: true) }

    it "says sign-up waits for mail when hosted without it, and keeps the button", :aggregate_failures, :hosted do
      get admin_users_path

      expect(sign_up_sentence).to eq(waits_for_mail)
      expect(sign_up_button).to eq("Close sign-up")
    end

    it "is the usual one once mail is set", :hosted, :password_reset do
      get admin_users_path

      expect(sign_up_sentence).to eq(open_to_anyone)
    end

    it "says closed when sign-up is closed", :hosted do
      InstanceSetting.current.update!(sign_up_open: false)

      get admin_users_path

      expect(sign_up_sentence).to eq("Sign-up is closed: only you can add users.")
    end

    it "is the usual one when not hosted", hosted: false do
      get admin_users_path

      expect(sign_up_sentence).to eq(open_to_anyone)
    end
  end
end
