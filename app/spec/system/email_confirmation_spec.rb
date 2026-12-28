require "rails_helper"

# Confirming an address in a browser that runs scripts (spec 175 decision 4): the emailed link's fragment, which no
# request carries, is moved into the form.
RSpec.describe "Email confirmation", :hosted, :password_reset, type: :system do
  include ActiveJob::TestHelper

  let(:password) { AuthenticationHelpers::PASSWORD }

  before do
    create(:admin)
    InstanceSetting.current.update!(sign_up_open: true)
  end

  # The emailed link's path and fragment: its host is the instance's setting, not the server the browser drives.
  def emailed_path
    link = URI.parse(ActionMailer::Base.deliveries.sole.text_part.decoded[/\S+#token=\S+/])
    "#{link.path}##{link.fragment}"
  end

  def address_bar = URI.parse(page.evaluate_script("location.href"))

  def sign_up(email)
    visit new_registration_path
    fill_in "Name", with: "Ann"
    fill_in "Email", with: email
    fill_in "Password", with: password
    fill_in "Confirm password", with: password
    click_on "Sign up"
    expect(page).to have_text("Check your email")
  end

  it "the link's fragment goes into the form and leaves the address bar", :aggregate_failures do
    sign_up("ann@example.test")
    perform_enqueued_jobs
    user = User.find_by!(email_address: "ann@example.test")

    visit emailed_path

    expect(page).to have_no_field("Confirmation link")
    expect([ address_bar.path, address_bar.fragment ]).to eq([ edit_email_confirmation_path, nil ])
    expect(user.reload).to be_unconfirmed

    fill_in "Password", with: password
    click_on "Confirm email"

    expect(page).to have_text("Your email is confirmed.")
    expect(page).to have_css(".c-avatar")
    expect(address_bar.path).to eq(collection_path)
    expect(user.reload).not_to be_unconfirmed
  end
end
