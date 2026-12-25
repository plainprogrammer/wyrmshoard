# Why a price refresh run failed, in plain words for the price log (spec 132 decision 8). The run stores
# "<error class>: <message>"; this gives the sentence, and the page shows the stored text only as technical detail.
#
# @see file:prices.md
class Prices::FailureReason
  # The plain sentence for a failed run's stored error.
  #
  # @param error [String, nil] the run's `error`
  # @param collectible_type [String] the type of the run's price source, whose catalog source words its own errors
  # @return [String]
  def self.sentence(error, collectible_type) = raise(NotImplementedError)
end
