require "rails_helper"

# Password reset in a browser that runs scripts (spec 126 decision 4): the emailed link's fragment, which no request
# carries, is moved into the form.
RSpec.describe "Password reset", :password_reset, type: :system do
  include ActiveJob::TestHelper

  let(:user) { create(:user, email_address: "ann@example.test") }
  let(:new_password) { "a brand new passphrase" }
  let(:changed) { "Your password is changed. Sign in with the new one." }

  # The emailed link's path and fragment: its host is the instance's setting, not the server the browser drives.
  def emailed_path
    link = URI.parse(ActionMailer::Base.deliveries.sole.text_part.decoded[/\S+#token=\S+/])
    "#{link.path}##{link.fragment}"
  end

  def link_path(token) = "#{edit_password_reset_path}#token=#{token}"

  # An empty "Reset link" field looks the same before the script has run as after, so wait until it has.
  def wait_for_the_script
    page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1]
      const connected = () => {
        const element = document.querySelector("[data-controller=reset-link]")
        if (element && window.Stimulus?.getControllerForElementAndIdentifier(element, "reset-link")) done(true)
        else requestAnimationFrame(connected)
      }
      connected()
    JS
  end

  # From the sign-in page to a queued mail.
  def ask_for_a_link(email)
    visit new_session_path
    click_on "Forgot your password?"
    fill_in "Email", with: email
    click_on "Send reset link"
    expect(page).to have_text("If an account uses that address, a link to set a new password is on its way to it.")
  end

  def set_password(password)
    fill_in "Password", with: password
    fill_in "Confirm password", with: password
    click_on "Set new password"
  end

  def address_bar = URI.parse(page.evaluate_script("location.href"))

  it "takes a person from sign-in to a new password", :aggregate_failures do
    ask_for_a_link(user.email_address)
    perform_enqueued_jobs

    visit emailed_path

    expect(page).to have_no_field("Reset link")
    expect([ address_bar.path, address_bar.fragment ]).to eq([ edit_password_reset_path, nil ])
    set_password(new_password)
    expect(page).to have_text(changed)
    fill_in "Email", with: "ann@example.test"
    fill_in "Password", with: new_password
    click_on "Sign in"
    expect(page).to have_css(".c-avatar")
  end

  it "shows the link field when there is no fragment", :aggregate_failures do
    token = user.generate_token_for(:password_reset)

    visit edit_password_reset_path
    wait_for_the_script

    expect(page).to have_field("Reset link", with: "")
    fill_in "Reset link", with: "https://hoard.example.org/password_reset/edit#token=#{token}"
    set_password(new_password)
    expect(page).to have_text(changed)
  end

  # A link opened where this page already is changes only the fragment, which loads nothing.
  it "takes a second link opened in the same tab", :aggregate_failures do
    user # without one, every page is the sign-up page
    visit link_path("the-first-token")
    wait_for_the_script

    visit link_path("the-second-token")

    expect(page).to have_field("Reset link", with: "the-second-token", visible: :all)
    expect(address_bar.fragment).to be_nil
  end

  # A refused submission is the same page again: its field holds the token the server sent back, so it stays hidden.
  it "keeps the token through a refused password", :aggregate_failures do
    token = user.generate_token_for(:password_reset)
    visit link_path(token)
    expect(page).to have_no_field("Reset link")

    [ "too short", "still short" ].each do |password|
      set_password(password)
      expect(page).to have_text("Password must be at least 12 characters")
      expect(page).to have_no_field("Reset link")
      expect(find_field("Reset link", visible: :all).value).to eq(token)
    end

    set_password(new_password)
    expect(page).to have_text(changed)
  end
end
