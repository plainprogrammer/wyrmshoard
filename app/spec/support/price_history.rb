# The price history level in specs (spec 119 AC-1.4): the test environment never takes it from the process's
# environment, so an untagged example has none configured. An example sets it with `price_history: :off`, `:tracked`
# or `:full`, and the previous value comes back after it, also when it fails.
#
# @see file:prices.md
RSpec.configure do |config|
  config.around(:each, :price_history) do |example|
    previous = Rails.configuration.x.price_history
    Rails.configuration.x.price_history = example.metadata[:price_history].to_s
    example.run
  ensure
    Rails.configuration.x.price_history = previous
  end
end

# For an example tagged `price_history:`, which restores the level afterwards, and changes it partway.
#
# @api private
module PriceHistoryHelpers
  # Changes the level in the middle of a tagged example.
  #
  # @param level [Symbol, String] one of the levels
  # @return [String] the level as configured
  def change_price_history(level) = Rails.configuration.x.price_history = level.to_s
end

RSpec.configure { |config| config.include PriceHistoryHelpers }
