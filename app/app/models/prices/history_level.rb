# How much price history the instance records: one of three levels, the operator's choice (spec 119 decisions 1 to 4).
module Prices::HistoryLevel
  # The operator's setting, read under the `WYRMS_HOARD_` prefix (spec 119 decision 1).
  ENV_NAME = "WYRMS_HOARD_PRICE_HISTORY"
  # No history, the history of the tracked printings, or the history of every priced printing (spec 119 decision 4).
  LEVELS = %w[off tracked full].freeze
  # What a self-hosted instance with nothing set records (spec 119 decision 2).
  DEFAULT = "tracked"

  # A configured value that isn't a level, or a level a hosted instance can't have.
  class Invalid < ArgumentError; end

  # Parses the setting from an environment.
  def self.configured_in(env, hosted:) = raise(NotImplementedError)

  # The level in force.
  def self.current = raise(NotImplementedError)
end
