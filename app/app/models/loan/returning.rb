# Gives borrowed copies back to where each loan took them from. Writes the household collection only.
class Loan::Returning
  def initialize(household:, picks:)
    @household, @picks = household, picks
  end

  # Returns the picks.
  #
  # @return [Integer] the copies returned
  # @raise [Lot::MoveIntoZone::Refused] with nothing written
  def call! = raise(NotImplementedError)
end
