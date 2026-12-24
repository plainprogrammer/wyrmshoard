require "rails_helper"

RSpec.describe Prices::HistoryLevel do
  it "answers tracked with nothing configured" do
    expect(described_class.current).to eq("tracked")
  end
end
