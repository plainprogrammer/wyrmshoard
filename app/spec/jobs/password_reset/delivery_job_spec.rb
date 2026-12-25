require "rails_helper"
require "net/smtp"

RSpec.describe PasswordReset::DeliveryJob, :password_reset, type: :job do
  let(:user) { create(:user, email_address: "ann@example.test") }
  let(:failing) { PasswordResetHelpers::FailingDelivery }

  def deliveries = ActionMailer::Base.deliveries

  def token_in(mail) = PasswordReset.token_in(mail.text_part.decoded[/https\S+#token=\S+/])

  def run(user_id = user.id, asked_at = Time.current) = described_class.perform_now(user_id, asked_at)

  before { allow(ActiveJob::Base.logger).to receive(:info).and_call_original }

  it "sends one mail whose link finds the user", :aggregate_failures do
    run

    expect(deliveries.map(&:to)).to eq([ [ "ann@example.test" ] ])
    expect(PasswordReset.user_for(token_in(deliveries.sole))).to eq(user)
    expect(ActiveJob::Base.logger).to have_received(:info).with("password reset mail sent to user #{user.id}")
  end

  it "queues on the default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end

  describe "sends nothing and succeeds" do
    it "when the feature is off", :aggregate_failures do
      allow(Rails.configuration.x).to receive(:mail_delivery).and_return(false)

      expect { run }.not_to raise_error
      expect(deliveries).to be_empty
    end

    it "when there is no user, or none any more", :aggregate_failures do
      gone = user.id
      user.destroy!

      expect { [ nil, gone ].each { run(it) } }.not_to raise_error
      expect(deliveries).to be_empty
    end

    it "when the asking is more than the link's lifetime old, saying which user waited", :aggregate_failures do
      allow(ActiveJob::Base.logger).to receive(:warn)

      run(user.id, 31.minutes.ago)

      expect(deliveries).to be_empty
      expect(ActiveJob::Base.logger).to have_received(:warn).with(a_string_including("user #{user.id}"))

      run(nil, 31.minutes.ago)

      expect(ActiveJob::Base.logger).to have_received(:warn).once
      expect { run(user.id, 29.minutes.ago) }.to change(deliveries, :size).by(1)
    end

    # Written past the validation, which refuses all of them but the first two's shape.
    [ "a,b@c.example", "g:a@b.example;", "nobody", "" ].each do |stored|
      it "when the stored address is #{stored.inspect}", :aggregate_failures do
        user.update_column(:email_address, stored)

        expect { run }.not_to raise_error
        expect(deliveries).to be_empty
      end
    end
  end

  it "sends a second link on a second run, and both work", :aggregate_failures do
    2.times { run }

    expect(deliveries.size).to eq(2)
    expect(deliveries.map { PasswordReset.user_for(token_in(it)) }).to eq([ user, user ])
  end

  describe "a failed delivery", :failing_delivery do
    let(:refusal) do
      Net::SMTPFatalError.new(Net::SMTP::Response.parse("550 5.1.1 <ann@example.test>: no such user"))
    end

    it "tries a passing failure three times, 15 then 60 seconds apart", :aggregate_failures do
      freeze_time
      described_class.perform_later(user.id, Time.current)

      [ 15, 60 ].each do |seconds|
        perform_enqueued_jobs
        expect(enqueued_jobs.sole[:at]).to be_within(0.001).of(Time.current.to_f + seconds)
      end

      expect { perform_enqueued_jobs }.to raise_error(PasswordReset::DeliveryDeferred)
      expect(failing.attempts).to eq(3)
      expect(enqueued_jobs).to be_empty
    end

    it "fails a permanent one at once", :aggregate_failures do
      failing.error = refusal
      described_class.perform_later(user.id, Time.current)

      expect { perform_enqueued_jobs }.to raise_error(PasswordReset::DeliveryFailed)
      expect(failing.attempts).to eq(1)
      expect(enqueued_jobs).to be_empty
    end

    it "records the class and status and no address", :aggregate_failures do
      failing.error = refusal
      allow(ActiveJob::Base.logger).to receive(:error).and_call_original

      expect { run }.to raise_error(PasswordReset::DeliveryFailed) do |error|
        expect(error.message).to eq("Password reset mail could not be delivered (Net::SMTPFatalError 550)")
        expect(error.cause).to be_nil
      end
      expect(ActiveJob::Base.logger).to have_received(:error)
        .with("password reset mail to user #{user.id} failed: Net::SMTPFatalError")
    end

    it "replaces an error from building the mail too", :aggregate_failures do
      allow(PasswordResetMailer).to receive(:link).and_raise(ArgumentError, "ann@example.test")

      expect { run }.to raise_error(PasswordReset::DeliveryFailed, "Password reset mail could not be delivered (ArgumentError)") do |error|
        expect(error.cause).to be_nil
      end
    end
  end
end
