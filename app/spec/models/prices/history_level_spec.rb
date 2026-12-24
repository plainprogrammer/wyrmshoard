require "rails_helper"

# Spec 119 decisions 1 to 4: the operator sets one of three history levels. This spec loads the initializer as
# spec/models/hosted_spec.rb does; every other example sets the level by metadata (spec/support/price_history.rb).
RSpec.describe Prices::HistoryLevel do
  let(:name) { described_class::ENV_NAME }

  describe ".configured_in (spec 119 AC-1.1, AC-1.2)" do
    def parse(value, hosted: false) = described_class.configured_in({ name => value }, hosted:)

    it "configures no level for an unset or blank variable", :aggregate_failures do
      expect(described_class.configured_in({}, hosted: false)).to be_nil
      expect(parse("  ")).to be_nil
    end

    it "takes each level in any case with spaces" do
      expect([ "off", "Tracked", " FULL " ].map { parse(it) }).to eq(%w[off tracked full])
    end

    it "refuses another value, naming the variable, the value and the levels", :aggregate_failures do
      expect { parse("some") }.to raise_error(described_class::Invalid) { |error| expect(error.message).to include(name, "some", "off", "tracked", "full") }
    end

    it "refuses off and tracked on a hosted instance", :aggregate_failures do
      %w[off tracked].each do |level|
        expect { parse(level, hosted: true) }.to raise_error(described_class::Invalid) { |error| expect(error.message).to include(name, "hosted instance", "full") }
      end
      expect(parse("full", hosted: true)).to eq("full")
      expect(described_class.configured_in({}, hosted: true)).to be_nil
    end
  end

  describe ".current (spec 119 AC-1.3)" do
    it "answers tracked with nothing configured" do
      expect(described_class.current).to eq("tracked")
    end

    it "answers the configured level when not hosted", price_history: :off do
      expect(described_class.current).to eq("off")
    end

    it "answers full when hosted, whatever is configured", :hosted, price_history: :off do
      expect(described_class.current).to eq("full")
    end

    it "answers full when hosted with nothing configured", :hosted do
      expect(described_class.current).to eq("full")
    end
  end

  describe "the initializer (spec 119 AC-1.4)" do
    before { allow(Rails.logger).to receive(:info) }

    # An after_initialize block added after boot runs at once, so loading the file again reads the process's environment
    # as the boot did. A nil value leaves the variable unset, whatever the developer's shell exports.
    def configuration_after_boot_in(rails_env, value)
      previous = Rails.configuration.x.price_history
      stub_const("ENV", value ? ENV.to_h.merge(name => value) : ENV.to_h.except(name))
      allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new(rails_env))
      load Rails.root.join("config/initializers/price_history.rb")
      Rails.configuration.x.price_history
    ensure
      Rails.configuration.x.price_history = previous
    end

    it "never reads the environment in the test environment", :aggregate_failures do
      expect(configuration_after_boot_in("test", "full")).to be_nil
      expect(Rails.logger).not_to have_received(:info)
    end

    it "parses the environment elsewhere and logs the level as set", :aggregate_failures do
      expect(configuration_after_boot_in("production", " Full ")).to eq("full")
      expect(Rails.logger).to have_received(:info).with("price history level: full (set)")
    end

    it "parses it with hosted mode, so tracked on a hosted instance stops the start", :hosted do
      expect { configuration_after_boot_in("production", "tracked") }.to raise_error(described_class::Invalid)
    end

    it "logs the default level with nothing set", :aggregate_failures do
      expect(configuration_after_boot_in("production", nil)).to be_nil
      expect(Rails.logger).to have_received(:info).with("price history level: tracked (default)")
    end

    it "logs full as the default of a hosted instance", :aggregate_failures, :hosted do
      expect(configuration_after_boot_in("production", nil)).to be_nil
      expect(Rails.logger).to have_received(:info).with("price history level: full (default)")
    end
  end
end
