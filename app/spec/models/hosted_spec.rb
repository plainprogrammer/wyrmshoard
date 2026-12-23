require "rails_helper"

# Spec 102: hosted mode is one operator setting. This is the one spec that sets Rails.configuration.x.hosted directly;
# every other example turns the mode on or off by metadata (spec/support/hosted.rb).
RSpec.describe Hosted do
  describe ".enabled_in? (spec 102 AC-1.1)" do
    it "is on for 1, true, yes and on, in any case and with surrounding spaces" do
      values = [ "1", "true", "yes", "on", "TRUE", " On ", " TRUE " ]
      expect(values.map { described_class.enabled_in?(described_class::ENV_NAME => it) }).to all(be(true))
    end

    it "is off when unset, empty or anything else" do
      envs = [ {}, "", "0", "false", "maybe" ].map { it.is_a?(Hash) ? it : { described_class::ENV_NAME => it } }
      expect(envs.map { described_class.enabled_in?(it) }).to all(be(false))
    end

    it "reads the setting WYRMS_HOARD_HOSTED" do
      expect(described_class::ENV_NAME).to eq("WYRMS_HOARD_HOSTED")
    end
  end

  describe ".on? (spec 102 AC-1.2)" do
    it "is off in tests, the configuration exactly false, even with the variable set in the process", :aggregate_failures do
      stub_const("ENV", ENV.to_h.merge(described_class::ENV_NAME => "true"))
      expect(Rails.configuration.x.hosted).to be(false)
      expect(described_class.on?).to be(false)
    end

    it "is true only when the configuration is true" do
      previous = Rails.configuration.x.hosted
      results = [ true, "true", 1, nil ].to_h do |value|
        Rails.configuration.x.hosted = value
        [ value, described_class.on? ]
      end
      expect(results).to eq({ true => true, "true" => false, 1 => false, nil => false })
    ensure
      Rails.configuration.x.hosted = previous
    end
  end
end
