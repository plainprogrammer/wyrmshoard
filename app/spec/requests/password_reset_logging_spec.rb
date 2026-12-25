require "rails_helper"
require "net/smtp"

# Nothing the app writes to its log holds a reset token, a reset link or an email address (spec 126 decision 9, AC-4.1).
# Logging is at debug, where SQL with its binds, request parameters and job lines are all written. Each example also
# asserts lines the log must hold, so that a capture that took nothing in can't pass.
RSpec.describe "Password reset logging", :password_reset, type: :request do
  include ActiveJob::TestHelper
  include BackupHelpers # for captured_log

  let!(:user) { create(:user, email_address: "ann@example.test") }
  let(:new_password) { "a brand new passphrase" }

  # As a person might type it, so that the log is checked in any case.
  def ask = post(password_reset_path, params: { email_address: " Ann@Example.TEST " })

  def submit(token, password = new_password)
    patch password_reset_path, params: { token:, password:, password_confirmation: password }
    response.status
  end

  # Asks until the client is refused, then opens the page and submits the link in every way there is, its limit included.
  def refuse_and_use(link)
    asked = Array.new(10) { ask && response.status }
    get edit_password_reset_path
    token = PasswordReset.token_in(link)
    submitted = [ submit(link, "too short"), submit("#{token}0"), submit(link) ]
    asked | submitted | Array.new(9) { submit(token) }
  end

  def expect_none_of(log, *secrets)
    secrets.each { expect(log.downcase).not_to include(it.downcase) }
  end

  it "no log line holds the token, the link or the address through asking, sending, refusing and using", :aggregate_failures do
    link = statuses = nil
    log = captured_log do
      ask
      perform_enqueued_jobs
      link = ActionMailer::Base.deliveries.sole.text_part.decoded[/\S+#token=\S+/]
      statuses = refuse_and_use(link)
    end

    expect(statuses).to contain_exactly(303, 422, 429)
    expect(log).to include(%(Started POST "/password_reset"), %(Started PATCH "/password_reset"), "[FILTERED]",
      %("users"."email_address" = ?), "Performing PasswordReset::DeliveryJob", "password reset mail sent to user #{user.id}")
    token = PasswordReset.token_in(link)
    expect_none_of(log, "ann@example", "ann%40example", "#token=", link, *token.split("--"), new_password)
  end

  describe "a delivery that fails", :failing_delivery do
    # A server's refusal that quotes the recipient, as many do.
    def refusal(error_class, code)
      error_class.new(Net::SMTP::Response.parse("#{code} <ann@example.test>: recipient refused"))
    end

    # Asks, then runs the job and its retries to the last, and returns what the queue would record of the failure.
    def failure_of(error)
      PasswordResetHelpers::FailingDelivery.error = error
      ask
      3.times { perform_enqueued_jobs }
      nil
    rescue PasswordReset::DeliveryFailed => failure
      failure
    end

    it "no log line holds the address when the delivery method raises quoting it", :aggregate_failures do
      failures = []
      log = captured_log do
        failures << failure_of(refusal(Net::SMTPFatalError, "550 5.1.1"))
        failures << failure_of(refusal(Net::SMTPServerBusy, "450 4.2.1"))
      end

      expect(PasswordResetHelpers::FailingDelivery.attempts).to eq(4) # one, and three
      expect(failures.map(&:class)).to eq([ PasswordReset::DeliveryFailed, PasswordReset::DeliveryDeferred ])
      expect(log).to include("password reset mail to user #{user.id} failed: Net::SMTPFatalError",
        "Error performing PasswordReset::DeliveryJob", "Retrying PasswordReset::DeliveryJob")
      expect_none_of(log, "ann@example", "#token=")
      expect_none_of(failures.map { it.full_message(highlight: false) }.join, "ann@example", "recipient refused")
    end
  end
end
