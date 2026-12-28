require "rails_helper"
require "net/smtp"

# Nothing the app writes to its log, or stores about a job, holds a confirmation token, a confirmation link or an email
# address (spec 175 AC-4.8). Logging is at debug, where SQL with its binds, request parameters and job lines are all
# written. Each example also asserts lines the log must hold, so that a capture that took nothing in can't pass.
RSpec.describe "Email confirmation logging", :hosted, :password_reset, type: :request do
  include BackupHelpers # for captured_log

  # As a person might type it, so that the log is checked in any case.
  let(:typed) { " Ann@Example.TEST " }
  let(:password) { AuthenticationHelpers::PASSWORD }

  before do
    create(:admin, email_address: "admin@example.test")
    InstanceSetting.current.update!(sign_up_open: true)
  end

  def ask = post(email_confirmation_path, params: { email_address: typed })

  # In any case, as it stands or percent-encoded, and as a mail's own encoding writes it.
  def expect_none_of(text, *secrets)
    secrets.each { expect(text.downcase).not_to include(it.downcase) }
    expect(text.downcase).not_to include("ann@example", "ann%40example", "ann=40example", "#token=")
  end

  describe "through signing up, sending, refusing and confirming" do
    include ActiveJob::TestHelper

    def sign_up
      user = { name: "Ann", email_address: typed, password:, password_confirmation: password }
      post registration_path, params: { user: }
    end

    def confirm(token, with: password)
      patch email_confirmation_path, params: { token:, password: with }
      response.status
    end

    def mailed_link = ActionMailer::Base.deliveries.last.text_part.decoded[/\S+#token=\S+/]

    # Signs up, asks again, then submits the page in every way there is, its limit included.
    def sign_up_and_confirm
      sign_up
      ask
      perform_enqueued_jobs
      link = mailed_link
      get edit_email_confirmation_path
      statuses = [ confirm(link, with: "not the password"), confirm("#{EmailConfirmation.token_in(link)}0"), confirm(link) ]
      [ link, statuses | Array.new(9) { confirm(EmailConfirmation.token_in(link)) } ]
    end

    # Once confirmed, both ways of asking send the already-registered message.
    def ask_once_confirmed
      delete session_path
      sign_up
      ask
      perform_enqueued_jobs
    end

    it "no log line holds the token, the link or the address", :aggregate_failures do
      link = statuses = nil
      log = captured_log do
        link, statuses = sign_up_and_confirm
        ask_once_confirmed
      end
      user = User.find_by!(email_address: "ann@example.test")

      expect(statuses).to contain_exactly(303, 422, 429)
      expect(log).to include(%(Started POST "/registration"), %(Started POST "/email_confirmation"),
        %(Started PATCH "/email_confirmation"), "[FILTERED]", %("users"."email_address" = ?), "INSERT INTO \"users\"",
        "Performing EmailConfirmation::DeliveryJob", "confirmation mail sent to user #{user.id}",
        "registered mail sent to user #{user.id}")
      expect_none_of(log, link, *EmailConfirmation.token_in(link).split("--"), password, "not the password")
    end
  end

  describe "a delivery that fails", :failing_delivery, :solid_queue do
    let!(:waiting) { create(:user, :unconfirmed, email_address: "ann@example.test") }

    # A server's refusal that quotes the recipient, as many do.
    def refusal(error_class, code)
      error_class.new(Net::SMTP::Response.parse("#{code} <ann@example.test>: recipient refused"))
    end

    # Runs each job still to be done as a worker would, the retries it queues included, and records one that raises as
    # failed.
    def work_the_queue
      while (job = SolidQueue::Job.where(finished_at: nil).where.missing(:failed_execution).order(:id).first)
        begin
          ActiveJob::Base.execute(job.arguments)
          finish_job(job)
        rescue PasswordReset::DeliveryFailed => failure
          fail_job(job, failure)
        end
      end
    end

    # One asking refused for good, then one refused for a while, at all its tries.
    def fail_both_ways
      [ refusal(Net::SMTPFatalError, "550 5.1.1"), refusal(Net::SMTPServerBusy, "450 4.2.1") ].each do |error|
        PasswordResetHelpers::FailingDelivery.error = error
        ask
        work_the_queue
      end
    end

    it "no log line holds the address when the delivery method raises quoting it", :aggregate_failures do
      log = captured_log { fail_both_ways }

      expect(PasswordResetHelpers::FailingDelivery.attempts).to eq(4) # one, and three
      expect(log).to include("confirmation mail to user #{waiting.id} failed: Net::SMTPFatalError",
        "Error performing EmailConfirmation::DeliveryJob", "Retrying EmailConfirmation::DeliveryJob")
      expect_none_of(log, "recipient refused")
    end

    it "a failed delivery stores no address", :aggregate_failures do
      fail_both_ways

      arguments = SolidQueue::Job.order(:id).map(&:arguments).to_json
      errors = SolidQueue::FailedExecution.order(:id).map(&:error).to_json
      expect(SolidQueue::Job.count).to eq(4)
      expect(arguments).to include("EmailConfirmation::DeliveryJob", "\"confirmation\",#{waiting.id}")
      expect(errors).to include("PasswordReset::DeliveryFailed", "Net::SMTPFatalError", "PasswordReset::DeliveryDeferred")
      expect_none_of(arguments + errors, "recipient refused")
    end
  end
end
