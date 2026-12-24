# The printings whose history the tracked level records (spec 119 decision 6).
module Prices::TrackedPrintings
  # The named parts of the tracked set, each answering catalog entry ids of one collectible type.
  PARTS = {}.freeze

  # The tracked set of one collectible type.
  def self.ids(collectible_type) = raise(NotImplementedError)
end
