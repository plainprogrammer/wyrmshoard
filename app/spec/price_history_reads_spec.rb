require "rails_helper"

# Spec 119 AC-1.6: the price history level has one parser, one reader (Prices::HistoryLevel.current) and one place that
# writes the configuration. An unset key answers empty options, so a stray read would quietly see no level configured;
# the reads are kept out and checked here. The setting's name and the configuration key appear only where they belong.
RSpec.describe "Reads of the price history level" do # rubocop:disable RSpec/DescribeClass -- a guard of files, not of a class
  let(:files) do
    patterns = %w[app lib config spec].map { |dir| Rails.root.join(dir, "**/*.{rb,erb,rake,yml}").to_s }
    Dir.glob(patterns).map { |path| Pathname(path).relative_path_from(Rails.root).to_s }.reject { it.match?(%r{\Aconfig/deploy[^/]*\.yml\z}) }
  end
  # spec/image_publishing_spec.rb names the setting only to check what carries it to a container; it reads nothing.
  let(:allowed) do
    %w[app/models/prices/history_level.rb config/initializers/price_history.rb spec/support/price_history.rb
       spec/models/prices/history_level_spec.rb spec/price_history_reads_spec.rb spec/image_publishing_spec.rb]
  end
  let(:patterns) do
    [ /#{Regexp.escape(Prices::HistoryLevel::ENV_NAME)}/, /\bx\.price_history\b/, /x\[:price_history\]/,
      /HistoryLevel::ENV_NAME|HistoryLevel\.configured_in/ ]
  end

  it "leaves the variable and the key to the parser, the initializer and the test support", :aggregate_failures do
    offenders = files.reject { allowed.include?(it) }.select { |file| patterns.any? { |pattern| Rails.root.join(file).read.match?(pattern) } }
    expect(offenders).to be_empty
    expect(files).to include("app/models/prices/history_level.rb", "config/initializers/price_history.rb")
  end

  it "is checked against files that do name them, so the guard can fail", :aggregate_failures do
    expect(Rails.root.join("app/models/prices/history_level.rb").read).to match(patterns[0])
    expect(Rails.root.join("spec/support/price_history.rb").read).to match(patterns[1])
    stray = "Rails.configuration.x[:price_history]"
    expect(stray).to match(patterns[2])
    expect(Rails.root.join("config/initializers/price_history.rb").read).to match(patterns[3])
  end
end
