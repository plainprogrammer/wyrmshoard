# Hosted mode in specs (spec 102 decision 5): the operator's setting is read from `Rails.configuration.x.hosted`, which
# the test environment never takes from the process's environment (config/initializers/hosted.rb). An example turns
# the mode on or off by metadata and never sets the key itself:
#
# - `:hosted` turns it on for the example, `hosted: false` turns it off (inside a group tagged `:hosted`, say).
#   The previous value comes back after the example, also when it fails, as `:public_catalog` does.
# - `in_both_hosted_modes { |hosted| ... }` defines its block twice, for what must hold in both modes or a table of
#   outcomes keyed by the mode.
#
# The rule for a spec that adds a hosted-only path: an example tagged `:hosted` for what the path does, and one for its
# absence with the mode off (a 404, no link, no limit). Rails.configuration.x.hosted is written only here, by the
# initializer and by spec/models/hosted_spec.rb (guard: spec/hosted_reads_spec.rb).
#
# @see file:tenancy-and-accounts.md
RSpec.configure do |config|
  # A bare `:hosted` filter doesn't match `hosted: false` (RSpec compares the value with true), so the filter takes any value
  # that is set.
  config.around(:each, hosted: ->(value) { !value.nil? }) do |example|
    previous = Rails.configuration.x.hosted
    Rails.configuration.x.hosted = example.metadata[:hosted] != false
    example.run
  ensure
    Rails.configuration.x.hosted = previous
  end
end

# Group macros for hosted mode, extended into every example group.
module HostedModeSupport
  # Defines the block in two contexts, "when hosted" (tagged `:hosted`) then "when not hosted" (tagged `hosted: false`),
  # so the same examples run with the mode on and off.
  #
  # @param block [Proc] evaluated in the body of each context, as a group body is; the mode is passed as its argument
  # @yieldparam hosted [Boolean] true in "when hosted", false in "when not hosted"
  # @return [void]
  # @example A table of outcomes keyed by the mode
  #   in_both_hosted_modes do |hosted|
  #     it "shows the plan page only when hosted" do
  #       get plan_path
  #       expect(response).to have_http_status(hosted ? :ok : :not_found)
  #     end
  #   end
  def in_both_hosted_modes(&block)
    context("when hosted", :hosted) { class_exec(true, &block) }

    context("when not hosted", hosted: false) { class_exec(false, &block) }
  end
end

RSpec.configure { |config| config.extend HostedModeSupport }
