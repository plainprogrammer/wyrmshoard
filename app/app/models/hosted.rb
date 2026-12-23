# Hosted mode (spec 102, issue #392): the operator's one setting that turns on what only the hosted service has (plans,
# limits, billing, from #393). The same code runs a self-hosted instance with it off; nothing reads it yet.
#
# Ask `Hosted.on?` and nothing else: never the environment, never the configuration key. Ask it at run time only, inside
# a method, an `if:` lambda or a route constraint lambda, never in a class body, an initializer or at route-draw time:
# in production the initializers' `after_initialize` hooks run after eager loading and after the routes are drawn, so a
# load-time check would always see the mode off (and the test support couldn't switch it).
#
# It is the operator's choice, not a collector's or an admin's: no column, no admin toggle, no per-account value. A
# change needs a restart.
#
# @see file:tenancy-and-accounts.md
module Hosted
  # The operator's setting, read under the `WYRMS_HOARD_` prefix (spec 102 decision 1).
  ENV_NAME = "WYRMS_HOARD_HOSTED"
  # The values that turn it on, after stripping and downcasing; anything else is off. Its own list, not `Catalog`'s,
  # so hosted mode doesn't depend on the catalog (spec 102 decision 1).
  TRUE_VALUES = %w[1 true yes on].freeze

  # Parses the setting from an environment: pure, reads nothing but its argument.
  #
  # @param env [#fetch] the environment, anything that answers `fetch(key, default)` (`ENV`, a Hash)
  # @return [Boolean] true for `1`, `true`, `yes` or `on` in any case with surrounding spaces; false otherwise
  def self.enabled_in?(env) = TRUE_VALUES.include?(env.fetch(ENV_NAME, "").to_s.strip.downcase)

  # The one reader of hosted mode. Needs no `Current.account`, runs no query, and is safe anywhere at run time,
  # a job included.
  #
  # @return [Boolean] true only when the app's configuration holds exactly `true`, which
  #   `config/initializers/hosted.rb` sets once at boot (always false in the test environment, where an example
  #   turns it on with the `:hosted` tag)
  def self.on? = Rails.configuration.x.hosted == true
end
