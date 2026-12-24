# How much price history the instance records: one of three levels, the operator's choice (spec 119 decisions 1 to 4),
# since history is what grows on disk and what can't be fetched again. Current prices are the same at every level.
#
# Ask `.current` and nothing else: never the environment, never the configuration key, which answers empty options
# rather than nil when unset. It is the one reader, so hosted mode can't be missed by a caller. A change needs a restart.
#
# @see file:prices.md
module Prices::HistoryLevel
  # The operator's setting, read under the `WYRMS_HOARD_` prefix (spec 119 decision 1).
  ENV_NAME = "WYRMS_HOARD_PRICE_HISTORY"
  # No history, the history of the tracked printings, or the history of every priced printing (spec 119 decision 4).
  LEVELS = %w[off tracked full].freeze
  # What a self-hosted instance with nothing set records (spec 119 decision 2). A hosted one records `full`, so this is
  # never its default (decision 3).
  DEFAULT = "tracked"

  # A configured value that isn't a level, or a level a hosted instance can't have.
  class Invalid < ArgumentError; end

  # Parses the setting from an environment: pure, reads nothing but its arguments.
  #
  # A value that isn't a level is refused rather than defaulted: a misspelt `full` that quietly became `tracked` would
  # lose history for good (spec 119 decision 4).
  #
  # @param env [#fetch] the environment, anything that answers `fetch(key, default)` (`ENV`, a Hash)
  # @param hosted [Boolean] whether the instance is hosted, which keeps full history (ruling 38)
  # @return [String, nil] the level, stripped and downcased; nil when the variable is unset or blank
  # @raise [Prices::HistoryLevel::Invalid] for any other value, or `off` or `tracked` on a hosted instance
  def self.configured_in(env, hosted:)
    given = env.fetch(ENV_NAME, "").to_s
    level = given.strip.downcase
    return if level.empty?
    raise Invalid, "#{ENV_NAME} #{given.inspect} is not a price history level; use one of #{LEVELS.join(', ')}" unless LEVELS.include?(level)
    raise Invalid, "#{ENV_NAME} #{given.inspect} is not allowed on a hosted instance, which keeps full history; use full or leave it unset" if hosted && level != "full"

    level
  end

  # The level in force. A hosted instance answers `full` whatever is configured, so a missed boot check can't record
  # less (spec 119 decision 3). Needs no `Current.account`, runs no query, and is safe anywhere at run time, a job
  # included.
  #
  # @return [String] one of `LEVELS`: the configured level, set once at boot by `config/initializers/price_history.rb`,
  #   or `DEFAULT` with none configured
  def self.current = Hosted.on? ? "full" : Rails.configuration.x.price_history.presence || DEFAULT
end
