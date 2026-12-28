require "rails_helper"

RSpec.describe EmailConfirmation::SweepJob, type: :job do
  it "runs on the default queue and calls the sweep", :aggregate_failures do
    allow(EmailConfirmation::Sweep).to receive(:call)

    expect(described_class.new.queue_name).to eq("default")
    described_class.perform_now

    expect(EmailConfirmation::Sweep).to have_received(:call)
  end

  it "declares one run at a time", :aggregate_failures do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.concurrency_key).to eq("email_confirmation_sweep")
    expect(described_class.concurrency_duration).to eq(15.minutes)
  end

  it "retries a busy database later and fails on an error that is not transient", :aggregate_failures do
    allow(EmailConfirmation::Sweep).to receive(:call).and_raise(SQLite3::BusyException)
    expect { described_class.perform_now }.to have_enqueued_job(described_class)

    allow(EmailConfirmation::Sweep).to receive(:call).and_raise(ActiveRecord::StatementTimeout)
    expect { described_class.perform_now }.to have_enqueued_job(described_class)

    allow(EmailConfirmation::Sweep).to receive(:call).and_raise(ArgumentError)
    expect { described_class.perform_now }.to raise_error(ArgumentError)
  end
end
