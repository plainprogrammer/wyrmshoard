require "rails_helper"
require "net/smtp"

RSpec.describe EmailConfirmation::DeliveryJob, :hosted, :password_reset, type: :job do
  let(:name) { "Zanthe Quill" }
  let(:waiting) { create(:user, :unconfirmed, name:, email_address: "ann@example.test") }
  let(:confirmed) { create(:user, name:, email_address: "bo@example.test") }
  let(:failing) { PasswordResetHelpers::FailingDelivery }

  def deliveries = ActionMailer::Base.deliveries

  def parts(mail) = [ mail.text_part.decoded, mail.html_part.decoded ]

  def token_in(part) = EmailConfirmation.token_in(part[/https[^\s"<]+#token=[^\s"<]+/])

  def run(kind = "confirmation", user_id = waiting.id, asked_at = Time.current) = described_class.perform_now(kind, user_id, asked_at)

  before { allow(ActiveJob::Base.logger).to receive(:info).and_call_original }

  it "sends the confirmation to a waiting user", :aggregate_failures do
    run

    expect(deliveries.map(&:to)).to eq([ [ "ann@example.test" ] ])
    mail = deliveries.sole
    expect(mail.from).to eq([ ActionMailer::Base.default_params.fetch(:from) ])
    expect(mail.subject).to eq("Confirm your email for Wyrm's Hoard")
    expect(parts(mail).map { EmailConfirmation.user_for(token_in(it)) }).to eq([ waiting, waiting ])
    parts(mail).each { expect(it).not_to include(name) }
    expect(ActiveJob::Base.logger).to have_received(:info).with("confirmation mail sent to user #{waiting.id}")
  end

  it "sends the already-registered message to a confirmed user", :aggregate_failures do
    run("registered", confirmed.id)

    mail = deliveries.sole
    expect(mail.to).to eq([ "bo@example.test" ])
    expect(mail.subject).to eq("You already have a Wyrm's Hoard account")
    parts(mail).each do |part|
      expect(part).to include("https://hoard.example.org/session/new", "https://hoard.example.org/password_reset/new")
      expect(part).not_to include(name)
    end
  end

  it "queues on the default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end

  describe "sends nothing and succeeds" do
    def expect_nothing(&run)
      expect(&run).not_to raise_error
      expect(deliveries).to be_empty
    end

    it "when the feature is off", :aggregate_failures do
      allow(Rails.configuration.x).to receive(:mail_delivery).and_return(false)

      expect_nothing { run }
    end

    it "when the instance isn't hosted", :aggregate_failures, hosted: false do
      expect_nothing { run }
    end

    it "when there is no user id", :aggregate_failures do
      expect_nothing { run("confirmation", nil) }
    end

    it "when the user has been deleted", :aggregate_failures do
      gone = waiting.id
      waiting.destroy!

      expect_nothing { run("confirmation", gone) }
    end

    it "when a confirmation's user has been confirmed", :aggregate_failures do
      expect_nothing { run("confirmation", confirmed.id) }
    end

    it "when an already-registered message's user is waiting", :aggregate_failures do
      expect_nothing { run("registered", waiting.id) }
    end

    it "when the asking is more than the link's lifetime old, saying which user waited", :aggregate_failures do
      allow(ActiveJob::Base.logger).to receive(:warn)

      expect_nothing { run("confirmation", waiting.id, 25.hours.ago) }
      expect(ActiveJob::Base.logger).to have_received(:warn).with(a_string_including("user #{waiting.id}"))
      expect { run("confirmation", waiting.id, 23.hours.ago) }.to change(deliveries, :size).by(1)
    end

    # Written past the validation, which refuses all of them but the first two's shape.
    [ "a,b@c.example", "g:a@b.example;", "nobody", "" ].each do |stored|
      it "when the stored address is #{stored.inspect}", :aggregate_failures do
        waiting.update_column(:email_address, stored)

        expect_nothing { run }
      end
    end
  end

  describe "a failed delivery", :failing_delivery do
    it "retries a passing failure and records no address", :aggregate_failures do
      freeze_time
      allow(ActiveJob::Base.logger).to receive(:error).and_call_original
      described_class.perform_later("confirmation", waiting.id, Time.current)

      [ 15, 60 ].each do |seconds|
        perform_enqueued_jobs
        expect(enqueued_jobs.sole[:at]).to be_within(0.001).of(Time.current.to_f + seconds)
      end

      expect { perform_enqueued_jobs }.to raise_error(PasswordReset::DeliveryDeferred) do |error|
        expect(error.message).to eq("Confirmation mail could not be delivered (Errno::ECONNREFUSED)")
        expect(error.cause).to be_nil
      end
      expect(failing.attempts).to eq(3)
      expect(enqueued_jobs).to be_empty
      expect(ActiveJob::Base.logger).to have_received(:error)
        .with("confirmation mail to user #{waiting.id} failed: Errno::ECONNREFUSED").exactly(3).times
    end

    it "fails a permanent one at once, naming no address", :aggregate_failures do
      failing.error = Net::SMTPFatalError.new(Net::SMTP::Response.parse("550 5.1.1 <ann@example.test>: no such user"))
      described_class.perform_later("confirmation", waiting.id, Time.current)

      expect { perform_enqueued_jobs }.to raise_error(PasswordReset::DeliveryFailed, "Confirmation mail could not be delivered (Net::SMTPFatalError 550)")
      expect(failing.attempts).to eq(1)
    end

    it "replaces an error from building the mail too", :aggregate_failures do
      allow(EmailConfirmationMailer).to receive(:link).and_raise(ArgumentError, "ann@example.test")

      expect { run }.to raise_error(PasswordReset::DeliveryFailed, "Confirmation mail could not be delivered (ArgumentError)") do |error|
        expect(error.cause).to be_nil
      end
    end
  end

  describe ".enqueue!" do
    it "queues the kind, the user and the time of asking" do
      freeze_time

      expect { described_class.enqueue!("registered", confirmed.id) }
        .to have_enqueued_job(described_class).with("registered", confirmed.id, Time.current)
    end

    it "enqueue! raises when the job is not queued" do
      allow(described_class.queue_adapter).to receive(:enqueue).and_raise(ActiveJob::EnqueueError, "the queue is busy")

      expect { described_class.enqueue!("confirmation", waiting.id) }.to raise_error(ActiveJob::EnqueueError, "the queue is busy")
    end

    it "enqueue! raises when a callback stops the job being queued" do
      stopper = ->(_job) { throw :abort }
      described_class.before_enqueue(&stopper)

      expect { described_class.enqueue!("confirmation", waiting.id) }
        .to raise_error(ActiveJob::EnqueueError, "email confirmation job was not queued")
    ensure
      described_class.skip_callback(:enqueue, :before, stopper)
    end
  end
end
