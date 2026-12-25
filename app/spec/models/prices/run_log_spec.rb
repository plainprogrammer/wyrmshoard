require "rails_helper"

RSpec.describe Prices::RunLog, type: :model do
  describe ".missed_days" do
    it "gives the dates strictly between two days", :aggregate_failures do
      expect(described_class.missed_days(Date.new(2026, 12, 20), Date.new(2026, 12, 17))).to eq(Date.new(2026, 12, 18)..Date.new(2026, 12, 19))
      expect(described_class.missed_days(Date.new(2026, 12, 18), Date.new(2026, 12, 17))).to be_nil
    end
  end
end
