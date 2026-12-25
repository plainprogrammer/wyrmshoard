require "rails_helper"

RSpec.describe Prices::FailureReason, type: :model do
  it "words an interrupted run" do
    expect(described_class.sentence("interrupted", "widgets")).to eq("Interrupted before it finished.")
  end
end
