require "rails_helper"

# Spec 102 AC-1.4: hosted mode has one reader (Hosted.on?) and one place that writes the configuration. A renamed or
# unset key answers empty options, never true, so a stray read would quietly see the mode off; the reads are kept out
# and checked here instead. The setting's name and the configuration key appear only where they belong.
RSpec.describe "Reads of hosted mode" do
  let(:files) do
    patterns = %w[app lib config spec].map { |dir| Rails.root.join(dir, "**/*.{rb,erb,rake,yml}").to_s }
    Dir.glob(patterns).map { |path| Pathname(path).relative_path_from(Rails.root).to_s }.reject { it.match?(%r{\Aconfig/deploy[^/]*\.yml\z}) }
  end
  # spec/image_publishing_spec.rb names the setting only to check that compose.yaml and config/deploy.yml carry it
  # (AC-4.1, AC-4.2); it reads nothing.
  let(:allowed) do
    %w[app/models/hosted.rb config/initializers/hosted.rb spec/support/hosted.rb spec/models/hosted_spec.rb
       spec/hosted_reads_spec.rb spec/image_publishing_spec.rb]
  end
  let(:patterns) { [ /#{Regexp.escape(Hosted::ENV_NAME)}/, /\bx\.hosted\b/, /x\[:hosted\]/, /Hosted::ENV_NAME|Hosted\.enabled_in\?/ ] }

  it "are left to Hosted, its initializer and the test support", :aggregate_failures do
    offenders = files.reject { allowed.include?(it) }.select { |file| patterns.any? { |pattern| Rails.root.join(file).read.match?(pattern) } }
    expect(offenders).to be_empty
    expect(files).to include("app/models/hosted.rb", "config/initializers/hosted.rb")
  end

  it "is checked against files that do name the setting", :aggregate_failures do
    expect(Rails.root.join("app/models/hosted.rb").read).to match(patterns.first)
    expect(Rails.root.join("config/initializers/hosted.rb").read).to match(patterns[1])
  end
end
